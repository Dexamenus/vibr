import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_repository.dart';
import 'design_job.dart';

class GeneratorRepository {
  GeneratorRepository({ApiClient? apiClient, Dio? exportDio})
      : _apiClient = apiClient ??
            ApiClient(tokenProvider: SecureAccessTokenStore().read),
        _tokenStore = SecureAccessTokenStore(),
        _exportDio = exportDio ?? Dio();

  final ApiClient _apiClient;
  final SecureAccessTokenStore _tokenStore;
  final Dio _exportDio;

  // POST /generator — kirim prompt + opsi, return job baru.
  Future<DesignJob> generate({
    required String prompt,
    String? preferredStyle,
    String? tone,
    String? orientation,
    String? aspectRatio,
    String? designType,
    String? targetAudience,
    String? brandKitId,
    List<String>? references,
  }) async {
    final response = await _apiClient.post(
      'generator',
      body: {
        'prompt': prompt,
        if (preferredStyle != null) 'preferredStyle': preferredStyle,
        if (tone != null) 'tone': tone,
        if (orientation != null) 'orientation': orientation,
        if (aspectRatio != null) 'aspectRatio': aspectRatio,
        if (designType != null) 'designType': designType,
        if (targetAudience != null) 'targetAudience': targetAudience,
        if (brandKitId != null) 'brandKitId': brandKitId,
        if (references != null && references.isNotEmpty) 'references': references,
      },
      // Gemini spec + Canva job creation bisa 30-60s; longer ceiling.
      timeout: const Duration(seconds: 90),
    );
    if (response is! Map<String, dynamic>) {
      throw const ApiException(message: 'Server mengirim data job yang tidak valid.');
    }
    return DesignJob.fromJson(response);
  }

  // GET /generator/:jobId — cek status job.
  Future<DesignJob> getStatus(String jobId) async {
    final response = await _apiClient.get('generator/$jobId');
    if (response is! Map<String, dynamic>) {
      throw const ApiException(message: 'Server mengirim data status yang tidak valid.');
    }
    return DesignJob.fromJson(response);
  }

  // Polling helper: loop sampai status terminal atau timeout.
  // retryAfterSeconds dari backend di-honor (Canva policy — jangan polling
  // lebih cepat atau kena 429).
  Future<DesignJob> pollUntilDone(
    String jobId, {
    Duration timeout = const Duration(minutes: 3),
    Duration minInterval = const Duration(seconds: 3),
    void Function(DesignJob job)? onTick,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      final job = await getStatus(jobId);
      onTick?.call(job);
      if (job.status.isTerminal) return job;
      final waitSec = job.retryAfterSeconds ?? 3;
      final wait = Duration(seconds: waitSec);
      await Future<void>.delayed(
        wait < minInterval ? minInterval : wait,
      );
    }
    throw const ApiException(
      message: 'Timeout menunggu desain selesai (3 menit).',
    );
  }

  Future<List<DesignJob>> history({int page = 1, int limit = 20}) async {
    final response = await _apiClient.get(
      'generator/history',
      query: {'page': page, 'limit': limit},
    );
    if (response is Map && response['items'] is List) {
      return (response['items'] as List)
          .whereType<Map<String, dynamic>>()
          .map(DesignJob.fromJson)
          .toList(growable: false);
    }
    if (response is List) {
      return response
          .whereType<Map<String, dynamic>>()
          .map(DesignJob.fromJson)
          .toList(growable: false);
    }
    return const [];
  }

  // GET /generator/:jobId/export/png — download PNG binary. Harus pake Dio
  // langsung karena endpoint return binary (ApiClient parse JSON).
  Future<Uint8List> exportPng(String jobId) async {
    final token = await _tokenStore.read();
    final base = ApiConfig.baseUrl.endsWith('/')
        ? ApiConfig.baseUrl
        : '${ApiConfig.baseUrl}/';
    final response = await _exportDio.get<List<int>>(
      '${base}generator/$jobId/export/png',
      options: Options(
        headers: {
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
        responseType: ResponseType.bytes,
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    if (response.statusCode != 200) {
      throw ApiException(
        message: 'Export PNG gagal (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const ApiException(message: 'Server mengirim file PNG kosong.');
    }
    return Uint8List.fromList(bytes);
  }

  // POST /canva/assets/upload — unggah gambar referensi ke Canva agar dapat
  // mediaId yang diteruskan sebagai `references` pada POST /generator.
  Future<String> uploadReferenceImage(Uint8List bytes) async {
    final detected = _detectImageFormat(bytes);
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: 'reference.${detected.extension}',
        contentType: DioMediaType.parse(detected.mimeType),
      ),
    });
    final response = await _apiClient.post(
      'canva/assets/upload',
      body: formData,
      timeout: const Duration(seconds: 60),
    );
    if (response is! Map || response['mediaId'] == null) {
      throw const ApiException(
        message: 'Server tidak mengembalikan mediaId untuk gambar referensi.',
      );
    }
    return response['mediaId'].toString();
  }

  ({String mimeType, String extension}) _detectImageFormat(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return (mimeType: 'image/png', extension: 'png');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return (mimeType: 'image/webp', extension: 'webp');
    }
    return (mimeType: 'image/jpeg', extension: 'jpg');
  }

  // POST /generator/:jobId/save-to-library { brandId } → MediaAsset JSON.
  // Backend export PNG dari Canva, upload ke COS, register ke media_assets
  // dengan origin=image_ai. Return mediaId yang bisa langsung di-attach ke
  // schedule atau diakses di tab Library.
  Future<String> saveToLibrary({
    required String jobId,
    required String brandId,
  }) async {
    final response = await _apiClient.post(
      'generator/$jobId/save-to-library',
      body: {'brandId': brandId},
      // Canva export PNG + download + upload ke COS; kasih 90s.
      timeout: const Duration(seconds: 90),
    );
    if (response is! Map || response['id'] == null) {
      throw const ApiException(message: 'Respons save-to-library tidak valid.');
    }
    return response['id'].toString();
  }

  void close() {
    _apiClient.close();
    _exportDio.close();
  }
}
