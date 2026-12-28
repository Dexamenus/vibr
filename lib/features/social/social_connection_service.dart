import 'package:flutter/foundation.dart';

import '../auth/oauth_popup_launcher.dart';
import 'social_account_repository.dart';

// Wrap SocialAccountRepository buat flow connect per-platform.
// Dipakai connections_screen + brand_setup_screen.
class SocialConnectionService {
  SocialConnectionService({SocialAccountRepository? repository})
      : _repo = repository ?? SocialAccountRepository();

  final SocialAccountRepository _repo;

  // Mulai OAuth untuk platform ini + brand ini. Return true kalau akun
  // berhasil ter-connect (terdeteksi via polling /social-accounts).
  Future<bool> connect({
    required String platform,
    required String brandId,
  }) async {
    if (!kIsWeb) {
      throw UnsupportedError(
        'OAuth $platform via web dulu. Mobile belum di-wire.',
      );
    }
    final url = await _repo.getConnectUrl(
      platform: platform,
      brandId: brandId,
    );
    return launchOAuthPopupAndPoll(
      url: url,
      checkConnected: () => _repo.isConnected(
        brandId: brandId,
        platform: platform,
      ),
      windowName: 'vibr_${platform}_oauth',
    );
  }

  Future<List<SocialAccount>> list(String brandId) => _repo.listForBrand(brandId);

  Future<bool> isConnected({
    required String brandId,
    required String platform,
  }) =>
      _repo.isConnected(brandId: brandId, platform: platform);

  Future<void> disconnect(String accountId) => _repo.disconnect(accountId);

  void close() => _repo.close();
}
