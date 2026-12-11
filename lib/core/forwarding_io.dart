import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';

import 'models.dart';

Future<LocalForward> startLocalForward(
  SSHClient client,
  String host,
  int remotePort,
  int localPort,
) async {
  final server = await ServerSocket.bind(
    InternetAddress.loopbackIPv4,
    localPort,
  );
  if (client.isClosed) {
    await server.close();
    throw StateError('SSH 会话已经关闭');
  }
  return LocalForward._(client, server, host, remotePort);
}

class LocalForward {
  LocalForward._(this._client, this._server, this._host, this._remotePort) {
    _server.listen(_connect);
  }

  final SSHClient _client;
  final ServerSocket _server;
  final String _host;
  final int _remotePort;
  final _sockets = <Socket, SSHForwardChannel?>{};
  bool _closed = false;

  int get port => _server.port;
  String get destination => displayEndpoint(_host, _remotePort);

  Future<void> _connect(Socket local) async {
    if (_closed || _sockets.length >= 40) {
      local.destroy();
      return;
    }
    _sockets[local] = null;
    SSHForwardChannel? remote;
    try {
      remote = await _client.forwardLocal(
        _host,
        _remotePort,
        localHost: local.remoteAddress.address,
        localPort: local.remotePort,
      );
      if (_closed) return;
      _sockets[local] = remote;
      final outbound = local.cast<List<int>>().pipe(remote.sink);
      final inbound = remote.stream.cast<List<int>>().pipe(local);
      await Future.wait([outbound, inbound], eagerError: true);
    } catch (_) {
      // One failed stream must leave the listener available for other clients.
    } finally {
      _sockets.remove(local);
      local.destroy();
      remote?.destroy();
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final done = _server.close();
    for (final entry in _sockets.entries) {
      entry.key.destroy();
      entry.value?.destroy();
    }
    _sockets.clear();
    await done;
  }
}
