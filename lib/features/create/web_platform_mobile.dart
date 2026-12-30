import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

const _downloadsChannel = MethodChannel('id.ac.harkatnegeri.vibr/downloads');

/// Simpan PNG langsung ke folder `Download/vibr` (Android via MediaStore tanpa
/// memilih direktori manual; desktop via folder Downloads/vibr).
Future<bool> savePng(Uint8List bytes, String filename) async {
  final safeFilename = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

  if (Platform.isAndroid) {
    final savedPath = await _downloadsChannel.invokeMethod<String>(
      'saveToDownloadsVibr',
      {
        'bytes': bytes,
        'filename': safeFilename,
        'mimeType': 'image/png',
      },
    );
    return savedPath != null && savedPath.isNotEmpty;
  }

  try {
    final downloadsDir = await getDownloadsDirectory();
    if (downloadsDir != null) {
      final vibrDir = Directory(
        '${downloadsDir.path}${Platform.pathSeparator}vibr',
      );
      if (!await vibrDir.exists()) {
        await vibrDir.create(recursive: true);
      }
      final file = File('${vibrDir.path}${Platform.pathSeparator}$safeFilename');
      await file.writeAsBytes(bytes, flush: true);
      return true;
    }
  } catch (_) {
    // Fallback ke file picker jika direktori Downloads tidak tersedia di platform ini.
  }

  final saved = await FilePicker.saveFile(
    fileName: safeFilename,
    bytes: bytes,
    mimeType: 'image/png',
  );
  return saved != null;
}

Future<bool> openExternalUrl(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
