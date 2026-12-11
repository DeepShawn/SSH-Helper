import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';

Future<bool> saveFile(
  String filename,
  Stream<List<int>> data, {
  void Function(int bytes)? onProgress,
}) async {
  final suggestedName = filename.replaceAll(
    RegExp(r'[<>:"/\\|?*\x00-\x1f]'),
    '_',
  );
  final mobile = Platform.isAndroid || Platform.isIOS;
  final location = mobile
      ? null
      : await getSaveLocation(suggestedName: suggestedName);
  if (!mobile && location == null) return false;
  final directory =
      await (location == null
              ? Directory.systemTemp
              : File(location.path).parent)
          .createTemp('.ssh-helper-');
  final temporary = File(
    '${directory.path}${Platform.pathSeparator}$suggestedName',
  );
  try {
    final sink = temporary.openWrite();
    var bytes = 0;
    try {
      await sink.addStream(
        data.map((chunk) {
          bytes += chunk.length;
          onProgress?.call(bytes);
          return chunk;
        }),
      );
    } finally {
      await sink.close();
    }
    if (location != null) {
      await temporary.rename(location.path);
      return true;
    }
    final result = await FlutterFileDialog.saveFile(
      params: SaveFileDialogParams(
        sourceFilePath: temporary.path,
        fileName: suggestedName,
      ),
    );
    return result != null;
  } finally {
    await directory.delete(recursive: true);
  }
}
