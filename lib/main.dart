import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'core/models.dart';
import 'core/workspace_session.dart';
import 'core/workspace_store.dart';
import 'ui/connection_dialogs.dart';
import 'ui/design.dart';
import 'ui/files_page.dart';
import 'ui/forward_dialog.dart';
import 'ui/guide_page.dart';
import 'ui/host_cards.dart';
import 'ui/operations_page.dart';
import 'ui/overview.dart';
import 'ui/settings_page.dart';
import 'ui/snippets_page.dart';
import 'ui/terminal_panel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LucideIcons.forceCompileTimeTreeShaking();
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle.light.copyWith(
      systemNavigationBarColor: Colorset.rail,
      statusBarColor: Colors.transparent,
    ),
  );
  final store = WorkspaceStore();
  await store.load();
  runApp(SshHelperApp(store: store));
}

class SshHelperApp extends StatelessWidget {
  const SshHelperApp({super.key, required this.store});

  final WorkspaceStore store;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SSH Helper',
    theme: workspaceTheme(),
    debugShowCheckedModeBanner: false,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: _Workspace(store: store),
  );
}

enum _Page {
  overview('概览', LucideIcons.layoutDashboard),
  hosts('主机管理', LucideIcons.server),
  terminal('终端', LucideIcons.squareTerminal),
  files('文件传输', LucideIcons.folderOpen),
  operations('运维工具', LucideIcons.wrench),
  snippets('快捷命令', LucideIcons.zap),
  guide('使用手册', LucideIcons.bookOpen),
  settings('设置', LucideIcons.settings);

  const _Page(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _Workspace extends StatefulWidget {
  const _Workspace({required this.store});

  final WorkspaceStore store;

  @override
  State<_Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<_Workspace> {
  final _sessions = <WorkspaceSession>[];
  WorkspaceSession? _active;
  _Page _page = _Page.overview;
  bool _opening = false;
  int _guideVersion = 0;

  WorkspaceStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _store.addListener(_refresh);
    if (_store.demoEnabled) {
      _addSession(_store.hosts.firstWhere((host) => host.demo));
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _navigate(_Page page) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _page = page);
  }

  void _openGuide() {
    _guideVersion++;
    _navigate(_Page.guide);
  }

  WorkspaceSession _addSession(HostProfile host, {bool filesOnly = false}) {
    final session = WorkspaceSession(host, filesOnly: filesOnly)
      ..addListener(_refresh);
    _sessions.add(session);
    _active = session;
    return session;
  }

  void _select(WorkspaceSession session) => setState(() => _active = session);

  void _close(WorkspaceSession session) {
    final index = _sessions.indexOf(session);
    if (index < 0) return;
    session.removeListener(_refresh);
    session.disconnect();
    setState(() {
      _sessions.removeAt(index);
      if (_active == session) {
        _active = _sessions.isEmpty
            ? null
            : _sessions[index.clamp(0, _sessions.length - 1)];
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => session.dispose());
  }

  void _demoChanged(bool enabled) {
    _store.setDemoEnabled(enabled);
    if (!enabled) {
      for (final session
          in _sessions.where((item) => item.host.demo).toList()) {
        _close(session);
      }
    } else if (_sessions.isEmpty) {
      setState(() => _addSession(_store.hosts.firstWhere((host) => host.demo)));
    }
  }

  Future<void> _edit([HostProfile? host]) async {
    final result = await editHost(context, _store.savedHosts, original: host);
    if (result == null || !mounted) return;
    if (host != null &&
        (host.address != result.host.address ||
            host.auth != result.host.auth)) {
      try {
        await _store.forgetCredentials(host);
      } catch (_) {
        if (mounted) feedback(context, '无法清除旧凭据，请检查系统安全存储。');
      }
    }
    if (!mounted) return;
    _store.putHost(result.host);
    if (result.connect) await _connect(result.host);
    if (!result.connect && mounted) feedback(context, '已保存主机');
  }

  Future<void> _removeHost(HostProfile host) async {
    final accepted = await confirmAction(
      context,
      '删除主机',
      '删除「${host.name}」及其已保存的凭据？',
      '删除',
      destructive: true,
    );
    if (!accepted) return;
    try {
      await _store.removeHost(host);
      if (mounted) feedback(context, '已删除主机');
    } catch (_) {
      if (mounted) feedback(context, '无法删除凭据，请检查系统安全存储。');
    }
  }

  Future<void> _forgetCredentials(HostProfile host) async {
    try {
      await _store.forgetCredentials(host);
      if (mounted) feedback(context, '下次连接时将重新输入凭据');
    } catch (_) {
      if (mounted) feedback(context, '无法清除凭据，请检查系统安全存储。');
    }
  }

  Future<void> _pickHost({bool filesOnly = false, _Page? landing}) async {
    final host = await showDialog<HostProfile>(
      context: context,
      builder: (_) => _HostPicker(hosts: _store.hosts),
    );
    if (host != null && mounted) {
      await _connect(
        host,
        filesOnly: filesOnly,
        forceNew: !filesOnly,
        landing: landing,
      );
    }
  }

  Future<void> _connect(
    HostProfile host, {
    bool filesOnly = false,
    bool forceNew = false,
    _Page? landing,
  }) async {
    final destination = landing ?? (filesOnly ? _Page.files : _Page.terminal);
    if (!forceNew) {
      final candidates = _sessions.where(
        (session) =>
            session.host.id == host.id &&
            session.ready &&
            (filesOnly || !session.filesOnly),
      );
      if (candidates.lastOrNull case final existing?) {
        _select(existing);
        _navigate(destination);
        return;
      }
    }
    if (host.demo) {
      _addSession(host);
      _navigate(destination);
      return;
    }
    if (kIsWeb) {
      await showDialog<void>(
        context: context,
        builder: (context) => FormDialog(
          title: '在客户端连接 SSH',
          icon: LucideIcons.monitor,
          actions: [
            ActionButton(
              '知道了',
              kind: ButtonStyleKind.primary,
              onPressed: () => Navigator.pop(context),
            ),
          ],
          child: const Text(
            '此浏览器工作台使用示例会话。请在 Android、Windows 或 iOS 客户端连接真实主机。',
          ),
        ),
      );
      return;
    }
    if (_opening) {
      feedback(context, '请先完成当前连接的身份验证。');
      return;
    }
    _opening = true;
    try {
      final route = _store.connectionRoute(host);
      final secrets = <String, Credentials>{};
      final remember = <HostProfile, Credentials>{};
      for (final hop in route) {
        if (hop.auth == HostAuth.interactive) continue;
        Credentials? saved;
        try {
          saved = await _store.credentialsFor(hop);
        } catch (_) {
          if (mounted) feedback(context, '无法读取系统安全存储，请重新输入凭据。');
        }
        if (!mounted) return;
        if (saved != null) {
          secrets[hop.id] = saved;
        } else {
          final result = await requestCredentials(context, hop);
          if (result == null || !mounted) return;
          secrets[hop.id] = result.credentials;
          if (result.remember) remember[hop] = result.credentials;
        }
      }
      final session = _addSession(host, filesOnly: filesOnly);
      _navigate(destination);
      await session.launch(
        route: route,
        credentials: secrets,
        verify: (hop, algorithm, fingerprint) async {
          if (!mounted || session.state != SessionState.connecting) {
            return false;
          }
          final previous = _store.knownHosts[hop.keyId];
          if (previous == fingerprint) return true;
          final approved = await confirmFingerprint(
            context,
            hop,
            algorithm,
            fingerprint,
            previous: previous,
          );
          if (!mounted ||
              session.state != SessionState.connecting ||
              !approved) {
            return false;
          }
          _store.trustHost(hop, fingerprint);
          return true;
        },
        challenge: (hop, request) async {
          if (!mounted || session.state != SessionState.connecting) return null;
          return askChallenge(context, hop, request);
        },
      );
      if (session.ready) {
        for (final entry in remember.entries) {
          final profile = _store.savedHosts
              .where((saved) => saved.id == entry.key.id)
              .firstOrNull;
          if (profile == null ||
              profile.address != entry.key.address ||
              profile.auth != entry.key.auth) {
            continue;
          }
          try {
            await _store.rememberCredentials(entry.key, entry.value);
          } catch (_) {
            if (mounted) feedback(context, '连接成功，系统安全存储未能保存凭据。');
          }
        }
      } else if (filesOnly && mounted && session.error != null) {
        _navigate(_Page.terminal);
      }
    } on FormatException catch (error) {
      if (mounted) feedback(context, error.message);
    } finally {
      _opening = false;
    }
  }

  void _insert(Snippet snippet) {
    final session = _active;
    if (session == null || !session.ready || session.filesOnly) {
      feedback(context, '请先打开并选择一个已连接的终端会话。');
      return;
    }
    _insertCommand(session, snippet.command);
  }

  void _insertCommand(WorkspaceSession session, String command) {
    if (!session.terminalReady || !_sessions.contains(session)) return;
    if (session != _active) _select(session);
    if (_page != _Page.overview && _page != _Page.terminal) {
      _navigate(_Page.terminal);
    }
    session.insert(command);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _active == session && _sessions.contains(session)) {
        session.focus.requestFocus();
      }
    });
    feedback(context, '已插入命令，按 Enter 执行');
  }

  Future<void> _search() async {
    final result = await showDialog<Object>(
      context: context,
      builder: (_) =>
          _WorkspaceSearch(hosts: _store.hosts, snippets: _store.snippets),
    );
    if (!mounted) return;
    switch (result) {
      case HostProfile():
        await _connect(result);
      case Snippet():
        _insert(result);
    }
  }

  void _more() => showModalBottomSheet<void>(
    context: context,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final page in [
              _Page.operations,
              _Page.snippets,
              _Page.guide,
              _Page.settings,
            ])
              ListTile(
                leading: Icon(page.icon, size: 19, color: Colorset.accent),
                title: Text(page.label),
                onTap: () {
                  Navigator.pop(context);
                  _navigate(page);
                },
              ),
          ],
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _store.removeListener(_refresh);
    for (final session in _sessions) {
      session.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 930;
      final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyK, control: true):
              _search,
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _search,
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            bottomNavigationBar: desktop || keyboardVisible
                ? null
                : _MobileNav(
                    selected: _page,
                    navigate: _navigate,
                    onMore: _more,
                  ),
            body: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  if (desktop)
                    _Rail(
                      selected: _page,
                      favorites: _store.hosts
                          .where((host) => host.favorite)
                          .take(6)
                          .toList(),
                      navigate: _navigate,
                      onConnect: _connect,
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        _Header(
                          page: _page,
                          desktop: desktop,
                          onSearch: _search,
                          demo: kIsWeb || _store.demoEnabled,
                        ),
                        if (_store.storageError case final error?)
                          Container(
                            width: double.infinity,
                            color: Colorset.amberPanel,
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              error,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colorset.accent,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        Expanded(child: _body(desktop: desktop)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _body({required bool desktop}) {
    final padding = EdgeInsets.fromLTRB(
      desktop ? 28 : 16,
      desktop ? 23 : 16,
      desktop ? 28 : 16,
      24,
    );
    if (_page == _Page.terminal) {
      return Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (MediaQuery.viewInsetsOf(context).bottom == 0) ...[
              PageTitle(
                '远程终端',
                _active?.host.address ?? '打开主机会话以使用交互终端。',
                actions: [
                  ActionButton(
                    '打开会话',
                    icon: LucideIcons.plus,
                    onPressed: _pickHost,
                  ),
                ],
              ),
              const SizedBox(height: 15),
            ],
            Expanded(child: _terminal()),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      key: PageStorageKey(_page),
      padding: padding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: switch (_page) {
            _Page.overview => Overview(
              hosts: _store.hosts,
              snippets: _store.snippets,
              terminal: _terminal(embedded: true),
              onConnect: _connect,
              onFavorite: _store.toggleFavorite,
              onNew: _edit,
              onGuide: _openGuide,
              onOperations: () => _navigate(_Page.operations),
              onHosts: () => _navigate(_Page.hosts),
              onSnippets: () => _navigate(_Page.snippets),
              onInsert: _insert,
              sessionCount: _sessions.length,
            ),
            _Page.hosts => HostList(
              hosts: _store.hosts,
              onNew: _edit,
              onConnect: _connect,
              onFavorite: _store.toggleFavorite,
              onEdit: _edit,
              onDelete: _removeHost,
              onForget: _forgetCredentials,
              onFiles: (host) => _connect(host, filesOnly: true),
            ),
            _Page.files => FilesPage(
              sessions: _sessions,
              active: _active,
              onSelect: _select,
              onNew: () => _pickHost(filesOnly: true),
            ),
            _Page.operations => OperationsPage(
              sessions: _sessions,
              active: _active,
              onSelect: _select,
              onConnect: () => _pickHost(landing: _Page.operations),
              onInsert: _insertCommand,
            ),
            _Page.snippets => SnippetsPage(
              snippets: _store.snippets,
              onInsert: _insert,
              onSave: _store.putSnippet,
              onDelete: _store.removeSnippet,
            ),
            _Page.guide => GuidePage(key: ValueKey(_guideVersion)),
            _Page.settings => SettingsPage(
              store: _store,
              onDemoChanged: _demoChanged,
            ),
            _Page.terminal => const SizedBox.shrink(),
          },
        ),
      ),
    );
  }

  Widget _terminal({bool embedded = false}) => TerminalPanel(
    sessions: _sessions,
    active: _active,
    fontSize: _store.fontSize,
    onSelect: _select,
    onClose: _close,
    onNew: _pickHost,
    onFiles: () => _navigate(_Page.files),
    onForward: () {
      final session = _active;
      if (session != null && session.canStartForward) {
        showForwards(context, session);
      }
    },
    onReconnect: (session) {
      _close(session);
      final latest = _store.hosts
          .where((host) => host.id == session.host.id)
          .firstOrNull;
      _connect(
        latest ?? session.host,
        filesOnly: session.filesOnly,
        forceNew: true,
      );
    },
    onExpand: embedded ? () => _navigate(_Page.terminal) : null,
  );
}

class _Brand extends StatelessWidget {
  const _Brand({this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: compact ? 31 : 36,
        height: compact ? 31 : 36,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xffffb68e), Color(0xffff9f69)],
          ),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(
          LucideIcons.terminal,
          color: const Color(0xff291a17),
          size: compact ? 19 : 21,
        ),
      ),
      SizedBox(width: compact ? 8 : 10),
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SSH Helper',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colorset.ink,
                fontSize: compact ? 15 : 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
                height: 1.15,
              ),
            ),
            if (!compact) ...[
              const SizedBox(height: 4),
              const Text(
                '远程连接助手',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: .65,
                  color: Colorset.muted,
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

class _Rail extends StatelessWidget {
  const _Rail({
    required this.selected,
    required this.favorites,
    required this.navigate,
    required this.onConnect,
  });

  final _Page selected;
  final List<HostProfile> favorites;
  final ValueChanged<_Page> navigate;
  final ValueChanged<HostProfile> onConnect;

  @override
  Widget build(BuildContext context) => Container(
    width: 219,
    decoration: const BoxDecoration(
      color: Colorset.rail,
      border: Border(right: BorderSide(color: Colorset.stroke)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(19, 24, 13, 21),
          child: _Brand(),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 0),
            children: [
              _label('工作区'),
              for (final page in _Page.values.where(
                (page) => page != _Page.settings,
              ))
                _item(page),
              const SizedBox(height: 15),
              const Divider(indent: 7, endIndent: 7, height: 1),
              const SizedBox(height: 11),
              _label('已收藏'),
              if (favorites.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Text(
                    '收藏主机后在此显示',
                    style: TextStyle(fontSize: 11, color: Colorset.muted),
                  ),
                ),
              for (final host in favorites)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => onConnect(host),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            hostGlyph(host).$1,
                            size: 15,
                            color: Colorset.muted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              host.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colorset.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: _item(_Page.settings),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: Divider(height: 1),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(19, 0, 15, 18),
          child: Row(
            children: [
              GlyphTile(LucideIcons.laptop, color: Colorset.green, size: 31),
              SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '本地工作区',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colorset.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      '配置保存在此设备',
                      style: TextStyle(fontSize: 10, color: Colorset.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _label(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 1, 8, 8),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w600,
        color: Colorset.muted,
        letterSpacing: .8,
      ),
    ),
  );

  Widget _item(_Page page) {
    final active = page == selected;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: active ? Colorset.amberPanel : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () => navigate(page),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 39,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: active ? const Color(0xff563b32) : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  page.icon,
                  size: 17,
                  color: active ? Colorset.accent : Colorset.secondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    page.label,
                    style: TextStyle(
                      color: active ? Colorset.accent : Colorset.secondary,
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (active) const StatusDot(Colorset.accent, size: 5),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.page,
    required this.desktop,
    required this.onSearch,
    required this.demo,
  });
  final _Page page;
  final bool desktop;
  final bool demo;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) => Container(
    height: desktop ? 63 : 54,
    padding: EdgeInsets.symmetric(horizontal: desktop ? 28 : 16),
    decoration: const BoxDecoration(
      color: Colorset.rail,
      border: Border(bottom: BorderSide(color: Colorset.stroke)),
    ),
    child: Row(
      children: [
        if (desktop) ...[
          const Icon(LucideIcons.panelTop, size: 16, color: Colorset.muted),
          const SizedBox(width: 8),
          const Text(
            '工作区',
            style: TextStyle(color: Colorset.muted, fontSize: 12),
          ),
          const SizedBox(width: 8),
          const Icon(LucideIcons.chevronRight, size: 13, color: Colorset.muted),
          const SizedBox(width: 8),
          Text(
            page.label,
            style: const TextStyle(
              color: Colorset.ink,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ] else
          const _Brand(compact: true),
        const Spacer(),
        if (demo) ...[
          Tooltip(
            message: kIsWeb ? '浏览器演示使用本地示例会话' : '已启用示例主机',
            child: const Pill('演示模式', color: Colorset.accent, dot: true),
          ),
          const SizedBox(width: 10),
        ],
        if (desktop)
          Material(
            color: Colorset.canvas,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              onTap: onSearch,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 202,
                height: 35,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colorset.stroke),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.search,
                      size: 15,
                      color: Colorset.muted,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '搜索主机或命令',
                        style: TextStyle(
                          color: Colorset.secondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colorset.raised,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'Ctrl K',
                        style: TextStyle(
                          fontFamily: Colorset.mono,
                          color: Colorset.muted,
                          fontSize: 9,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          IconAction(LucideIcons.search, '搜索主机或命令', onSearch, size: 32),
      ],
    ),
  );
}

class _MobileNav extends StatelessWidget {
  const _MobileNav({
    required this.selected,
    required this.navigate,
    required this.onMore,
  });
  final _Page selected;
  final ValueChanged<_Page> navigate;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    const direct = [_Page.overview, _Page.hosts, _Page.terminal, _Page.files];
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colorset.rail,
        border: Border(top: BorderSide(color: Colorset.stroke)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final page in direct)
              _item(
                page.icon,
                page.label,
                selected == page,
                () => navigate(page),
              ),
            _item(
              LucideIcons.ellipsis,
              '更多',
              !direct.contains(selected),
              onMore,
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(IconData icon, String label, bool active, VoidCallback action) =>
      Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: action,
            child: SizedBox(
              height: 55,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 19,
                    color: active ? Colorset.accent : Colorset.secondary,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: active ? Colorset.accent : Colorset.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _HostPicker extends StatefulWidget {
  const _HostPicker({required this.hosts});
  final List<HostProfile> hosts;

  @override
  State<_HostPicker> createState() => _HostPickerState();
}

class _HostPickerState extends State<_HostPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final results = widget.hosts
        .where((host) => host.matches(_query))
        .take(30)
        .toList();
    return FormDialog(
      title: '选择主机',
      icon: LucideIcons.server,
      actions: [
        ActionButton(
          '关闭',
          kind: ButtonStyleKind.text,
          onPressed: () => Navigator.pop(context),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SearchBox(
            hint: '搜索主机',
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 8),
          if (results.isEmpty)
            const Padding(
              padding: EdgeInsets.all(10),
              child: Text(
                '未找到主机。可以在主机管理中添加连接。',
                style: TextStyle(color: Colorset.secondary),
              ),
            ),
          for (final host in results)
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              leading: Icon(
                hostGlyph(host).$1,
                size: 17,
                color: hostGlyph(host).$2,
              ),
              title: Text(host.name),
              subtitle: Text(
                host.address,
                style: const TextStyle(fontFamily: Colorset.mono, fontSize: 11),
              ),
              onTap: () => Navigator.pop(context, host),
            ),
        ],
      ),
    );
  }
}

class _WorkspaceSearch extends StatefulWidget {
  const _WorkspaceSearch({required this.hosts, required this.snippets});
  final List<HostProfile> hosts;
  final List<Snippet> snippets;
  @override
  State<_WorkspaceSearch> createState() => _WorkspaceSearchState();
}

class _WorkspaceSearchState extends State<_WorkspaceSearch> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final hosts = widget.hosts
        .where((item) => item.matches(_query))
        .take(6)
        .toList();
    final snippets = widget.snippets
        .where((item) => item.matches(_query))
        .take(6)
        .toList();
    return FormDialog(
      title: '搜索工作区',
      icon: LucideIcons.search,
      actions: [
        ActionButton(
          '关闭',
          kind: ButtonStyleKind.text,
          onPressed: () => Navigator.pop(context),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SearchBox(
            hint: '输入主机名、地址或命令',
            autofocus: true,
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 9),
          if (hosts.isEmpty && snippets.isEmpty)
            const Padding(
              padding: EdgeInsets.all(11),
              child: Text(
                '未找到匹配项',
                style: TextStyle(color: Colorset.secondary),
              ),
            ),
          for (final host in hosts)
            _entry(hostGlyph(host).$1, host.name, host.address, host),
          if (hosts.isNotEmpty && snippets.isNotEmpty) const Divider(height: 1),
          for (final snippet in snippets)
            _entry(
              snippetGlyph(snippet).$1,
              snippet.name,
              snippet.command,
              snippet,
            ),
        ],
      ),
    );
  }

  Widget _entry(IconData icon, String title, String detail, Object result) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 6),
        dense: true,
        leading: Icon(icon, size: 17, color: Colorset.accent),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontFamily: Colorset.mono, fontSize: 11),
        ),
        trailing: const Icon(
          LucideIcons.arrowUpRight,
          size: 14,
          color: Colorset.muted,
        ),
        onTap: () => Navigator.pop(context, result),
      );
}
