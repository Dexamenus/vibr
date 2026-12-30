import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_repository.dart';

// Platform enum di backend: 'facebook', 'instagram', 'threads' (lowercase).
class SocialPlatform {
  static const facebook = 'facebook';
  static const instagram = 'instagram';
  static const threads = 'threads';
}

// Representasi akun sosial yang sudah di-connect ke brand.
class SocialAccount {
  const SocialAccount({
    required this.id,
    required this.platform,
    required this.handle,
    this.displayName,
    this.avatarUrl,
    this.status = 'connected',
  });

  final String id;
  final String platform; // 'facebook' | 'instagram' | 'threads'
  final String handle;
  final String? displayName;
  final String? avatarUrl;
  final String status;

  bool get isDisconnected => status.toLowerCase() == 'disconnected';

  /// Username atau nama akun yang ditampilkan di UI (mis. @Gezsyx / nama halaman).
  String get preferredAccountName {
    final name = displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final rawHandle = handle.trim();
    if (rawHandle.isNotEmpty) return rawHandle;
    return '';
  }

  factory SocialAccount.fromJson(Map<String, dynamic> json) {
    String? readText(List<String> keys) {
      for (final key in keys) {
        final value = json[key]?.toString().trim();
        if (value != null && value.isNotEmpty) return value;
      }
      return null;
    }

    final accountName = readText(const ['accountName', 'account_name']);
    final username = readText(const ['username', 'handle']);
    final displayName = readText(const ['displayName', 'display_name']);
    final accountId = readText(const ['accountId', 'account_id']);

    final resolvedHandle = username ?? accountName ?? accountId ?? '';
    final resolvedDisplayName =
        displayName ?? accountName ?? username ?? accountId;

    return SocialAccount(
      id: (json['id'] ?? '').toString(),
      platform: (json['platform'] ?? '').toString().toLowerCase(),
      handle: resolvedHandle,
      displayName: resolvedDisplayName,
      avatarUrl: readText(const ['avatarUrl', 'avatar_url']),
      status: readText(const ['status'])?.toLowerCase() ?? 'connected',
    );
  }
}

class SocialAccountRepository {
  SocialAccountRepository({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(tokenProvider: SecureAccessTokenStore().read);

  final ApiClient _apiClient;

  // Daftar platform yang sudah di-implement di backend (FB/IG/Threads).
  // FE pakai buat enable/disable tombol Connect.
  Future<List<String>> listSupportedPlatforms() async {
    final response = await _apiClient.get(
      'social/oauth/providers',
      authenticated: false,
    );
    if (response is! Map || response['platforms'] is! List) return const [];
    return (response['platforms'] as List)
        .map((e) => e.toString())
        .toList(growable: false);
  }

  // Mulai OAuth flow. Backend return URL untuk FE buka di popup.
  Future<String> getConnectUrl({
    required String platform,
    required String brandId,
  }) async {
    final response = await _apiClient.get(
      'social/oauth/$platform/connect',
      query: {'brandId': brandId},
    );
    if (response is! Map || response['url'] is! String) {
      throw const ApiException(
        message: 'Server tidak mengirim URL otorisasi platform.',
      );
    }
    return response['url'] as String;
  }

  // List akun yang sudah terconnect untuk brand ini.
  Future<List<SocialAccount>> listForBrand(String brandId) async {
    final response = await _apiClient.get('brands/$brandId/social-accounts');
    if (response is! List) return const [];
    return response
        .whereType<Map<String, dynamic>>()
        .map(SocialAccount.fromJson)
        .toList(growable: false);
  }

  // Cek apakah brand sudah punya akun untuk platform tertentu.
  Future<bool> isConnected({
    required String brandId,
    required String platform,
  }) async {
    try {
      final accounts = await listForBrand(brandId);
      final target = platform.toLowerCase();
      return accounts.any(
        (a) => a.platform.toLowerCase() == target && !a.isDisconnected,
      );
    } on ApiException {
      return false;
    }
  }

  Future<void> disconnect(String accountId) async {
    await _apiClient.delete('social-accounts/$accountId');
  }

  void close() => _apiClient.close();
}
