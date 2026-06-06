/// Structured API error returned from the backend or thrown by the client.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
  });

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() {
    if (statusCode != null) {
      return 'ApiException($statusCode${code != null ? ' $code' : ''}): $message';
    }
    return 'ApiException: $message';
  }
}
