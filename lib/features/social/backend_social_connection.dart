import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/user_error_message.dart';
import '../auth/auth_flow.dart';
import '../auth/auth_repository.dart';
import '../brands/brand_repository.dart';
import 'social_account_repository.dart';
import 'social_connection_service.dart';

// Pengganti drop-in buat FacebookDemoConnection / InstagramDemoConnection /
// stub Threads. Same interface (load/authorize/disconnect returning bool)
// tapi di balik layar call backend real via SocialConnectionService.
//
// Brand id dibaca dari SharedPreferences (vibr.current_brand_id) — sama dgn
// yang disimpan sesudah brand setup.
class BackendSocialConnection {
  BackendSocialConnection({
    required this.platform,
    SocialConnectionService? service,
  }) : _service = service ?? SocialConnectionService();

  final String platform; // SocialPlatform.facebook/instagram/threads
  final SocialConnectionService _service;

  bool connected = false;
  String account = '';
  String? _accountId;
  // Pesan error terakhir dari authorize/load/disconnect. Dibaca UI biar user
  // tahu kenapa gagal (mis. brand belum di-setup, backend credential kosong).
  String? lastError;

  Future<String?> _brandId() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
    if (cached != null && cached.isNotEmpty) return cached;
    // Fallback: prefs kosong (mis. habis signOut) tapi backend mungkin punya
    // brand. Fetch dulu, cache ke prefs supaya next call lebih cepat.
    try {
      final repo = BrandRepository(
        tokenReader: SecureAccessTokenStore().read,
      );
      final brands = await repo.listBrands();
      repo.close();
      if (brands.isEmpty) return null;
      final id = brands.first.id;
      await prefs.setString(AuthFlow.currentBrandIdPreferenceKey, id);
      return id;
    } catch (_) {
      return null;
    }
  }

  Future<bool> load() async {
    final brandId = await _brandId();
    if (brandId == null || brandId.isEmpty) {
      connected = false;
      account = '';
      _accountId = null;
      return false;
    }
    try {
      final accounts = await _service.list(brandId);
      final targetPlatform = platform.toLowerCase();
      final match = _firstOrNull(
        accounts.where(
          (a) =>
              a.platform.toLowerCase() == targetPlatform && !a.isDisconnected,
        ),
      );
      connected = match != null;
      account = match?.preferredAccountName ?? '';
      _accountId = match?.id;
    } catch (_) {
      connected = false;
      account = '';
      _accountId = null;
    }
    return connected;
  }

  Future<bool> authorize() async {
    lastError = null;
    final brandId = await _brandId();
    if (brandId == null || brandId.isEmpty) {
      lastError =
          'Brand belum di-setup. Selesaikan onboarding brand dulu sebelum menghubungkan akun sosial.';
      return false;
    }
    try {
      final ok = await _service.connect(
        platform: platform,
        brandId: brandId,
      );
      if (ok) await load();
      if (!ok) {
        lastError =
            'Otorisasi dibatalkan atau popup ditutup sebelum sukses.';
      }
      return ok;
    } catch (error) {
      lastError = formatUserError(error);
      return false;
    }
  }

  Future<bool> disconnect() async {
    if (_accountId == null) {
      // Belum pernah load — load dulu buat dapat accountId.
      await load();
    }
    if (_accountId == null) return true; // nothing to disconnect
    try {
      await _service.disconnect(_accountId!);
      connected = false;
      account = '';
      _accountId = null;
      return true;
    } catch (_) {
      return false;
    }
  }

  void close() => _service.close();

  static T? _firstOrNull<T>(Iterable<T> it) {
    final iter = it.iterator;
    return iter.moveNext() ? iter.current : null;
  }
}
