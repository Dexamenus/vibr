import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

// User memilih lokasi simpan. false = dibatalkan.
Future<bool> savePng(Uint8List bytes, String filename) async {
  final saved = await FilePicker.saveFile(
    fileName: filename,
    bytes: bytes,
    mimeType: 'image/png',
  );
  return saved != null;
}

Future<bool> openExternalUrl(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
