import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

import 'models.dart';

String remotePath(String directory, String name) =>
    directory == '/' ? '/$name' : '$directory/$name';

bool validFileName(String name) =>
    name.isNotEmpty &&
    name != '.' &&
    name != '..' &&
    !RegExp(r'[/\x00-\x1f\x7f]').hasMatch(name);

abstract interface class RemoteFiles {
  Future<String> absolute(String path);
  Future<List<RemoteEntry>> list(String path);
  Future<void> mkdir(String path);
  Future<void> rename(String from, String to);
  Future<void> remove(String path, {required bool directory});
  Stream<List<int>> download(String path);
  Future<void> upload(
    String path,
    Stream<List<int>> data,
    void Function(int) onProgress,
  );
}

class SshFiles implements RemoteFiles {
  SshFiles(this._client);
  final SftpClient _client;

  @override
  Future<String> absolute(String path) => _client.absolute(path);

  @override
  Future<List<RemoteEntry>> list(String path) async {
    final entries = <RemoteEntry>[];
    await for (final chunk in _client.readdir(path)) {
      entries.addAll(
        chunk
            .where((entry) => validFileName(entry.filename))
            .map(
              (entry) => RemoteEntry(
                entry.filename,
                directory: entry.attr.isDirectory,
                link: entry.attr.isSymbolicLink,
                size: entry.attr.size,
                modified: entry.attr.modifyTime == null
                    ? null
                    : DateTime.fromMillisecondsSinceEpoch(
                        entry.attr.modifyTime! * 1000,
                      ),
              ),
            ),
      );
    }
    return entries;
  }

  @override
  Future<void> mkdir(String path) => _client.mkdir(path);

  @override
  Future<void> rename(String from, String to) async {
    // Standard SFTP RENAME lets the server reject an existing destination
    // atomically, including when another client creates it concurrently.
    (await _client.handshake).extensions.remove('posix-rename@openssh.com');
    await _client.rename(from, to);
  }

  @override
  Future<void> remove(String path, {required bool directory}) =>
      directory ? _client.rmdir(path) : _client.remove(path);

  @override
  Stream<List<int>> download(String path) async* {
    final info = await _client.stat(path);
    if (!info.isFile) throw StateError('请选择常规文件。');
    final file = await _client.open(path);
    try {
      yield* file.read(length: info.size);
    } finally {
      await file.close();
    }
  }

  @override
  Future<void> upload(
    String path,
    Stream<List<int>> data,
    void Function(int) onProgress,
  ) async {
    final file = await _client.open(
      path,
      mode:
          SftpFileOpenMode.write |
          SftpFileOpenMode.create |
          SftpFileOpenMode.exclusive,
    );
    try {
      await file.write(
        data.map(
          (chunk) => chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
        ),
        onProgress: onProgress,
      );
      await file.close();
    } catch (_) {
      try {
        await file.close();
      } catch (_) {
        // The channel may already be closed.
      }
      try {
        await _client.remove(path);
      } catch (_) {
        throw StateError('上传失败，未能清理远程临时内容，请检查该文件。');
      }
      rethrow;
    }
  }
}

class DemoFiles implements RemoteFiles {
  DemoFiles(String username) : _home = '/home/$username' {
    _entries.addAll({
      '/': null,
      '/home': null,
      _home: null,
      '$_home/logs': null,
      '$_home/projects': null,
      '$_home/README.txt': utf8.encode('SSH Helper 浏览器演示\r\n此文件由本地演示生成。\r\n'),
      '$_home/.profile': utf8.encode('export EDITOR=vim\n'),
      '$_home/logs/app.log': utf8.encode(
        '[INFO] Workspace started.\n[INFO] SSH session ready.\n',
      ),
      '$_home/projects/config.yaml': utf8.encode(
        'workspace: example\nterminal: xterm-256color\n',
      ),
    });
  }

  final String _home;
  final _entries = <String, List<int>?>{};

  @override
  Future<String> absolute(String path) async {
    final parts = <String>[];
    for (final part in (path.startsWith('/') ? path : '$_home/$path').split(
      '/',
    )) {
      if (part == '..') {
        if (parts.isNotEmpty) parts.removeLast();
      } else if (part.isNotEmpty && part != '.') {
        parts.add(part);
      }
    }
    final result = '/${parts.join('/')}';
    if (!_entries.containsKey(result)) throw StateError('找不到该路径。');
    return result;
  }

  @override
  Future<List<RemoteEntry>> list(String path) async {
    if (!_entries.containsKey(path) || _entries[path] != null) {
      throw StateError('找不到该目录。');
    }
    final prefix = path == '/' ? '/' : '$path/';
    return [
      for (final entry in _entries.entries)
        if (entry.key.startsWith(prefix) &&
            validFileName(entry.key.substring(prefix.length)))
          RemoteEntry(
            entry.key.substring(prefix.length),
            directory: entry.value == null,
            size: entry.value?.length,
          ),
    ];
  }

  void _ensureNew(String path) {
    if (_entries.containsKey(path)) throw StateError('目标名称已存在。');
  }

  @override
  Future<void> mkdir(String path) async {
    _ensureNew(path);
    _entries[path] = null;
  }

  @override
  Future<void> rename(String from, String to) async {
    _ensureNew(to);
    final affected = _entries.keys
        .where((key) => key == from || key.startsWith('$from/'))
        .toList();
    if (affected.isEmpty) throw StateError('找不到该文件。');
    for (final key in affected) {
      _entries['$to${key.substring(from.length)}'] = _entries.remove(key);
    }
  }

  @override
  Future<void> remove(String path, {required bool directory}) async {
    if (directory && _entries.keys.any((key) => key.startsWith('$path/'))) {
      throw StateError('目录仍有文件。');
    }
    _entries.remove(path);
  }

  @override
  Stream<List<int>> download(String path) async* {
    final bytes = _entries[path];
    if (bytes == null) throw StateError('找不到该文件。');
    yield bytes;
  }

  @override
  Future<void> upload(
    String path,
    Stream<List<int>> data,
    void Function(int) onProgress,
  ) async {
    _ensureNew(path);
    final bytes = BytesBuilder();
    await for (final chunk in data) {
      if (bytes.length + chunk.length > 8 * 1024 * 1024) {
        throw StateError('演示上传最大支持 8 MB。');
      }
      bytes.add(chunk);
      onProgress(bytes.length);
    }
    _entries[path] = bytes.takeBytes();
  }
}
