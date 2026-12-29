import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

// Buka halaman login resmi di tab browser dalam aplikasi, lalu cek status ke
// server sampai terhubung. Callback OAuth diterima server, bukan aplikasi.
//
// Returns:
//   true  = connected (checkConnected balikin true)
//   false = user kembali ke aplikasi tanpa selesai / timeout
Future<bool> launchOAuthPopupAndPoll({
  required String url,
  required Future<bool> Function() checkConnected,
  Duration pollInterval = const Duration(seconds: 2),
  Duration timeout = const Duration(minutes: 5),
  String windowName = 'vibr_oauth',
  int width = 520,
  int height = 640,
}) async {
  final completer = Completer<bool>();

  Future<bool> check() async {
    try {
      return await checkConnected();
    } catch (_) {
      return false; // Gangguan sesaat, dicek lagi nanti.
    }
  }

  void finish(bool value) {
    if (!completer.isCompleted) completer.complete(value);
  }

  // Setelah user kembali, beri server waktu menyimpan token.
  Future<void> onReturned() async {
    for (var attempt = 0; attempt < 3 && !completer.isCompleted; attempt++) {
      if (await check()) return finish(true);
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    finish(false);
  }

  var left = false;
  final lifecycle = AppLifecycleListener(
    onHide: () => left = true,
    onResume: () {
      if (!left) return;
      left = false;
      onReturned();
    },
  );

  Timer? poll;
  Timer? limit;
  try {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.inAppBrowserView,
    );
    if (!opened) throw StateError('Browser tidak dapat dibuka.');

    var checking = false;
    poll = Timer.periodic(pollInterval, (_) async {
      if (checking || completer.isCompleted) return;
      checking = true;
      if (await check()) finish(true);
      checking = false;
    });
    limit = Timer(timeout, () => finish(false));
    return await completer.future;
  } finally {
    poll?.cancel();
    limit?.cancel();
    lifecycle.dispose();
  }
}
