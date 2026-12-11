import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:xterm/xterm.dart';

import '../core/workspace_session.dart';
import 'design.dart';

const _terminalTheme = TerminalTheme(
  cursor: Colorset.accent,
  selection: Color(0xff4e3a45),
  foreground: Color(0xffd7d4dc),
  background: Color(0xff121217),
  black: Color(0xff26252b),
  red: Color(0xfff18c97),
  green: Color(0xff83d6ad),
  yellow: Color(0xffeeb47b),
  blue: Color(0xff90b8ff),
  magenta: Color(0xffc2a5f6),
  cyan: Color(0xff8cd7de),
  white: Color(0xffdedbe0),
  brightBlack: Color(0xff8d8999),
  brightRed: Color(0xffff9fa5),
  brightGreen: Colorset.green,
  brightYellow: Colorset.accent,
  brightBlue: Colorset.blue,
  brightMagenta: Colorset.purple,
  brightCyan: Color(0xff9ae0dc),
  brightWhite: Colorset.ink,
  searchHitBackground: Color(0xff624d39),
  searchHitBackgroundCurrent: Color(0xff9e6b3e),
  searchHitForeground: Colorset.ink,
);

class TerminalPanel extends StatelessWidget {
  const TerminalPanel({
    super.key,
    required this.sessions,
    required this.active,
    required this.fontSize,
    required this.onSelect,
    required this.onClose,
    required this.onNew,
    required this.onFiles,
    required this.onForward,
    required this.onReconnect,
    this.onExpand,
  });

  final List<WorkspaceSession> sessions;
  final WorkspaceSession? active;
  final double fontSize;
  final ValueChanged<WorkspaceSession> onSelect;
  final ValueChanged<WorkspaceSession> onClose;
  final ValueChanged<WorkspaceSession> onReconnect;
  final VoidCallback onNew;
  final VoidCallback onFiles;
  final VoidCallback onForward;
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    final session = active;
    if (session == null) {
      return EmptyPanel(
        LucideIcons.squareTerminal,
        '还没有打开的终端',
        '选择已保存的主机或新建 SSH 连接。',
        action: ActionButton('打开会话', icon: LucideIcons.plus, onPressed: onNew),
      );
    }
    return Panel(
      color: const Color(0xff121217),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Column(
          children: [
            Container(
              height: 46,
              color: Colorset.surface,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final item in sessions)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: _tab(item),
                            ),
                          IconAction(LucideIcons.plus, '打开会话', onNew),
                        ],
                      ),
                    ),
                  ),
                  if (session.ready)
                    IconAction(LucideIcons.folderOpen, 'SFTP 文件传输', onFiles),
                  if (onExpand != null)
                    IconAction(LucideIcons.maximize2, '展开终端', onExpand)
                  else
                    IconAction(
                      LucideIcons.network,
                      '本地端口转发',
                      session.canStartForward ? onForward : null,
                    ),
                  _menu(context, session),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1),
            if (session.state == SessionState.connecting)
              const LinearProgressIndicator(
                minHeight: 2,
                color: Colorset.accent,
                backgroundColor: Colorset.stroke,
              ),
            Expanded(
              child: _TerminalViewport(
                key: ValueKey(session.id),
                session: session,
                fontSize: fontSize,
              ),
            ),
            const Divider(height: 1, thickness: 1),
            Container(
              height: 42,
              color: Colorset.surface,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        spacing: 5,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(right: 4),
                            child: Icon(
                              LucideIcons.keyboard,
                              size: 15,
                              color: Colorset.muted,
                            ),
                          ),
                          _key('Esc', session, TerminalKey.escape),
                          _key('Tab', session, TerminalKey.tab),
                          _key('Ctrl+C', session, TerminalKey.keyC, ctrl: true),
                          _key('Ctrl+D', session, TerminalKey.keyD, ctrl: true),
                          _key('↑', session, TerminalKey.arrowUp),
                          _key('↓', session, TerminalKey.arrowDown),
                          _key('←', session, TerminalKey.arrowLeft),
                          _key('→', session, TerminalKey.arrowRight),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  StatusDot(_stateColor(session)),
                  const SizedBox(width: 6),
                  Text(
                    _stateLabel(session),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colorset.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(WorkspaceSession session) {
    final selected = session == active;
    return Material(
      color: selected ? Colorset.raised : Colors.transparent,
      borderRadius: BorderRadius.circular(7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: () => onSelect(session),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(9, 8, 2, 8),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.terminal,
                    size: 14,
                    color: selected ? Colorset.accent : Colorset.secondary,
                  ),
                  const SizedBox(width: 7),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 145),
                    child: Text(
                      session.host.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? Colorset.ink : Colorset.secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  StatusDot(_stateColor(session), size: 5),
                ],
              ),
            ),
          ),
          IconAction(LucideIcons.x, '关闭标签页', () => onClose(session), size: 29),
        ],
      ),
    );
  }

  Widget _menu(
    BuildContext context,
    WorkspaceSession session,
  ) => PopupMenuButton<String>(
    tooltip: '终端操作',
    icon: const Icon(LucideIcons.ellipsis, size: 17, color: Colorset.secondary),
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints(minWidth: 155),
    position: PopupMenuPosition.under,
    onSelected: (action) async {
      switch (action) {
        case 'copy':
          final selection = session.controller.selection;
          if (selection == null) {
            feedback(context, '请选择终端中的文本。');
          } else {
            await Clipboard.setData(
              ClipboardData(text: session.terminal.buffer.getText(selection)),
            );
            if (context.mounted) feedback(context, '已复制选中文字');
          }
        case 'paste':
          final data = await Clipboard.getData(Clipboard.kTextPlain);
          if (data?.text case final text?) session.insert(text);
        case 'forward':
          onForward();
        case 'disconnect':
          session.disconnect();
        case 'reconnect':
          onReconnect(session);
      }
    },
    itemBuilder: (context) => [
      const PopupMenuItem(value: 'copy', child: Text('复制选中文字')),
      PopupMenuItem(
        value: 'paste',
        enabled: session.terminalReady,
        child: const Text('粘贴'),
      ),
      if (onExpand != null && !session.host.demo)
        PopupMenuItem(
          value: 'forward',
          enabled: session.canStartForward,
          child: const Text('本地端口转发'),
        ),
      if (session.ready || session.state == SessionState.connecting)
        const PopupMenuItem(value: 'disconnect', child: Text('断开连接'))
      else
        const PopupMenuItem(value: 'reconnect', child: Text('重新连接')),
    ],
  );

  Widget _key(
    String label,
    WorkspaceSession session,
    TerminalKey key, {
    bool ctrl = false,
  }) => TextButton(
    onPressed: session.terminalReady
        ? () => session.sendKey(key, ctrl: ctrl)
        : null,
    style: TextButton.styleFrom(
      backgroundColor: Colorset.raised,
      foregroundColor: Colorset.secondary,
      minimumSize: const Size(24, 25),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: const BorderSide(color: Colorset.stroke),
      ),
      textStyle: const TextStyle(fontFamily: Colorset.mono, fontSize: 10),
    ),
    child: Text(label),
  );

  Color _stateColor(WorkspaceSession session) => switch (session.state) {
    SessionState.ready => Colorset.green,
    SessionState.connecting => Colorset.accent,
    SessionState.closed => Colorset.muted,
    SessionState.failed => Colorset.danger,
  };

  String _stateLabel(WorkspaceSession session) => switch (session.state) {
    SessionState.ready => session.host.demo ? '演示会话' : '已连接',
    SessionState.connecting => '连接中',
    SessionState.closed => '已断开',
    SessionState.failed => '连接失败',
  };
}

class _TerminalViewport extends StatelessWidget {
  const _TerminalViewport({
    super.key,
    required this.session,
    required this.fontSize,
  });

  final WorkspaceSession session;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final mobile = switch (Theme.of(context).platform) {
      TargetPlatform.android || TargetPlatform.iOS => true,
      _ => false,
    };
    return TerminalView(
      session.terminal,
      controller: session.controller,
      focusNode: session.focus,
      theme: _terminalTheme,
      padding: const EdgeInsets.fromLTRB(15, 14, 12, 9),
      textStyle: TerminalStyle(
        fontSize: fontSize,
        fontFamily: Colorset.mono,
        fontFamilyFallback: Colorset.fallback,
        height: 1.4,
      ),
      deleteDetection: mobile,
      alwaysShowCursor: session.terminalReady,
      readOnly: !session.terminalReady,
    );
  }
}
