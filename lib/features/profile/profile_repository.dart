import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_repository.dart';

class UserProfile {
  const UserProfile({required this.name, required this.email});

  final String name;
  final String email;

  factory UserProfile.fromJson(Map<dynamic, dynamic> json) => UserProfile(
    name: json['name']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
  );
}

class ProfileRepository {
  ProfileRepository({ApiClient? apiClient})
    : _apiClient =
          apiClient ?? ApiClient(tokenProvider: SecureAccessTokenStore().read);

  final ApiClient _apiClient;

  Future<UserProfile> me() async => _parse(await _apiClient.get('users/me'));

  // Email tidak bisa diubah lewat API, jadi hanya nama yang dikirim.
  Future<UserProfile> updateName(String name) async =>
      _parse(await _apiClient.patch('users/me', body: {'name': name}));

  // Menghapus akun beserta semua datanya di server. Tidak bisa dibatalkan.
  Future<void> deleteAccount() =>
      _apiClient.delete('users/me', timeout: const Duration(seconds: 90));

  UserProfile _parse(Object? response) {
    if (response is! Map) {
      throw const ApiException(message: 'Data profil dari server tidak valid.');
    }
    return UserProfile.fromJson(response);
  }

  void close() => _apiClient.close();
}
