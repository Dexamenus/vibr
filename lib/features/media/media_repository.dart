import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_repository.dart';

class UploadedMedia {
  const UploadedMedia({required this.id, required this.publicUrl});
  final String id;
  final String publicUrl;
}

class LibraryItem {
  const LibraryItem({
    required this.id,
    required this.filename,
    required this.url,
    required this.origin,
    required this.mimeType,
    required this.createdAt,
    this.thumbnailUrl,
    this.width,
    this.height,
    this.size,
  });

  final String id;
  final String filename;
  final String url;
  final String origin; // 'gallery' | 'image_ai' | 'canva' | 'background_removal'
  final String mimeType;
  final DateTime createdAt;
  final String? thumbnailUrl;
  final int? width;
  final int? height;
  final int? size;

  /// Menentukan kategori filter Pustaka yang konsisten berdasarkan origin
  /// (termasuk menangani desain Canva lama yang sempat tersimpan sebagai image_ai).
  String get categoryLabel {
    final normalized = origin.trim().toLowerCase();
    switch (normalized) {
      case 'canva':
        return 'Buat Canva';
      case 'background_removal':
      case 'remove_bg':
        return 'Hapus BG';
      case 'image_ai':
      case 'ai_image':
        if (filename.trim().toLowerCase().startsWith('design-')) {
          return 'Buat Canva';
        }
        return 'Buat Gambar';
      case 'gallery':
      default:
        return 'Unggahan';
    }
  }

  factory LibraryItem.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['createdAt'] ?? json['created_at'];
    return LibraryItem(
      id: json['id'].toString(),
      filename: (json['filename'] ?? 'untitled').toString(),
      url: (json['url'] ?? '').toString(),
      origin: (json['origin'] ?? 'gallery').toString().trim().toLowerCase(),
      mimeType: (json['mimeType'] ?? json['mime_type'] ?? '').toString(),
      createdAt: createdRaw is String
          ? DateTime.tryParse(createdRaw) ?? DateTime.now()
          : DateTime.now(),
      thumbnailUrl:
          (json['thumbnailUrl'] ?? json['thumbnail_url'])?.toString(),
      width: (json['width'] as num?)?.toInt(),
      height: (json['height'] as num?)?.toInt(),
      size: (json['size'] as num?)?.toInt(),
    );
  }
}

// Flow upload:
//   1. POST /brands/:id/storage/upload-intent → { uploadUrl, storageKey, headers }
//   2. PUT uploadUrl (binary body)
//   3. POST /brands/:id/media { storageKey, filename, mimeType, size } → mediaId
class MediaRepository {
  MediaRepository({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(tokenProvider: SecureAccessTokenStore().read);

  final ApiClient _apiClient;
  final Dio _rawDio = Dio(BaseOptions(validateStatus: (_) => true));

  Future<String> uploadImage({
    required String brandId,
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    final uploaded = await uploadImageWithMeta(
      brandId: brandId,
      bytes: bytes,
      filename: filename,
      mimeType: mimeType,
    );
    return uploaded.id;
  }

  Future<UploadedMedia> uploadImageWithMeta({
    required String brandId,
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    // 1. Get presigned URL
    final intent = await _apiClient.post(
      'brands/$brandId/storage/upload-intent',
      body: {
        'filename': filename,
        'mimeType': mimeType,
        'size': bytes.length,
        'purpose': 'media',
      },
    );
    if (intent is! Map) {
      throw const ApiException(message: 'Upload intent response invalid.');
    }
    final uploadUrl = intent['uploadUrl'] as String?;
    final storageKey = intent['storageKey'] as String?;
    final headers = intent['headers'];
    final httpMethod = (intent['httpMethod'] as String?) ?? 'PUT';
    if (uploadUrl == null || storageKey == null) {
      throw const ApiException(message: 'Upload URL tidak lengkap.');
    }

    // 2. Upload raw bytes ke presigned URL (direct ke MinIO)
    final uploadHeaders = <String, String>{'Content-Type': mimeType};
    if (headers is Map) {
      headers.forEach((k, v) {
        if (v != null) uploadHeaders[k.toString()] = v.toString();
      });
    }
    final uploadResp = await _rawDio.request<dynamic>(
      uploadUrl,
      data: bytes,
      options: Options(
        method: httpMethod.toUpperCase(),
        headers: uploadHeaders,
        contentType: mimeType,
      ),
    );
    final status = uploadResp.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw ApiException(
        message: 'Upload file gagal. Silakan coba lagi.',
        statusCode: status,
      );
    }

    // 3. Register metadata → dapat mediaId
    final meta = await _apiClient.post(
      'brands/$brandId/media',
      body: {
        'storageKey': storageKey,
        'filename': filename,
        'mimeType': mimeType,
        'size': bytes.length,
        'type': _mimeToType(mimeType),
        'origin': 'gallery',
      },
    );
    if (meta is! Map || meta['id'] == null) {
      throw const ApiException(message: 'Register media gagal.');
    }
    final urlFromMeta = meta['url'] as String?;
    return UploadedMedia(
      id: meta['id'].toString(),
      publicUrl: urlFromMeta ?? '',
    );
  }

  // GET /brands/:brandId/media → list media assets untuk Pustaka.
  // Optional filter origin ('image_ai' | 'canva' | 'gallery' | 'background_removal').
  Future<List<LibraryItem>> listLibrary({
    required String brandId,
    String? origin,
  }) async {
    final response = await _apiClient.get(
      'brands/$brandId/media',
      query: {
        if (origin != null) 'origin': origin,
      },
    );
    List rawList;
    if (response is List) {
      rawList = response;
    } else if (response is Map && response['items'] is List) {
      rawList = response['items'] as List;
    } else {
      return const [];
    }
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(LibraryItem.fromJson)
        .toList(growable: false);
  }

  // DELETE /media/:id → hapus media dari Pustaka.
  Future<void> deleteMedia(String mediaId) async {
    await _apiClient.delete('media/$mediaId');
  }

  // Download image bytes dari URL publik (COS). Dipakai saat user pilih dari
  // Koleksi (library picker) — perlu bytes mentah supaya preview image bisa
  // ditampilkan dan diattach ke post nanti.
  Future<Uint8List> fetchImageBytes(String url) async {
    final response = await _rawDio.get<List<int>>(
      url,
      options: Options(
        responseType: ResponseType.bytes,
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw ApiException(
        message: 'Gagal memuat gambar. Pastikan terhubung dengan internet.',
        statusCode: status,
      );
    }
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const ApiException(message: 'Gambar kosong.');
    }
    return Uint8List.fromList(bytes);
  }

  String _mimeToType(String mime) {
    if (mime.startsWith('image/')) return 'image';
    if (mime.startsWith('video/')) return 'video';
    return 'image';
  }

  void close() {
    _apiClient.close();
    _rawDio.close();
  }
}
