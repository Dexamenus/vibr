import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_repository.dart';
import '../schedule/post_schedule.dart';

// Published post pakai shape yang mirip schedule brief (karena asal-usulnya
// dari schedule yang berstatus 'published').
class PublishedPostRepository {
  PublishedPostRepository({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(tokenProvider: SecureAccessTokenStore().read);

  final ApiClient _apiClient;

  Future<List<PostScheduleBrief>> list({
    required String brandId,
    String? platform,
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _apiClient.get(
      'brands/$brandId/published-posts',
      query: {
        if (platform != null) 'platform': platform,
        'page': page,
        'limit': limit,
      },
    );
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
    throw const ApiException(
      message: 'Server mengirim data published post yang tidak valid.',
    );
  }

  Future<Map<String, dynamic>> findOne(String id) async {
    final response = await _apiClient.get('published-posts/$id');
    if (response is! Map<String, dynamic>) {
      throw const ApiException(message: 'Data published post tidak valid.');
    }
    return response;
  }

  void close() => _apiClient.close();
}
