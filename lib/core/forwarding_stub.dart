import 'package:dartssh2/dartssh2.dart';

class LocalForward {
  int get port => 0;
  String get destination => '';
  Future<void> close() async {}
}

Future<LocalForward> startLocalForward(
  SSHClient client,
  String host,
  int remotePort,
  int localPort,
) async => throw UnsupportedError('浏览器无法监听本地端口。');
