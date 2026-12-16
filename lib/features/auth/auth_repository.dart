import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';

abstract interface class AccessTokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureAccessTokenStore implements AccessTokenStore {
  SecureAccessTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'vibr.backend_access_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _tokenKey);

  @override
  Future<void> write(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _tokenKey);
}

class GoogleAuthResult {
  const GoogleAuthResult({
    required this.accessToken,
    required this.user,
    required this.isNewUser,
  });

  final String accessToken;
  final Map<String, dynamic> user;
  final bool isNewUser;
}

class AuthRepository {
  factory AuthRepository({ApiClient? apiClient, AccessTokenStore? tokenStore}) {
    final store = tokenStore ?? SecureAccessTokenStore();
    return AuthRepository._(
      apiClient ?? ApiClient(tokenProvider: store.read),
      store,
    );
  }

  const AuthRepository._(this._apiClient, this._tokenStore);

  final ApiClient _apiClient;
  final AccessTokenStore _tokenStore;

  Future<GoogleAuthResult> signInWithGoogle(String idToken) async {
    if (idToken.trim().isEmpty) {
      throw const ApiException(message: 'Token Google kosong.');
    }

    final response = await _apiClient.post(
      'auth/google',
      body: {'idToken': idToken},
      authenticated: false,
    );
    if (response is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Server mengirim data login Google yang tidak valid.',
      );
    }

    final accessToken = response['accessToken'];
    final user = response['user'];
    final isNewUser = response['isNewUser'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        user is! Map<String, dynamic> ||
        isNewUser is! bool) {
      throw const ApiException(
        message: 'Server mengirim data login Google yang tidak lengkap.',
      );
    }

    await _tokenStore.write(accessToken);
    return GoogleAuthResult(
      accessToken: accessToken,
      user: user,
      isNewUser: isNewUser,
    );
  }

  Future<String?> readAccessToken() => _tokenStore.read();

  Future<void> signOut() => _tokenStore.clear();

  void close() => _apiClient.close();
}
