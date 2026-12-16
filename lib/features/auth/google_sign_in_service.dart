import 'package:google_sign_in/google_sign_in.dart';

import '../../core/network/api_config.dart';

class GoogleSignInService {
  GoogleSignInService({GoogleSignIn? googleSignIn})
    : _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final GoogleSignIn _googleSignIn;
  Future<void>? _initializeFuture;

  Future<String?> requestIdToken() async {
    final serverClientId = ApiConfig.googleServerClientId.trim();
    if (serverClientId.isEmpty) {
      throw StateError(
        'Google Sign-In belum dikonfigurasi. Isi GOOGLE_WEB_CLIENT_ID saat '
        'menjalankan aplikasi.',
      );
    }

    await (_initializeFuture ??= _googleSignIn.initialize(
      clientId: ApiConfig.googleClientId.trim().isEmpty
          ? null
          : ApiConfig.googleClientId.trim(),
      serverClientId: serverClientId,
    ));

    if (!_googleSignIn.supportsAuthenticate()) {
      throw UnsupportedError(
        'Login Google melalui tombol ini hanya tersedia di Android dan iOS.',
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
}
