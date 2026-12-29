import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

// Trigger browser download: bikin Blob dari bytes → object URL → anchor click.
Future<bool> savePng(Uint8List bytes, String filename) async {
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'image/png'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  // Delay revoke supaya browser keburu baca blob.
  Future<void>.delayed(const Duration(seconds: 1), () {
    web.URL.revokeObjectURL(url);
  });
  return true;
}

Future<bool> openExternalUrl(String url) async {
  web.window.open(url, '_blank');
  return true;
}
