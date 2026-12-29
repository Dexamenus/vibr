import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/network/api_config.dart';
import 'google_popup_launcher.dart';

class GoogleSignInService {
  GoogleSignInService({GoogleSignIn? googleSignIn})
    : _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final GoogleSignIn _googleSignIn;
  Future<void>? _initializeFuture;

  Future<void> ensureInitialized() {
    return _initializeFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    final serverClientId = ApiConfig.googleServerClientId.trim();
    if (serverClientId.isEmpty) {
      throw StateError(
        'Google Sign-In belum dikonfigurasi. Isi GOOGLE_WEB_CLIENT_ID saat '
        'menjalankan aplikasi.',
      );
    }
    // Di web, client_id = web client ID; serverClientId tidak dipakai Google JS SDK.
    // Di mobile, kebalikan: clientId = iOS/Android client ID (opsional),
    // serverClientId = web client ID (dipakai buat generate id_token).
    await _googleSignIn.initialize(
      clientId: kIsWeb
          ? serverClientId
          : (ApiConfig.googleClientId.trim().isEmpty
                ? null
                : ApiConfig.googleClientId.trim()),
      serverClientId: kIsWeb ? null : serverClientId,
    );
  }

  // Stream event sign-in dari google_sign_in — dipake auth_flow untuk tangkap
  // sign-in dari tombol resmi Google di web (yang render sendiri iframe-nya).
  Stream<GoogleSignInAuthenticationEvent> get authenticationEvents =>
      _googleSignIn.authenticationEvents;

  // Flow mobile: user tap tombol → authenticate() buka OAuth sheet.
  // Flow web: v7 throw di authenticate() — pakai tombol resmi Google di
  // google_official_button_web.dart yang auto-fire event ke stream di atas.
  Future<String?> requestIdToken() async {
    final serverClientId = ApiConfig.googleServerClientId.trim();
    if (serverClientId.isEmpty) {
      throw StateError(
        'Google Sign-In belum dikonfigurasi. Isi GOOGLE_WEB_CLIENT_ID saat '
        'menjalankan aplikasi.',
      );
    }
    await ensureInitialized();

    if (kIsWeb) {
      // Pakai popup OAuth custom (web/google_callback.html relay id_token).
      // Desain tombol Flutter tetap seperti biasa; popup Google cuma muncul
      // saat user klik.
      final idToken = await launchGoogleSignInPopup(serverClientId);
      if (idToken == null || idToken.isEmpty) {
        // null = user tutup popup / cancel. Return null biar login_screen
        // nggak show error (tutup popup bukan error).
        return null;
      }
      return idToken;
    }

    if (!_googleSignIn.supportsAuthenticate()) {
      throw UnsupportedError(
        'Login Google melalui tombol ini tidak didukung di platform ini.',
      );
    }

    GoogleSignInAccount account;
    try {
      account = await _googleSignIn.authenticate();
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw StateError(
        'Google tidak memberikan ID token. Periksa konfigurasi OAuth client.',
      );
    }
    return idToken;
  }

  // Ekstrak idToken dari event sign-in (nullable). Dipanggil subscriber stream.
  static String? idTokenFromEvent(GoogleSignInAuthenticationEvent event) {
    if (event is! GoogleSignInAuthenticationEventSignIn) return null;
    return event.user.authentication.idToken;
  }
}
