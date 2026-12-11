import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<bool> saveFile(
  String filename,
  Stream<List<int>> data, {
  void Function(int bytes)? onProgress,
}) async {
  final bytes = BytesBuilder();
  await for (final chunk in data) {
    bytes.add(chunk);
    onProgress?.call(bytes.length);
  }
  final blob = web.Blob(<JSAny>[bytes.takeBytes().toJS].toJS);
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(
    const Duration(seconds: 2),
    () => web.URL.revokeObjectURL(url),
  );
  return true;
}
