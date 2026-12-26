import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

class BackupIo {
  BackupIo._();

  static Future<void> exportJsonFile({
    required String fileName,
    required String jsonContent,
    required String subject,
  }) async {
    final blob = web.Blob(
      [jsonContent.toJS].toJS,
      web.BlobPropertyBag(type: 'application/json'),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = fileName
      ..style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
  }

  static Future<String?> pickAndReadJsonFile() async {
    final completer = Completer<String?>();
    final input = web.document.createElement('input') as web.HTMLInputElement
      ..type = 'file'
      ..accept = '.json,application/json';

    input.onChange.listen((_) {
      final files = input.files;
      if (files == null || files.length == 0) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files.item(0);
      if (file == null) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final reader = web.FileReader();
      reader.onLoadEnd.listen((_) {
        if (completer.isCompleted) return;
        if (reader.error != null) {
          completer.completeError(
            const FormatException('Failed to read the selected file.'),
          );
          return;
        }
        final result = reader.result;
        if (result.isA<JSString>()) {
          completer.complete((result as JSString).toDart);
        } else {
          completer.completeError(
            const FormatException('Could not read the selected file.'),
          );
        }
      });
      reader.readAsText(file);
    });

    input.click();
    return completer.future;
  }
}
