import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_repository.dart';

class CanvaRepository {
  CanvaRepository({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(tokenProvider: SecureAccessTokenStore().read);

  final ApiClient _apiClient;

  // Returns Canva authorization URL (dengan PKCE + state) buat popup OAuth.
  Future<String> getConnectUrl() async {
    final response = await _apiClient.get('canva/oauth/connect');
    if (response is! Map || response['url'] is! String) {
      throw const ApiException(
        message: 'Server tidak mengirim URL otorisasi Canva.',
      );
    }
    return response['url'] as String;
  }

  Future<bool> getConnectionStatus() async {
    try {
      final response = await _apiClient.get('canva/oauth/status');
      if (response is Map && response['connected'] == true) return true;
      return false;
    } on ApiException {
      // 404 / 401 = belum connect.
      return false;
    }
  }

  Future<void> disconnect() async {
    await _apiClient.delete('canva/oauth/disconnect');
  }

  void close() => _apiClient.close();
}
