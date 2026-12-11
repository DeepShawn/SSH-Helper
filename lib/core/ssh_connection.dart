import 'dart:async';
import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';

import 'models.dart';

typedef VerifyHostKey = FutureOr<bool> Function(
  HostProfile host,
  String algorithm,
  String fingerprint,
);
typedef AnswerChallenge = Future<List<String>?> Function(
  HostProfile host,
  SSHUserInfoRequest request,
);

class SshConnection {
  final _clients = <SSHClient>[];
  bool _closed = false;
  SftpClient? _files;
  Future<SftpClient>? _openingFiles;

  SSHClient get client => _clients.last;
  Future<void> get done => client.done;
  bool get isClosed => _closed || _clients.isEmpty || client.isClosed;

  Future<void> open({
    required List<HostProfile> route,
    required Map<String, Credentials> credentials,
    required VerifyHostKey verify,
    required AnswerChallenge challenge,
  }) async {
    const connectTimeout = Duration(seconds: 15);
    try {
      for (final host in route) {
        if (_closed || host.demo) throw StateError('连接已取消');
        final secret = credentials[host.id];
        final keyPairs = host.auth == HostAuth.key
            ? SSHKeyPair.fromPem(
                secret!.pem.trim(),
                secret.passphrase.isEmpty ? null : secret.passphrase,
              )
            : null;
        final socket = _clients.isEmpty
            ? await SSHSocket.connect(
                host.host,
                host.port,
                timeout: connectTimeout,
              )
            : await client
                  .forwardLocal(host.host, host.port)
                  .timeout(
                    connectTimeout,
                    onTimeout: () {
                      close();
                      throw TimeoutException('跳板主机连接超时');
                    },
                  );
        if (_closed) {
          socket.destroy();
          throw StateError('连接已取消');
        }
        final password = host.auth == HostAuth.password
            ? secret?.password
            : null;
        final hop = SSHClient(
          socket,
          username: host.username,
          identities: keyPairs,
          onPasswordRequest: password == null ? null : () => password,
          onUserInfoRequest: (request) => challenge(host, request),
          onVerifyHostKey: (algorithm, fingerprint) =>
              verify(host, algorithm, utf8.decode(fingerprint)),
          handshakeTimeout: const Duration(minutes: 2),
          authTimeout: const Duration(minutes: 2),
          keepAliveInterval: const Duration(seconds: 30),
        );
        _clients.add(hop);
        unawaited(
          hop.done.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
        );
        await hop.authenticated;
      }
    } catch (_) {
      close();
      rethrow;
    }
  }

  Future<SSHSession> openShell(int width, int height) => client
      .shell(
        pty: SSHPtyConfig(width: width, height: height),
      )
      .timeout(const Duration(seconds: 20));

  Future<SftpClient> files() async {
    if (isClosed) throw StateError('会话已经关闭');
    if (_files case final files?) return files;
    final pending = _openingFiles ??= client.sftp();
    try {
      return _files = await pending;
    } finally {
      _openingFiles = null;
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    for (final client in _clients.reversed) {
      client.close();
    }
  }
}

String connectionError(Object error) => switch (error) {
  SSHHostkeyError() => '主机指纹未通过验证，连接已中止。',
  SSHAuthAbortError(:final reason?) => connectionError(reason),
  SSHKeyDecryptError() => '无法解密私钥，请核对私钥口令。',
  SSHKeyDecodeError() || FormatException() => '无法读取私钥或连接配置，请检查格式。',
  SSHAuthError() => '身份验证失败，请核对用户名、密码、私钥和服务器认证设置。',
  SSHChannelOpenError() => '服务器拒绝打开 SSH 通道，请检查终端和转发权限。',
  SSHChannelRequestError() => '服务器拒绝终端或子系统请求，请检查 SSH 配置。',
  SSHHandshakeError() => 'SSH 握手失败，请核对地址、端口和服务器支持的算法。',
  TimeoutException() => '连接超时，请检查网络与 SSH 服务端口。',
  _ => '无法建立连接，请检查主机地址、网络和 SSH 服务。',
};
