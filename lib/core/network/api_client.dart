import 'dart:async';

import 'package:dio/dio.dart';

import 'api_config.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient({
    String baseUrl = ApiConfig.baseUrl,
    this.tokenProvider,
    Dio? dio,
    Duration timeout = const Duration(seconds: 20),
  }) : _dio = dio ?? _buildDio(baseUrl, timeout) {
    if (dio == null) {
      _dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            if (options.extra['authenticated'] != false) {
              final token = await tokenProvider?.call();
              if (token != null && token.isNotEmpty) {
                options.headers['Authorization'] = 'Bearer $token';
              }
            }
            handler.next(options);
          },
        ),
      );
    }
  }

  final Dio _dio;
  final FutureOr<String?> Function()? tokenProvider;

  static Dio _buildDio(String baseUrl, Duration timeout) {
    _validateBaseUrl(baseUrl);
    final normalized = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    return Dio(
      BaseOptions(
        baseUrl: normalized,
        connectTimeout: timeout,
        receiveTimeout: timeout,
        sendTimeout: timeout,
        headers: {'Accept': 'application/json'},
        responseType: ResponseType.json,
        // Jangan auto-throw: kita handle sendiri via _parseResponse biar
        // bisa baca body error dari NestJS envelope ({success:false, message, errors}).
        validateStatus: (_) => true,
      ),
    );
  }

  Future<Object?> get(
    String path, {
    Map<String, Object?>? query,
    bool authenticated = true,
    Duration? timeout,
  }) {
    return request(
      'GET',
      path,
      query: query,
      authenticated: authenticated,
      timeout: timeout,
    );
  }

  Future<Object?> post(
    String path, {
    Object? body,
    bool authenticated = true,
    Duration? timeout,
  }) {
    return request(
      'POST',
      path,
      body: body,
      authenticated: authenticated,
      timeout: timeout,
    );
  }

  Future<Object?> patch(
    String path, {
    Object? body,
    bool authenticated = true,
    Duration? timeout,
  }) {
    return request(
      'PATCH',
      path,
      body: body,
      authenticated: authenticated,
      timeout: timeout,
    );
  }

  Future<Object?> delete(
    String path, {
    bool authenticated = true,
    Duration? timeout,
  }) {
    return request(
      'DELETE',
      path,
      authenticated: authenticated,
      timeout: timeout,
    );
  }

  Future<Object?> request(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
    Duration? timeout,
  }) async {
    final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
    final queryParameters = query == null
        ? null
        : <String, dynamic>{
            for (final entry in query.entries)
              if (entry.value != null) entry.key: entry.value,
          };

    try {
      final response = await _dio.request<dynamic>(
        normalizedPath,
        data: body,
        queryParameters: queryParameters,
        options: Options(
          method: method.toUpperCase(),
          // Untuk FormData, Dio sendiri yang mengisi multipart + boundary.
          contentType: body == null || body is FormData
              ? null
              : Headers.jsonContentType,
          extra: {'authenticated': authenticated},
          sendTimeout: timeout,
          receiveTimeout: timeout,
        ),
      );
      return _parseResponse(response.statusCode ?? 0, response.data);
    } on DioException catch (error) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        throw const ApiException(
          message: 'Permintaan ke server melewati batas waktu.',
        );
      }
      throw ApiException(
        message: 'Tidak dapat terhubung ke server: ${error.message ?? error.type.name}',
      );
    }
  }

  Object? _parseResponse(int statusCode, Object? data) {
    if (data == null || (data is String && data.isEmpty)) {
      if (statusCode < 200 || statusCode >= 300) {
        throw ApiException(
          message: 'Permintaan gagal dengan status HTTP $statusCode.',
          statusCode: statusCode,
        );
      }
      return null;
    }

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final message = map['message']?.toString();
      final errors = _readErrors(map['errors']);
      if (statusCode < 200 ||
          statusCode >= 300 ||
          map['success'] == false) {
        throw ApiException(
          message:
              message ?? 'Permintaan gagal dengan status HTTP $statusCode.',
          statusCode: statusCode,
          errors: errors,
        );
      }
      if (map.containsKey('data')) return map['data'];
      return map;
    }

    if (statusCode < 200 || statusCode >= 300) {
      throw ApiException(
        message: 'Permintaan gagal dengan status HTTP $statusCode.',
        statusCode: statusCode,
      );
    }
    return data;
  }

  List<String> _readErrors(Object? value) {
    if (value is List) {
      return value.map((error) => error.toString()).toList(growable: false);
    }
    if (value is String && value.isNotEmpty) return [value];
    return const [];
  }

  static void _validateBaseUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw ArgumentError.value(
        value,
        'baseUrl',
        'Must be an absolute HTTP(S) URL.',
      );
    }
  }

  void close({bool force = false}) {
    _dio.close(force: force);
  }
}
