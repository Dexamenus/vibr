import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_repository.dart';

class CaptionResult {
  const CaptionResult({required this.caption, required this.hashtags});

  final String caption;
  final List<String> hashtags;

  String formatted() {
    if (hashtags.isEmpty) return caption;
    final tagLine = hashtags.map((t) => '#$t').join(' ');
    return '$caption\n\n$tagLine';
  }
}

class AiRepository {
  AiRepository({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(tokenProvider: SecureAccessTokenStore().read);

  final ApiClient _apiClient;

  Future<CaptionResult> captionFromImage({
    required String imageUrl,
    String? platform,
    String? tone,
    String language = 'id',
    String? brandContext,
    int hashtagCount = 5,
  }) async {
    final response = await _apiClient.post(
      'gemini/caption-from-image',
      body: {
        'imageUrl': imageUrl,
        if (platform != null) 'platform': platform,
        if (tone != null) 'tone': tone,
        'language': language,
        if (brandContext != null && brandContext.isNotEmpty)
          'brandContext': brandContext,
        'hashtagCount': hashtagCount,
      },
      // Gemini vision + fetch image bisa 30-60s; kasih headroom 90s.
      timeout: const Duration(seconds: 90),
    );
    if (response is! Map) {
      throw const ApiException(message: 'Respons caption tidak valid.');
    }
    final caption = response['caption'] as String?;
    if (caption == null || caption.isEmpty) {
      throw const ApiException(message: 'Caption kosong dari server.');
    }
    final rawTags = response['hashtags'];
    final hashtags = rawTags is List
        ? rawTags.whereType<String>().toList(growable: false)
        : const <String>[];
    return CaptionResult(caption: caption, hashtags: hashtags);
  }

  void close() => _apiClient.close();
}
