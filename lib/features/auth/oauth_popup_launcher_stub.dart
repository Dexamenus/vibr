import 'dart:async';

// Stub buat non-web. Mobile idealnya pakai url_launcher atau in-app browser;
// belum di-implement karena fokus Flutter web untuk sekarang.
Future<bool> launchOAuthPopupAndPoll({
  required String url,
  required Future<bool> Function() checkConnected,
  Duration pollInterval = const Duration(seconds: 2),
  Duration timeout = const Duration(minutes: 5),
  String windowName = 'vibr_oauth',
  int width = 520,
  int height = 640,
}) async {
  throw UnsupportedError(
    'OAuth popup launcher hanya untuk web. Mobile: pakai in-app browser.',
  );
}
