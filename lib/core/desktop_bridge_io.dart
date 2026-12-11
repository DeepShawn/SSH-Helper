import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

import 'models.dart';

class VncBridge {
  VncBridge._(this._server, this._assets, this._openChannel) {
    _server.listen(
      (request) => unawaited(
        _serve(request).then<void>(
          (_) {},
          onError: (Object _, StackTrace _) async {
            try {
              await request.response.close();
            } catch (_) {
              // The local viewer may already have disconnected.
            }
          },
        ),
      ),
    );
  }

  final HttpServer _server;
  final Map<String, Uint8List> _assets;
  final Future<SSHForwardChannel> Function() _openChannel;
  final _id = newId();
  WebSocket? _viewer;
  SSHForwardChannel? _channel;
  bool _connecting = false;
  bool _closed = false;

  static Future<VncBridge> start({
    required Map<String, Uint8List> assets,
    required Future<SSHForwardChannel> Function() openChannel,
  }) async => VncBridge._(
    await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    assets,
    openChannel,
  );

  Uri get url => Uri.http('127.0.0.1:${_server.port}', '/$_id/viewer.html');

  Future<void> _serve(HttpRequest request) async {
    final path = request.uri.pathSegments;
    if (_closed ||
        request.method != 'GET' ||
        path.length != 2 ||
        path.first != _id ||
        request.headers.value(HttpHeaders.hostHeader) != url.authority) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    if (path.last == 'socket') {
      if (_connecting ||
          request.headers.value('origin') != url.origin ||
          !WebSocketTransformer.isUpgradeRequest(request)) {
        request.response.statusCode = HttpStatus.forbidden;
        await request.response.close();
        return;
      }
      await _relay(request);
      return;
    }
    final bytes = _assets[path.last];
    final response = request.response;
    if (bytes == null) {
      response.statusCode = HttpStatus.notFound;
    } else {
      response.headers
        ..set(HttpHeaders.cacheControlHeader, 'no-store')
        ..set('Referrer-Policy', 'no-referrer')
        ..set('X-Content-Type-Options', 'nosniff')
        ..set(
          'Content-Security-Policy',
          "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src data: blob:; "
              "connect-src ws://${url.authority}; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
        );
      response.headers.contentType = switch (path.last) {
        'viewer.html' => ContentType.html,
        'viewer.css' => ContentType('text', 'css', charset: 'utf-8'),
        _ => ContentType('text', 'javascript', charset: 'utf-8'),
      };
      response.contentLength = bytes.length;
      response.add(bytes);
    }
    await response.close();
  }

  Future<void> _relay(HttpRequest request) async {
    _connecting = true;
    WebSocket? viewer;
    SSHForwardChannel? channel;
    StreamSubscription<List<int>>? remoteMessages;
    StreamSubscription<dynamic>? localMessages;
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    try {
      final peer = viewer = await WebSocketTransformer.upgrade(
        request,
        protocolSelector: (protocols) =>
            protocols.contains('binary') ? 'binary' : null,
        compression: CompressionOptions.compressionOff,
      );
      if (_closed) return;
      _viewer = viewer;
      final remote = channel = await _openChannel();
      if (_closed) return;
      _channel = channel;
      remoteMessages = remote.stream.listen(
        (bytes) {
          if (peer.readyState == WebSocket.open) peer.add(bytes);
        },
        onDone: finish,
        onError: (Object _) => finish(),
      );
      localMessages = peer.listen(
        (event) {
          if (event is! List<int> || done.isCompleted) {
            finish();
            return;
          }
          try {
            remote.sink.add(event);
          } on StateError {
            finish();
          }
        },
        onDone: finish,
        onError: (Object _) => finish(),
      );
      await done.future;
    } catch (_) {
      // Closing the WebSocket lets the viewer report the lost VNC session.
    } finally {
      await localMessages?.cancel();
      await remoteMessages?.cancel();
      channel?.destroy();
      if (viewer != null) unawaited(_closeViewer(viewer));
      _viewer = null;
      _channel = null;
      _connecting = false;
    }
  }

  Future<void> _closeViewer(WebSocket viewer) async {
    try {
      await viewer.close().timeout(const Duration(seconds: 2));
    } catch (_) {
      // The peer may have closed its side already.
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _channel?.destroy();
    if (_viewer case final viewer?) unawaited(_closeViewer(viewer));
    await _server.close(force: true);
  }
}

Future<bool> openWindowsRdp(int port) async {
  if (!Platform.isWindows) return false;
  final system = Platform.environment['SystemRoot'] ?? r'C:\Windows';
  await Process.start('$system\\System32\\mstsc.exe', [
    '/v:127.0.0.1:$port',
    '/prompt',
  ], mode: ProcessStartMode.detached);
  return true;
}
