import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'api_config.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient({
    String baseUrl = ApiConfig.baseUrl,
    this.tokenProvider,
    HttpClient? httpClient,
    this.timeout = const Duration(seconds: 20),
  }) : _baseUri = _parseBaseUri(baseUrl),
       _httpClient = httpClient ?? HttpClient();

  final Uri _baseUri;
  final FutureOr<String?> Function()? tokenProvider;
  final HttpClient _httpClient;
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
      final response = await _send(
        method.toUpperCase(),
        uri,
        token: token,
        body: body,
      ).timeout(timeout);

      return _parseResponse(response.statusCode, response.body);
    } on TimeoutException {
      throw const ApiException(
        message: 'Permintaan ke server melewati batas waktu.',
      );
    } on SocketException catch (error) {
      throw ApiException(
        message: 'Tidak dapat terhubung ke server: ${error.message}',
      );
    } on HttpException catch (error) {
      throw ApiException(
        message: 'Komunikasi dengan server gagal: ${error.message}',
      );
    }
  }

  Future<_ApiResponse> _send(
    String method,
    Uri uri, {
    required String? token,
    required Object? body,
  }) async {
    final request = await _httpClient.openUrl(method, uri);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (token != null && token.isNotEmpty) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }

    final response = await request.close();
    final responseBody = await utf8.decoder.bind(response).join();
    return _ApiResponse(response.statusCode, responseBody);
  }

  Object? _parseResponse(int statusCode, String body) {
    if (body.isEmpty) {
      if (statusCode < 200 || statusCode >= 300) {
        throw ApiException(
          message: 'Permintaan gagal dengan status HTTP $statusCode.',
          statusCode: statusCode,
        );
      }
      return null;
    }

    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw ApiException(
        message: 'Server mengirim respons yang bukan JSON valid.',
        statusCode: statusCode,
      );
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
    _httpClient.close(force: force);
  }
}

class _ApiResponse {
  const _ApiResponse(this.statusCode, this.body);

  final int statusCode;
  final String body;
}
