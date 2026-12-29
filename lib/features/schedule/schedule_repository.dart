import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_repository.dart';
import 'post_schedule.dart';

class ScheduleRepository {
  ScheduleRepository({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(tokenProvider: SecureAccessTokenStore().read);

  final ApiClient _apiClient;

  // GET /brands/:brandId/schedules?status=&from=&to=&page=&limit=
  Future<List<PostScheduleBrief>> list({
    required String brandId,
    String? status,
    DateTime? from,
    DateTime? to,
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _apiClient.get(
      'brands/$brandId/schedules',
      query: {
        if (status != null) 'status': status,
        if (from != null) 'from': from.toUtc().toIso8601String(),
        if (to != null) 'to': to.toUtc().toIso8601String(),
        'page': page,
        'limit': limit,
      },
    );
    return _parseList(response);
  }

  // GET /brands/:brandId/calendar?month=YYYY-MM
  Future<List<PostScheduleBrief>> calendar({
    required String brandId,
    required DateTime month,
    String? timezone,
  }) async {
    final m =
        '${month.year.toString().padLeft(4, '0')}-${month.month.toString().padLeft(2, '0')}';
    final response = await _apiClient.get(
      'brands/$brandId/calendar',
      query: {'month': m, if (timezone != null) 'timezone': timezone},
    );
    return _parseList(response);
  }

  // POST /brands/:brandId/schedules
  // Satu schedule = satu akun. Buat multi-platform (misal IG+FB): call ini
  // sekali per akun. scheduledAt wajib supaya status = scheduled (bukan draft).
  Future<PostScheduleBrief> create({
    required String brandId,
    required String socialAccountId,
    required String title,
    required String caption,
    required DateTime scheduledAt,
    String? postType, // 'post' | 'story' | 'reel'
    List<String>? mediaAssetIds,
    String? captionId,
  }) async {
    final response = await _apiClient.post(
      'brands/$brandId/schedules',
      body: {
        'socialAccountId': socialAccountId,
        'title': title,
        'caption': caption,
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
        if (postType != null) 'postType': postType,
        if (mediaAssetIds != null && mediaAssetIds.isNotEmpty)
          'mediaAssetIds': mediaAssetIds,
        if (captionId != null) 'captionId': captionId,
      },
    );
    if (response is! Map<String, dynamic>) {
      throw const ApiException(message: 'Server mengirim data schedule yang tidak valid.');
    }
    // Backend return full schedule entity; parse lewat brief (field extra diabaikan).
    return PostScheduleBrief.fromJson(_coerceBriefShape(response));
  }

  Map<String, dynamic> _coerceBriefShape(Map<String, dynamic> raw) {
    // Full schedule entity punya field berbeda (socialAccount nested, caption nested,
    // media array). Convert ke shape brief yang PostScheduleBrief expects.
    final socialAccount = raw['socialAccount'];
    final caption = raw['caption'];
    final media = raw['media'];
    String? thumb;
    if (media is List && media.isNotEmpty) {
      final first = media.first;
      if (first is Map) {
        final asset = first['mediaAsset'];
        if (asset is Map) {
          thumb = (asset['thumbnailUrl'] ?? asset['url'])?.toString();
        }
      }
    }
    return {
      'id': raw['id'],
      'title': raw['title'],
      'status': raw['status'],
      'postType': raw['postType'],
      'scheduledAt': raw['scheduledAt'],
      'publishedAt': raw['publishedAt'],
      'caption': caption is Map ? caption['caption'] : null,
      'thumbnailUrl': thumb,
      'platform': socialAccount is Map ? socialAccount['platform'] : null,
      'accountName': socialAccount is Map ? socialAccount['accountName'] : null,
    };
  }

  Future<void> publishNow(String scheduleId) async {
    await _apiClient.post('schedules/$scheduleId/publish-now');
  }

  Future<void> unschedule(String scheduleId) async {
    await _apiClient.post('schedules/$scheduleId/unschedule');
  }

  Future<void> schedule({
    required String scheduleId,
    required DateTime scheduledAt,
  }) async {
    await _apiClient.post(
      'schedules/$scheduleId/schedule',
      body: {'scheduledAt': scheduledAt.toUtc().toIso8601String()},
    );
  }

  // PATCH /schedules/:id. Yang null tidak diubah.
  Future<void> update(
    String scheduleId, {
    required String title,
    required String caption,
    required DateTime scheduledAt,
    required String postType,
    String? socialAccountId,
    List<String>? mediaAssetIds,
  }) async {
    await _apiClient.patch(
      'schedules/$scheduleId',
      body: {
        'title': title,
        'caption': caption,
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
        'postType': postType,
        if (socialAccountId != null) 'socialAccountId': socialAccountId,
        if (mediaAssetIds != null) 'mediaAssetIds': mediaAssetIds,
      },
    );
  }

  Future<void> delete(String scheduleId) async {
    await _apiClient.delete('schedules/$scheduleId');
  }

  List<PostScheduleBrief> _parseList(Object? response) {
    if (response is Map && response['items'] is List) {
      return (response['items'] as List)
          .whereType<Map<String, dynamic>>()
          .map(PostScheduleBrief.fromJson)
          .toList(growable: false);
    }
    if (response is List) {
      return response
          .whereType<Map<String, dynamic>>()
          .map(PostScheduleBrief.fromJson)
          .toList(growable: false);
    }
    throw const ApiException(message: 'Server mengirim data schedule yang tidak valid.');
  }

  void close() => _apiClient.close();
}
