import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Saves [csv] as [fileName] through the browser's download. A byte order
/// mark first, so Excel reads the text as UTF-8.
void downloadCsv(String fileName, String csv) {
  final bytes = utf8.encode('\uFEFF$csv');
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..click();
  web.URL.revokeObjectURL(url);
}
