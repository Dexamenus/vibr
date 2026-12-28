import 'backend_social_connection.dart';
import 'social_account_repository.dart';

// Nama class dipertahankan (backward compat) — behavior sekarang hit backend
// real via BackendSocialConnection.
class InstagramDemoConnection {
  InstagramDemoConnection()
      : _backend = BackendSocialConnection(platform: SocialPlatform.instagram);

  final BackendSocialConnection _backend;

  bool get connected => _backend.connected;
  String get account => _backend.account.isEmpty ? _fallbackLabel : _backend.account;
  String? get lastError => _backend.lastError;

  static const _fallbackLabel = 'Instagram Business';

  Future<bool> load() => _backend.load();
  Future<bool> authorize() => _backend.authorize();
  Future<bool> disconnect() => _backend.disconnect();

  void close() => _backend.close();
}
