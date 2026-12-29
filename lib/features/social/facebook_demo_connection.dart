import 'backend_social_connection.dart';
import 'social_account_repository.dart';

// Nama class dipertahankan buat backward compat, tapi behavior sekarang
// hit backend real via BackendSocialConnection. Suffix "Demo" historical.
class FacebookDemoConnection {
  FacebookDemoConnection()
      : _backend = BackendSocialConnection(platform: SocialPlatform.facebook);

  final BackendSocialConnection _backend;

  bool get connected => _backend.connected;
  String get account => _backend.account.isEmpty ? _fallbackLabel : _backend.account;
  String? get lastError => _backend.lastError;

  static const _fallbackLabel = 'Facebook Page';

  Future<bool> load() => _backend.load();
  Future<bool> authorize() => _backend.authorize();
  Future<bool> disconnect() => _backend.disconnect();

  void close() => _backend.close();
}
