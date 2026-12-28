import 'dart:async';

import 'package:web/web.dart' as web;

// Buka popup OAuth + polling status endpoint sampai connected atau user tutup
// popup. Pattern dipakai Canva, Meta, Threads — semuanya backend-mediated OAuth
// (backend yang handle redirect ke provider + simpan token; FE cuma nge-poke).
//
// Returns:
//   true  = connected (checkConnected balikin true)
//   false = user tutup popup / timeout / error
Future<bool> launchOAuthPopupAndPoll({
  required String url,
  required Future<bool> Function() checkConnected,
  Duration pollInterval = const Duration(seconds: 2),
  Duration timeout = const Duration(minutes: 5),
  String windowName = 'vibr_oauth',
  int width = 520,
  int height = 640,
}) async {
  final popup = web.window.open(
    url,
    windowName,
    'width=$width,height=$height,resizable=yes,scrollbars=yes',
  );

  if (popup == null) {
    throw StateError(
      'Popup gagal terbuka. Cek browser popup blocker untuk localhost.',
    );
  }

  final completer = Completer<bool>();

  void finish(bool value) {
    if (completer.isCompleted) return;
    completer.complete(value);
  }

  // Polling status endpoint.
  final pollTimer = Timer.periodic(pollInterval, (timer) async {
    if (completer.isCompleted) {
      timer.cancel();
      return;
    }
    try {
      final connected = await checkConnected();
      if (connected) {
        timer.cancel();
        if (!popup.closed) popup.close();
        finish(true);
      }
    } catch (_) {
      // Transient error, lanjut poll.
    }
  });

  // Fallback timeout.
  final timeoutTimer = Timer(timeout, () {
    pollTimer.cancel();
    if (!popup.closed) popup.close();
    finish(false);
  });

  // Deteksi user tutup popup manual.
  Timer.periodic(const Duration(milliseconds: 500), (timer) async {
    if (completer.isCompleted) {
      timer.cancel();
      return;
    }
    if (popup.closed) {
      timer.cancel();
      // Kasih waktu 2 detik final buat sync — kadang backend simpan token
      // persis saat popup closing.
      try {
        final connected = await checkConnected();
        if (connected) {
          pollTimer.cancel();
          timeoutTimer.cancel();
          finish(true);
          return;
        }
      } catch (_) {}
      pollTimer.cancel();
      timeoutTimer.cancel();
      finish(false);
    }
  });

  return completer.future;
}
