import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_flow.dart';
import '../auth/auth_repository.dart';
import 'insights_models.dart';

class InsightsRepository {
  InsightsRepository({ApiClient? apiClient})
    : _api =
          apiClient ?? ApiClient(tokenProvider: SecureAccessTokenStore().read);

  final ApiClient _api;

  /// [platform] dan [postType] kosong = semua.
  Future<InsightsPerformance> performance({
    required int days,
    String? platform,
    String? postType,
  }) async {
    final response = await _api.get(
      'brands/${await _brandId()}/insights/performance',
      query: {
        'days': days,
        'platform': platform?.toLowerCase(),
        'postType': postType,
      },
    );
    if (response is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Server mengirim data yang tidak valid.',
      );
    }
    return InsightsPerformance.fromJson(response);
  }

  /// Minta server menarik data terbaru dari platform.
  Future<void> sync() async {
    await _api.post(
      'brands/${await _brandId()}/insights/sync',
      timeout: const Duration(seconds: 90),
    );
  }

  Future<List<InsightsComment>> comments() async {
    final response = await _api.get('brands/${await _brandId()}/comments');
    if (response is! Map) {
      throw const ApiException(
        message: 'Server mengirim data yang tidak valid.',
      );
    }
    return [
      for (final key in ['priority', 'recent'])
        if (response[key] case final List rows)
          ...rows.whereType<Map<String, dynamic>>().map(
            InsightsComment.fromJson,
          ),
    ]..sort((a, b) => b.commentedAt.compareTo(a.commentedAt));
  }

  Future<void> setResolved(String commentId, bool resolved) =>
      _api.post('comments/$commentId/${resolved ? 'resolve' : 'reopen'}');

  Future<void> reply(String commentId, String text) => _api.post(
    'comments/$commentId/replies',
    body: {'replyText': text},
    timeout: const Duration(seconds: 45),
  );

  Future<String> _brandId() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
    if (id == null || id.isEmpty) {
      throw const ApiException(
        message: 'Selesaikan pengaturan brand dulu untuk melihat Wawasan.',
      );
    }
    return id;
  }

  void close() => _api.close();
}
