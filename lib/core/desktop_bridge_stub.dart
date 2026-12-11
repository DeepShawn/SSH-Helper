import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

class VncBridge {
  Uri get url => throw UnsupportedError('浏览器演示使用示例会话。');

  static Future<VncBridge> start({
    required Map<String, Uint8List> assets,
    required Future<SSHForwardChannel> Function() openChannel,
  }) async => throw UnsupportedError('浏览器演示使用示例会话。');

  Future<void> close() async {}
}

Future<bool> openWindowsRdp(int port) async => false;
