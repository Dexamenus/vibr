// Stub buat non-web. Mobile pakai GoogleSignIn.authenticate() langsung tanpa
// popup window.
Future<String?> launchGoogleSignInPopup(String clientId) async {
  throw UnsupportedError(
    'Popup Google hanya tersedia di web. Mobile pakai authenticate() native.',
  );
}
