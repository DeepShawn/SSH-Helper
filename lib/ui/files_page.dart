import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/models.dart';
import '../core/remote_files.dart';
import '../core/save_file.dart';
import '../core/workspace_session.dart';
import 'design.dart';

class FilesPage extends StatelessWidget {
  const FilesPage({
    super.key,
    required this.sessions,
    required this.active,
    required this.onSelect,
    required this.onNew,
  });

  final List<WorkspaceSession> sessions;
  final WorkspaceSession? active;
  final ValueChanged<WorkspaceSession> onSelect;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final available = sessions.where((session) => session.ready).toList();
    final selected = available.contains(active)
        ? active
        : available.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageTitle(
          '文件传输',
          '使用 SFTP 浏览远程目录并上传或下载文件。',
          actions: [
            ActionButton('连接主机', icon: LucideIcons.plus, onPressed: onNew),
          ],
        ),
        const SizedBox(height: 20),
        if (selected == null)
          EmptyPanel(
            LucideIcons.folderOpen,
            '选择远程主机',
            '打开 SSH 或 SFTP 会话以访问远程文件。',
            action: ActionButton(
              '选择主机',
              kind: ButtonStyleKind.primary,
              onPressed: onNew,
            ),
          )
        else ...[
          SizedBox(
            width: 350,
            child: DropdownButtonFormField<WorkspaceSession>(
              key: ValueKey(selected.id),
              initialValue: selected,
              isExpanded: true,
              decoration: const InputDecoration(labelText: '当前主机会话'),
              items: [
                for (final session in available)
                  DropdownMenuItem(
                    value: session,
                    child: Text(
                      session.host.demo
                          ? '${session.host.name} · 演示'
                          : session.host.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) onSelect(value);
              },
            ),
          ),
          const SizedBox(height: 13),
          _FileBrowser(key: ValueKey(selected.id), session: selected),
        ],
      ],
    );
  }
}

class _FileBrowser extends StatefulWidget {
  const _FileBrowser({super.key, required this.session});
  final WorkspaceSession session;

  @override
  State<_FileBrowser> createState() => _FileBrowserState();
}

class _FileBrowserState extends State<_FileBrowser> {
  final _address = TextEditingController();
  RemoteFiles? _files;
  List<RemoteEntry> _entries = [];
  String? _path;
  String? _error;
  String? _activity;
  double? _progress;
  bool _loading = true;
  final _progressClock = Stopwatch();

  @override
  void initState() {
    super.initState();
    unawaited(_load('.'));
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _load(String requested) async {
    if (_loading && _path != null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final files = _files ??= await widget.session.files().timeout(
        const Duration(seconds: 15),
      );
      final path = await files
          .absolute(requested)
          .timeout(const Duration(seconds: 15));
      final entries = await files
          .list(path)
          .timeout(const Duration(seconds: 20));
      entries.sort((left, right) {
        if (left.directory != right.directory) return left.directory ? -1 : 1;
        return left.name.toLowerCase().compareTo(right.name.toLowerCase());
      });
      if (!mounted) return;
      setState(() {
        _path = path;
        _address.text = path;
        _entries = entries;
      });
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _message(Object error) => switch (error) {
    SftpStatusError(code: SftpStatusCode.permissionDenied) =>
      '服务器拒绝操作，请检查文件权限。',
    SftpStatusError(code: SftpStatusCode.noSuchFile) => '远程文件或目录已不存在。',
    SftpStatusError() => '服务器拒绝操作。请检查名称是否已存在、目录是否为空，以及账户权限。',
    SSHChannelRequestError() || SSHChannelOpenError() => '服务器未能打开 SFTP 子系统。',
    TimeoutException() => 'SFTP 请求超时，请检查连接。',
    StateError(:final message) => message,
    _ => '文件操作失败，请检查连接、权限和本机存储空间。',
  };

  void _updateProgress(int bytes, int? total) {
    if (!mounted || total == null || total <= 0) return;
    if (_progressClock.isRunning &&
        _progressClock.elapsedMilliseconds < 90 &&
        bytes < total) {
      return;
    }
    _progressClock
      ..reset()
      ..start();
    setState(() => _progress = (bytes / total).clamp(0, 1));
  }

  Future<void> _operation(
    String label,
    Future<void> Function(RemoteFiles, String) operation, {
    bool refresh = false,
  }) async {
    final path = _path;
    final files = _files;
    if (path == null || files == null || _activity != null || _loading) return;
    setState(() {
      _activity = label;
      _progress = null;
      _error = null;
    });
    try {
      await operation(files, path);
      if (refresh && mounted) await _load(path);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      _progressClock
        ..stop()
        ..reset();
      if (mounted) {
        setState(() {
          _activity = null;
          _progress = null;
        });
      }
    }
  }

  Future<void> _upload() => _operation('上传文件', (files, path) async {
    final source = await openFile();
    if (source == null) return;
    if (!validFileName(source.name)) throw StateError('文件名无效。');
    final total = await source.length();
    if (mounted) setState(() => _activity = '上传 ${source.name}');
    await files.upload(
      remotePath(path, source.name),
      source.openRead(),
      (bytes) => _updateProgress(bytes, total),
    );
    if (mounted) feedback(context, '上传完成');
  }, refresh: true);

  Future<void> _download(RemoteEntry entry) =>
      _operation('下载 ${entry.name}', (files, path) async {
        final downloaded = await saveFile(
          entry.name,
          files.download(remotePath(path, entry.name)),
          onProgress: (bytes) => _updateProgress(bytes, entry.size),
        );
        if (mounted && downloaded) feedback(context, '下载完成');
      });

  Future<void> _create() async {
    final name = await _requestName('新建远程目录', '');
    if (name == null) return;
    await _operation(
      '正在创建目录',
      (files, path) => files.mkdir(remotePath(path, name)),
      refresh: true,
    );
  }

  Future<void> _rename(RemoteEntry entry) async {
    final name = await _requestName('重命名', entry.name);
    if (name == null || entry.name == name) return;
    await _operation(
      '正在重命名',
      (files, path) =>
          files.rename(remotePath(path, entry.name), remotePath(path, name)),
      refresh: true,
    );
  }

  Future<void> _delete(RemoteEntry entry) async {
    final accepted = await confirmAction(
      context,
      '删除远程文件',
      '要删除当前主机上的「${entry.name}」吗？目录需为空。',
      '删除',
      destructive: true,
    );
    if (!accepted) return;
    await _operation(
      '正在删除',
      (files, path) => files.remove(
        remotePath(path, entry.name),
        directory: entry.directory,
      ),
      refresh: true,
    );
  }

  Future<String?> _requestName(String title, String initial) async {
    var name = initial;
    final form = GlobalKey<FormState>();
    return showDialog<String>(
      context: context,
      builder: (context) {
        void submit() {
          if (form.currentState!.validate()) Navigator.pop(context, name);
        }

        return FormDialog(
          title: title,
          icon: LucideIcons.folder,
          actions: [
            ActionButton(
              '取消',
              kind: ButtonStyleKind.text,
              onPressed: () => Navigator.pop(context),
            ),
            ActionButton(
              '保存',
              kind: ButtonStyleKind.primary,
              onPressed: submit,
            ),
          ],
          child: Form(
            key: form,
            child: TextFormField(
              initialValue: initial,
              autofocus: true,
              decoration: const InputDecoration(labelText: '名称'),
              onChanged: (value) => name = value,
              onFieldSubmitted: (_) => submit(),
              validator: (value) =>
                  validFileName(value ?? '') ? null : '请输入有效的文件名',
            ),
          ),
        );
      },
    );
  }

  String get _parent {
    final path = _path ?? '/';
    return path.lastIndexOf('/') > 0
        ? path.substring(0, path.lastIndexOf('/'))
        : '/';
  }

  @override
  Widget build(BuildContext context) {
    final busy = _loading || _activity != null;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                IconAction(
                  LucideIcons.arrowUp,
                  '返回上一级',
                  busy || _path == null || _path == '/'
                      ? null
                      : () => _load(_parent),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: TextField(
                    controller: _address,
                    enabled: !busy,
                    style: const TextStyle(
                      fontFamily: Colorset.mono,
                      fontSize: 12,
                    ),
                    decoration: const InputDecoration(hintText: '远程目录'),
                    onSubmitted: (path) => _load(path.isEmpty ? '.' : path),
                  ),
                ),
                const SizedBox(width: 4),
                IconAction(
                  LucideIcons.refreshCw,
                  '刷新目录',
                  busy ? null : () => _load(_path ?? '.'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionButton(
                  '上传',
                  icon: LucideIcons.upload,
                  kind: ButtonStyleKind.primary,
                  onPressed: busy || _path == null ? null : _upload,
                ),
                ActionButton(
                  '新建目录',
                  icon: LucideIcons.folderPlus,
                  onPressed: busy || _path == null ? null : _create,
                ),
                if (widget.session.host.demo)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Pill('演示文件', color: Colorset.accent),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (busy)
            LinearProgressIndicator(
              value: _activity == null ? null : _progress,
              minHeight: 2,
            ),
          if (_activity case final label?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                label,
                style: const TextStyle(fontSize: 12, color: Colorset.secondary),
              ),
            ),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                error,
                style: const TextStyle(fontSize: 13, color: Colorset.danger),
              ),
            ),
          if (_entries.isEmpty && _path != null && !busy)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  '此目录为空',
                  style: TextStyle(color: Colorset.secondary),
                ),
              ),
            ),
          for (final entry in _entries) _fileRow(entry, busy),
        ],
      ),
    );
  }

  Widget _fileRow(RemoteEntry entry, bool busy) {
    final icon = entry.directory
        ? LucideIcons.folder
        : entry.link
        ? LucideIcons.link2
        : LucideIcons.file;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.only(left: 15, right: 8),
      leading: Icon(
        icon,
        size: 17,
        color: entry.directory ? Colorset.accent : Colorset.secondary,
      ),
      title: Text(
        entry.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13),
      ),
      subtitle: entry.directory || entry.size == null
          ? null
          : Text(
              _formatSize(entry.size!),
              style: const TextStyle(
                fontFamily: Colorset.mono,
                fontSize: 10,
                color: Colorset.muted,
              ),
            ),
      onTap: busy
          ? null
          : entry.directory || entry.link
          ? () => _load(remotePath(_path!, entry.name))
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!entry.directory && !entry.link)
            IconAction(
              LucideIcons.download,
              '下载 ${entry.name}',
              busy ? null : () => _download(entry),
            ),
          PopupMenuButton<String>(
            enabled: !busy,
            tooltip: '文件操作',
            icon: const Icon(LucideIcons.ellipsis, size: 17),
            onSelected: (action) {
              switch (action) {
                case 'download':
                  _download(entry);
                case 'rename':
                  _rename(entry);
                case 'delete':
                  _delete(entry);
              }
            },
            itemBuilder: (context) => [
              if (entry.link)
                const PopupMenuItem(value: 'download', child: Text('下载目标文件')),
              const PopupMenuItem(value: 'rename', child: Text('重命名')),
              const PopupMenuItem(value: 'delete', child: Text('删除')),
            ],
          ),
        ],
      ),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}
