import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'api_config.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient({
    String baseUrl = ApiConfig.baseUrl,
    this.tokenProvider,
    Dio? dio,
    this.timeout = const Duration(seconds: 20),
  }) : _baseUri = _parseBaseUri(baseUrl),
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: timeout,
               sendTimeout: timeout,
               receiveTimeout: timeout,
               headers: const {'Accept': 'application/json'},
               validateStatus: (status) => status != null,
             ),
           );

  final Uri _baseUri;
  final FutureOr<String?> Function()? tokenProvider;
  final Dio _dio;
  final Duration timeout;

  Future<Object?> get(
    String path, {
    Map<String, Object?>? query,
    bool authenticated = true,
  }) {
    return request('GET', path, query: query, authenticated: authenticated);
  }

  Future<Object?> post(String path, {Object? body, bool authenticated = true}) {
    return request('POST', path, body: body, authenticated: authenticated);
  }

  Future<Object?> patch(
    String path, {
    Object? body,
    bool authenticated = true,
  }) {
    return request('PATCH', path, body: body, authenticated: authenticated);
  }

  Future<Object?> delete(String path, {bool authenticated = true}) {
    return request('DELETE', path, authenticated: authenticated);
  }

  Future<Object?> request(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    bool authenticated = true,
  }) async {
    final uri = _buildUri(path, query);
    final token = authenticated ? await tokenProvider?.call() : null;

    try {
      final response = await _dio.request<Object?>(
        uri.toString(),
        data: body,
        options: Options(
          method: method.toUpperCase(),
          headers: {
            'Accept': 'application/json',
            if (token != null && token.isNotEmpty)
              'Authorization': 'Bearer $token',
          },
          sendTimeout: timeout,
          receiveTimeout: timeout,
          validateStatus: (status) => status != null,
        ),
      );

      return _parseResponse(response.statusCode ?? 0, response.data);
    } on DioException catch (error) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw const ApiException(
          message: 'Permintaan ke server melewati batas waktu.',
        );
      }
      if (error.type == DioExceptionType.connectionError) {
        throw const ApiException(message: 'Tidak dapat terhubung ke server.');
      }
      throw const ApiException(message: 'Komunikasi dengan server gagal.');
    }
  }

  Object? _parseResponse(int statusCode, Object? responseData) {
    if (responseData == null) {
      if (statusCode < 200 || statusCode >= 300) {
        throw ApiException(
          message: 'Permintaan gagal dengan status HTTP $statusCode.',
          statusCode: statusCode,
        );
      }
      return null;
    }

    Object? decoded;
    if (responseData is String) {
      if (responseData.isEmpty) {
        if (statusCode < 200 || statusCode >= 300) {
          throw ApiException(
            message: 'Permintaan gagal dengan status HTTP $statusCode.',
            statusCode: statusCode,
          );
        }
        return null;
      }
      try {
        decoded = jsonDecode(responseData);
      } on FormatException {
        throw ApiException(
          message: 'Server mengirim respons yang bukan JSON valid.',
          statusCode: statusCode,
        );
      }
    } else {
      decoded = responseData;
    }

    if (decoded is Map<String, dynamic>) {
      final message = decoded['message']?.toString();
      final errors = _readErrors(decoded['errors']);
      if (statusCode < 200 ||
          statusCode >= 300 ||
          decoded['success'] == false) {
        throw ApiException(
          message:
              message ?? 'Permintaan gagal dengan status HTTP $statusCode.',
          statusCode: statusCode,
          errors: errors,
        );
      }
      if (decoded.containsKey('data')) return decoded['data'];
    } else if (statusCode < 200 || statusCode >= 300) {
      throw ApiException(
        message: 'Permintaan gagal dengan status HTTP $statusCode.',
        statusCode: statusCode,
      );
    }

    return decoded;
  }

  List<String> _readErrors(Object? value) {
    if (value is List) {
      return value.map((error) => error.toString()).toList(growable: false);
    }
    if (value is String && value.isNotEmpty) return [value];
    return const [];
  }

  Uri _buildUri(String path, Map<String, Object?>? query) {
    final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
    final uri = _baseUri.resolve(normalizedPath);
    if (query == null || query.isEmpty) return uri;

    return uri.replace(
      queryParameters: {
        ...uri.queryParameters,
        for (final entry in query.entries)
          if (entry.value != null) entry.key: entry.value.toString(),
      },
    );
  }

  static Uri _parseBaseUri(String value) {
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

    final path = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
    return uri.replace(path: path);
  }

  void close({bool force = false}) {
    _dio.close(force: force);
  }
}
