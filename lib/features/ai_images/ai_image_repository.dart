import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_flow.dart';
import '../auth/auth_repository.dart';
import '../media/media_repository.dart';

/// Gambar jadi dari server. Server sudah menyimpannya ke Pustaka.
class AiImage {
  const AiImage({required this.id, required this.url});
  final String id;
  final String url;
}

/// Buat Gambar dan Hapus BG: kirim permintaan, lalu tunggu server selesai.
/// Tidak memakai Canva.
class AiImageRepository {
  AiImageRepository({
    ApiClient? apiClient,
    MediaRepository? media,
    this.pollInterval = const Duration(seconds: 3),
  }) : _api =
           apiClient ?? ApiClient(tokenProvider: SecureAccessTokenStore().read),
       _media = media ?? MediaRepository();

  final ApiClient _api;
  final MediaRepository _media;
  final Duration pollInterval;

  Future<AiImage> generate({
    required String prompt,
    String? style,
    String? tone,
    required String aspectRatio,
    Uint8List? reference,
  }) async {
    final brandId = await _brandId();
    final referenceId = reference == null
        ? null
        : await _media.uploadImage(
            brandId: brandId,
            bytes: reference,
            filename: 'referensi.jpg',
            mimeType: 'image/jpeg',
          );
    final normalizedStyle = style?.trim();
    final normalizedTone = tone?.trim();
    final job = await _api.post(
      'brands/$brandId/ai-jobs/generate-image',
      body: {
        'prompt': prompt,
        if (normalizedStyle != null &&
            normalizedStyle.isNotEmpty &&
            normalizedStyle.toLowerCase() != 'none')
          'style': normalizedStyle,
        if (normalizedTone != null &&
            normalizedTone.isNotEmpty &&
            normalizedTone.toLowerCase() != 'none')
          'tone': normalizedTone,
        'aspectRatio': aspectRatio,
        if (referenceId != null) 'referenceAssetId': referenceId,
      },
    );
    return _waitFor(job);
  }

  Future<AiImage> removeBackground({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    final brandId = await _brandId();
    final assetId = await _media.uploadImage(
      brandId: brandId,
      bytes: bytes,
      filename: filename,
      mimeType: mimeType,
    );
    final job = await _api.post(
      'brands/$brandId/ai-jobs/remove-background',
      body: {'mediaAssetId': assetId},
    );
    return _waitFor(job);
  }

  Future<Uint8List> download(String url) => _media.fetchImageBytes(url);

  Future<AiImage> _waitFor(Object? created) async {
    final id = created is Map ? created['id']?.toString() : null;
    if (id == null) {
      throw const ApiException(
        message: 'Server mengirim data yang tidak valid.',
      );
    }
    final deadline = DateTime.now().add(const Duration(minutes: 4));
    var networkFailures = 0;
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(pollInterval);
      final Object? job;
      try {
        job = await _api.get('ai-jobs/$id');
        networkFailures = 0;
      } on ApiException catch (error) {
        // Sinyal putus sebentar tidak membatalkan gambar yang sedang dibuat.
        if (error.statusCode != null || ++networkFailures >= 5) rethrow;
        continue;
      }
      if (job is! Map) continue;
      if (job['status'] == 'failed') {
        final output = job['outputJson'];
        final reason = output is Map ? output['error']?.toString() : null;
        throw ApiException(message: reason ?? 'Gambar gagal diproses.');
      }
      final asset = job['resultAsset'];
      if (job['status'] == 'completed' && asset is Map) {
        return AiImage(
          id: asset['id'].toString(),
          url: (asset['url'] ?? '').toString(),
        );
      }
    }
    throw const ApiException(
      message: 'Prosesnya terlalu lama. Coba lagi sebentar lagi.',
    );
  }

  Future<String> _brandId() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
    if (id == null || id.isEmpty) {
      throw const ApiException(
        message: 'Selesaikan pengaturan brand dulu sebelum memakai fitur ini.',
      );
    }
    return id;
  }

  void close() {
    _api.close();
    _media.close();
  }
}
