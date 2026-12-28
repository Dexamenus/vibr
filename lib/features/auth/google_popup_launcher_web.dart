import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';

import 'package:web/web.dart' as web;

// Launch Google OAuth popup & return id_token (atau null kalau cancel).
//
// Flow:
//   1. Build OAuth URL (implicit id_token flow + nonce + state buat CSRF guard).
//   2. window.open popup ke accounts.google.com.
//   3. User pilih akun + consent di halaman Google (bukan di app kita).
//   4. Google redirect popup ke /google_callback.html dengan #id_token=... .
//   5. google_callback.html postMessage balik ke opener → kita resolve.
//
// Desain tombol Flutter nggak tersentuh — popup + consent screen punya Google.
Future<String?> launchGoogleSignInPopup(String clientId) async {
  final origin = web.window.location.origin;
  final redirectUri = '$origin/google_callback.html';
  final nonce = _randomUrlSafe(16);
  final state = _randomUrlSafe(16);

  final url = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
    'client_id': clientId,
    'redirect_uri': redirectUri,
    'response_type': 'id_token',
    'scope': 'openid email profile',
    'nonce': nonce,
    'state': state,
    'prompt': 'select_account',
  }).toString();

  final completer = Completer<String?>();
  late JSFunction listener;

  void finish(String? value) {
    if (completer.isCompleted) return;
    web.window.removeEventListener('message', listener);
    completer.complete(value);
  }

  listener = ((web.MessageEvent event) {
    if (event.origin != origin) return; // only trust our own origin
    final data = event.data;
    if (data == null) return;
    final map = data.dartify();
    if (map is! Map) return;
    if (map['type'] != 'vibr-google-signin') return;
    // CSRF guard: state harus match.
    if (map['state'] != state) return;
    final error = map['error'];
    if (error is String && error.isNotEmpty) {
      finish(null);
      return;
    }
    final idToken = map['idToken'];
    finish(idToken is String ? idToken : null);
  }).toJS;

  web.window.addEventListener('message', listener);

  final popup = web.window.open(
    url,
    'vibr_google_signin',
    'width=520,height=640,resizable=yes,scrollbars=yes',
  );

  // Timeout 5 menit kalau popup hang.
  Timer(const Duration(minutes: 5), () => finish(null));

  // Deteksi user close popup tanpa login (biar nggak gantung).
  Timer.periodic(const Duration(milliseconds: 500), (timer) {
    if (completer.isCompleted) {
      timer.cancel();
      return;
    }
    if (popup == null) {
      timer.cancel();
      finish(null);
      return;
    }
    if (popup.closed) {
      timer.cancel();
      // Kasih waktu 400ms buat message late-arriving.
      Timer(const Duration(milliseconds: 400), () => finish(null));
    }
  });

  return completer.future;
}

String _randomUrlSafe(int bytes) {
  final rnd = Random.secure();
  final buf = List<int>.generate(bytes, (_) => rnd.nextInt(256));
  return base64Url.encode(buf).replaceAll('=', '');
}
