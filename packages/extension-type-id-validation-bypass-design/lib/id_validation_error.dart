/// Typed validation failure for domain ID / email construction.
enum IdValidationErrorCode {
  nonPositiveId,
  emptyEmail,
  invalidEmailFormat,
  wrongJsonType,
}

/// Thrown when a validating factory rejects input.
final class IdValidationException implements Exception {
  const IdValidationException({
    required this.code,
    required this.message,
  });

  final IdValidationErrorCode code;
  final String message;

  @override
  String toString() => 'IdValidationException(${code.name}): $message';
}
