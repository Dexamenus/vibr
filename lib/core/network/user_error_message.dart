import 'dart:async';

import 'package:dio/dio.dart';

import 'api_exception.dart';

const String kInternetErrorMessage = 'Pastikan terhubung dengan internet.';
const String kServerErrorMessage =
    'Server sedang mengalami gangguan. Coba lagi beberapa saat.';
const String kDefaultErrorMessage = 'Terjadi kesalahan. Silakan coba lagi.';

final _urlPattern = RegExp(r'https?:\/\/\S+', caseSensitive: false);
final _ipPattern = RegExp(
  r'\b(?:\d{1,3}\.){3}\d{1,3}(?::\d+)?\b',
  caseSensitive: false,
);
final _localhostPattern = RegExp(
  r'\blocalhost(?::\d+)?(?:\/\S*)?\b',
  caseSensitive: false,
);
final _prefixPattern = RegExp(
  r'^(?:ApiException(?:\s*\(HTTP\s*\d+\))?|DioException(?:\s*\[[^\]]*\])?|SocketException|ClientException|HttpException|FormatException|PlatformException(?:\([^)]*\))?|StateError|Bad state|Exception)\s*:\s*',
  caseSensitive: false,
);
final _httpStatusSuffixPattern = RegExp(
  r'\s*\(HTTP\s*\d{3}\)\.?$',
  caseSensitive: false,
);

const _networkIndicators = [
  'socketexception',
  'failed host lookup',
  'connection errored',
  'connection error',
  'connection refused',
  'connection reset',
  'connection closed',
  'connection timed out',
  'network is unreachable',
  'no address associated',
  'software caused connection abort',
  'broken pipe',
  'xmlhttprequest',
  'clientexception',
  'timed out',
  'timeout',
  'batas waktu',
  'tidak dapat terhubung ke server',
  'err_internet_disconnected',
  'err_connection',
  'err_name_not_resolved',
  'handshakeexception',
];

const _rawTechnicalIndicators = [
  'os error',
  'errno =',
  'address =',
  'port =',
  'requestoptions',
  'response<',
  '<!doctype',
  '<html',
  '"statuscode"',
  '"success":false',
  'stacktrace',
  'instance of ',
];

/// Mengubah error dari server, jaringan, maupun klien menjadi pesan ramah
/// pengguna tanpa membocorkan respons mentah, alamat IP, atau URL/web address.
String formatUserError(
  Object? error, {
  String fallback = kDefaultErrorMessage,
}) {
  if (error == null) return fallback;

  if (error is DioException) {
    return _formatDioException(error, fallback: fallback);
  }

  if (error is TimeoutException) {
    return kInternetErrorMessage;
  }

  if (error is ApiException) {
    return _formatApiException(error, fallback: fallback);
  }

  if (error is FormatException) {
    return 'Data dari server tidak dapat diproses.';
  }

  if (error is StateError) {
    return sanitizeErrorMessage(error.message, fallback: fallback);
  }

  return sanitizeErrorMessage(error.toString(), fallback: fallback);
}

String _formatDioException(
  DioException error, {
  required String fallback,
}) {
  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.connectionError:
      return kInternetErrorMessage;
    case DioExceptionType.badCertificate:
      return 'Koneksi aman ke server tidak dapat diverifikasi.';
    case DioExceptionType.cancel:
      return 'Permintaan dibatalkan.';
    case DioExceptionType.badResponse:
      final status = error.response?.statusCode;
      final data = error.response?.data;
      if (data is Map && data['message'] != null) {
        return sanitizeErrorMessage(
          data['message'].toString(),
          statusCode: status,
          fallback: _fallbackForStatus(status, fallback),
        );
      }
      return _fallbackForStatus(status, fallback);
    case DioExceptionType.unknown:
    default:
      final raw = '${error.error ?? ''} ${error.message ?? ''}';
      return sanitizeErrorMessage(raw, fallback: kInternetErrorMessage);
  }
}

String _formatApiException(
  ApiException error, {
  required String fallback,
}) {
  return sanitizeErrorMessage(
    error.message,
    statusCode: error.statusCode,
    fallback: _fallbackForStatus(error.statusCode, fallback),
  );
}

String _fallbackForStatus(int? statusCode, String fallback) {
  if (statusCode == null) return fallback;
  if (statusCode == 401) return 'Sesi masuk berakhir. Silakan masuk kembali.';
  if (statusCode == 403) return 'Anda tidak memiliki izin untuk tindakan ini.';
  if (statusCode == 404) return 'Data tidak ditemukan.';
  if (statusCode == 408) return kInternetErrorMessage;
  if (statusCode == 429) {
    return 'Terlalu banyak permintaan. Coba lagi beberapa saat.';
  }
  if (statusCode >= 500) return kServerErrorMessage;
  return fallback;
}

/// Membersihkan string pesan error dari respons mentah, kode teknis, IP, atau URL.
String sanitizeErrorMessage(
  String raw, {
  int? statusCode,
  String fallback = kDefaultErrorMessage,
}) {
  var cleaned = raw.trim();
  if (cleaned.isEmpty) return _fallbackForStatus(statusCode, fallback);

  final lower = cleaned.toLowerCase();
  for (final indicator in _networkIndicators) {
    if (lower.contains(indicator)) {
      return kInternetErrorMessage;
    }
  }

  // Buang prefix kelas exception berulang (mis. "Exception: ApiException: ...").
  for (var i = 0; i < 3; i++) {
    final next = cleaned.replaceFirst(_prefixPattern, '').trim();
    if (next == cleaned) break;
    cleaned = next;
  }

  final cleanedLower = cleaned.toLowerCase();
  // Jika masih berupa respons mentah (JSON / HTML / OS Error / stack trace),
  // jangan tampilkan isinya ke pengguna.
  if (cleaned.startsWith('{') ||
      cleaned.startsWith('[') ||
      cleaned.contains('\n#0') ||
      _rawTechnicalIndicators.any(cleanedLower.contains)) {
    return _fallbackForStatus(statusCode, fallback);
  }

  // Jika mengandung URL, alamat IP, atau localhost, bersihkan atau fallback.
  if (_urlPattern.hasMatch(cleaned) ||
      _ipPattern.hasMatch(cleaned) ||
      _localhostPattern.hasMatch(cleaned)) {
    final stripped = cleaned
        .replaceAll(_urlPattern, '')
        .replaceAll(_ipPattern, '')
        .replaceAll(_localhostPattern, '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .replaceAll(RegExp(r'[:\-\(\s]+$'), '')
        .trim();
    if (stripped.length < 8) {
      return _fallbackForStatus(statusCode, fallback);
    }
    cleaned = stripped;
  }

  cleaned = cleaned.replaceFirst(_httpStatusSuffixPattern, '').trim();

  if (cleaned.isEmpty ||
      cleaned.toLowerCase().startsWith('permintaan gagal dengan status http')) {
    return _fallbackForStatus(statusCode, fallback);
  }

  if (statusCode != null && statusCode >= 500 && cleaned.length > 160) {
    return kServerErrorMessage;
  }

  return cleaned;
}
