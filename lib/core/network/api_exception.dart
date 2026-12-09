class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.errors = const [],
  });

  final String message;
  final int? statusCode;
  final List<String> errors;

  @override
  String toString() {
    final status = statusCode == null ? '' : ' (HTTP $statusCode)';
    final details = errors.isEmpty ? '' : ': ${errors.join(', ')}';
    return 'ApiException$status: $message$details';
  }
}
