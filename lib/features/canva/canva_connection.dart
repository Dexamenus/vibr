import 'package:flutter/foundation.dart';

import '../auth/oauth_popup_launcher.dart';
import 'canva_repository.dart';

// Status koneksi Canva user. Call backend buat:
//   - check(): GET /api/canva/oauth/status
//   - authorize(): GET /api/canva/oauth/connect → popup → poll status
//   - disconnect(): DELETE /api/canva/oauth/disconnect
class CanvaConnection extends ChangeNotifier {
  CanvaConnection({CanvaRepository? repository})
      : _repo = repository ?? CanvaRepository();

  final CanvaRepository _repo;
  bool _connected = false;

  bool get connected => _connected;

  Future<bool> check() async {
    _connected = await _repo.getConnectionStatus();
    notifyListeners();
    return _connected;
  }

  Future<void> authorize() async {
    if (!kIsWeb) {
      // TODO(mobile): pakai url_launcher atau flutter_appauth.
      throw UnsupportedError(
        'Koneksi Canva via web dulu. Mobile belum di-wire.',
      );
    }
    final url = await _repo.getConnectUrl();
    final ok = await launchOAuthPopupAndPoll(
      url: url,
      checkConnected: _repo.getConnectionStatus,
      windowName: 'vibr_canva_oauth',
    );
    _connected = ok;
    notifyListeners();
    if (!ok) {
      throw Exception('Canva belum terhubung — otorisasi dibatalkan atau gagal.');
    }
  }

  Future<void> disconnectCanva() async {
    await _repo.disconnect();
    _connected = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _repo.close();
    super.dispose();
  }
}
