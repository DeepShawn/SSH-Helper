import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/widgets.dart';
import 'package:xterm/xterm.dart';

import 'forwarding.dart';
import 'models.dart';
import 'remote_files.dart';
import 'ssh_connection.dart';

enum SessionState { connecting, ready, closed, failed }

class WorkspaceSession extends ChangeNotifier {
  WorkspaceSession(this.host, {this.filesOnly = false}) {
    terminal.onOutput = _write;
    terminal.onResize = (columns, rows, width, height) {
      if (ready && columns > 0 && rows > 0) {
        _shell?.resizeTerminal(columns, rows, width, height);
      }
    };
    if (host.demo) {
      state = SessionState.ready;
      _files = DemoFiles(host.username);
      _demo = _DemoTerminal(terminal, host);
    } else {
      terminal.write('Connecting to ${host.address} ...\r\n');
    }
  }

  final HostProfile host;
  final bool filesOnly;
  final id = newId();
  final terminal = Terminal(maxLines: 4000);
  final controller = TerminalController();
  final focus = FocusNode();
  final _streams = <StreamSubscription<String>>[];
  final forwards = <LocalForward>[];
  SessionState state = SessionState.connecting;
  String? error;
  SshConnection? _connection;
  SSHSession? _shell;
  RemoteFiles? _files;
  _DemoTerminal? _demo;
  bool _disposed = false;

  bool get ready => state == SessionState.ready;
  bool get terminalReady => ready && !filesOnly;
  bool get canStartForward => ready && !host.demo;
  bool get canRunOperations => terminalReady && !host.demo;

  Future<void> launch({
    required List<HostProfile> route,
    required Map<String, Credentials> credentials,
    required VerifyHostKey verify,
    required AnswerChallenge challenge,
  }) async {
    if (state != SessionState.connecting) return;
    final connection = _connection = SshConnection();
    try {
      await connection.open(
        route: route,
        credentials: credentials,
        verify: verify,
        challenge: challenge,
      );
      final shell = filesOnly
          ? null
          : await connection.openShell(
              terminal.viewWidth.clamp(1, 1000),
              terminal.viewHeight.clamp(1, 1000),
            );
      if (_disposed || state != SessionState.connecting) return;
      _shell = shell;
      state = SessionState.ready;
      notifyListeners();
      if (shell == null) {
        terminal.write('\r\nSFTP 文件会话已连接。\r\n');
      } else {
        _read(shell.stdout);
        _read(shell.stderr);
        unawaited(
          shell.done.then<void>(
            (_) => _finish(),
            onError: (Object _) => _finish(),
          ),
        );
      }
      unawaited(
        connection.done.then<void>(
          (_) => _finish(),
          onError: (Object _) => _finish(),
        ),
      );
    } catch (failure) {
      connection.close();
      if (!_disposed && state == SessionState.connecting) {
        state = SessionState.failed;
        error = connectionError(failure);
        terminal.write('\r\n\x1b[31m$error\x1b[0m\r\n');
        notifyListeners();
      }
    }
  }

  void _read(Stream<Uint8List> bytes) => _streams.add(
    bytes
        .cast<List<int>>()
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen((data) {
          if (!_disposed) terminal.write(data);
        }, onError: (Object _) => _finish()),
  );

  void _write(String data) {
    if (!ready) return;
    if (host.demo) {
      _demo?.input(data);
    } else {
      _shell?.write(Uint8List.fromList(utf8.encode(data)));
    }
  }

  void insert(String command) {
    if (terminalReady) terminal.paste(command);
  }

  void sendKey(TerminalKey key, {bool ctrl = false, bool alt = false}) {
    if (terminalReady) terminal.keyInput(key, ctrl: ctrl, alt: alt);
  }

  Future<SSHSession> openOperation(String command) async {
    final connection = _connection;
    if (!canRunOperations || connection == null || connection.isClosed) {
      throw StateError('请选择已连接的 SSH 终端。');
    }
    final channel = connection.client.execute(command);
    return channel.timeout(
      const Duration(seconds: 20),
      onTimeout: () {
        // A server that replies late may already have started the command.
        unawaited(
          channel.then<void>(
            (session) => session.close(),
            onError: (Object _, StackTrace _) {},
          ),
        );
        throw TimeoutException('服务器未确认任务是否已启动。');
      },
    );
  }

  Future<RemoteFiles> files() async {
    if (!ready) throw StateError('请先连接远程主机。');
    return _files ??= SshFiles(await _connection!.files());
  }

  Future<LocalForward> addForward(
    String host,
    int remotePort,
    int localPort,
  ) async {
    if (!canStartForward) throw StateError('请先建立 SSH 连接。');
    final forward = await startLocalForward(
      _connection!.client,
      host,
      remotePort,
      localPort,
    );
    if (!ready || _disposed) {
      await forward.close();
      throw StateError('会话已关闭。');
    }
    forwards.add(forward);
    notifyListeners();
    return forward;
  }

  Future<SSHForwardChannel> openDesktopChannel(String host, int port) async {
    final connection = _connection;
    if (!canStartForward || connection == null || connection.isClosed) {
      throw StateError('请先建立 SSH 连接。');
    }
    final request = connection.client.forwardLocal(host, port);
    return request.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        unawaited(
          request.then<void>(
            (channel) => channel.destroy(),
            onError: (Object _, StackTrace _) {},
          ),
        );
        throw TimeoutException('连接远程桌面服务超时。');
      },
    );
  }

  Future<void> removeForward(LocalForward forward) async {
    await forward.close();
    forwards.remove(forward);
    if (!_disposed) notifyListeners();
  }

  void disconnect() => _finish();

  void _finish() {
    if (_disposed ||
        state == SessionState.closed ||
        state == SessionState.failed) {
      return;
    }
    state = SessionState.closed;
    _connection?.close();
    for (final forward in forwards) {
      unawaited(forward.close());
    }
    forwards.clear();
    terminal.write('\r\n\x1b[90m[会话已断开]\x1b[0m\r\n');
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _connection?.close();
    for (final stream in _streams) {
      unawaited(stream.cancel());
    }
    for (final forward in forwards) {
      unawaited(forward.close());
    }
    controller.dispose();
    focus.dispose();
    super.dispose();
  }
}

class _DemoTerminal {
  _DemoTerminal(this.terminal, this.host) {
    terminal.write('\x1b[38;5;243m# SSH Helper · 本地演示\r\n\x1b[0m');
    terminal.write(
      '\x1b[38;5;215m\$\x1b[0m ssh ${host.username}@${host.host}\r\n',
    );
    terminal.write('Welcome to Ubuntu 24.04 LTS\r\n\r\n');
    _prompt();
    input('uptime\r');
  }

  final Terminal terminal;
  final HostProfile host;
  final _history = <String>[];
  String _line = '';
  int _historyPosition = 0;

  void _prompt() => terminal.write(
    '\x1b[38;5;114m${host.username}@demo\x1b[0m:\x1b[38;5;147m~\x1b[0m\$ ',
  );

  void input(String data) {
    if (data == '\x1b[A' || data == '\x1b[B') {
      final offset = data.endsWith('A') ? -1 : 1;
      _historyPosition = (_historyPosition + offset).clamp(0, _history.length);
      final value = _historyPosition == _history.length
          ? ''
          : _history[_historyPosition];
      terminal.write('\b \b' * _line.runes.length);
      _line = value;
      terminal.write(_line);
      return;
    }
    if (data.startsWith('\x1b')) return;
    for (final rune in data.runes) {
      switch (rune) {
        case 10:
        case 13:
          final command = _line.trim();
          _line = '';
          terminal.write('\r\n');
          if (command.isNotEmpty) _history.add(command);
          _historyPosition = _history.length;
          _run(command);
          _prompt();
        case 3:
          _line = '';
          terminal.write('^C\r\n');
          _prompt();
        case 8:
        case 127:
          if (_line.isNotEmpty) {
            _line = String.fromCharCodes(
              _line.runes.take(_line.runes.length - 1),
            );
            terminal.write('\b \b');
          }
        default:
          if (rune >= 32 && _line.length < 4096) {
            final letter = String.fromCharCode(rune);
            _line += letter;
            terminal.write(letter);
          }
      }
    }
  }

  void _run(String command) {
    final output = switch (command) {
      '' => '',
      'clear' => '\x1b[2J\x1b[H',
      'uptime' => ' 10:42:18 up 7 days,  2 users,  load average: 0.12, 0.08, 0.05\r\n\r\n',
      'df -h' => 'Filesystem   Size  Used Avail Use% Mounted on\r\n/dev/vda1     80G   24G   56G  30% /\r\n',
      'free -h' => '              total    used    free   available\r\nMem:           7.8Gi   2.1Gi   4.3Gi   5.5Gi\r\n',
      'ls' || 'ls -la' || 'ls -lah' => 'drwxr-xr-x  logs/\r\ndrwxr-xr-x  projects/\r\n-rw-r--r--  README.txt\r\n',
      'pwd' => '/home/${host.username}\r\n',
      'whoami' => '${host.username}\r\n',
      'docker ps' => 'CONTAINER ID   IMAGE          STATUS        NAMES\r\nc80d8a32b412   nginx:alpine   Up 7 days     web\r\n',
      'journalctl -p err -n 30 --no-pager' => '-- No entries --\r\n',
      'help' => 'Try: uptime, df -h, free -h, ls -lah, pwd, whoami, clear\r\n',
      _ when command.startsWith('echo ') => '${command.substring(5)}\r\n',
      _ => '演示环境仅模拟部分命令。输入 help 查看列表。\r\n',
    };
    terminal.write(output);
  }
}
