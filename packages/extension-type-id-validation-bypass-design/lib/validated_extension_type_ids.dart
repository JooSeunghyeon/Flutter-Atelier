import 'id_validation_error.dart';

/// Design B: validating factories on extension types with private reps.
///
/// Construction paths validate, but `as` / `is` / collection casts still erase
/// to the representation type and bypass factories.
extension type ValidatedUserId._(int value) {
  factory ValidatedUserId.parse(int value) {
    _requirePositiveId(value, 'ValidatedUserId');
    return ValidatedUserId._(value);
  }

  factory ValidatedUserId.fromJson(Object? json) {
    final int value = _requireJsonInt(json, 'ValidatedUserId');
    return ValidatedUserId.parse(value);
  }

  int toJson() => value;
}

extension type ValidatedOrderId._(int value) {
  factory ValidatedOrderId.parse(int value) {
    _requirePositiveId(value, 'ValidatedOrderId');
    return ValidatedOrderId._(value);
  }

  factory ValidatedOrderId.fromJson(Object? json) {
    final int value = _requireJsonInt(json, 'ValidatedOrderId');
    return ValidatedOrderId.parse(value);
  }

  int toJson() => value;
}

/// Simple documented check: non-empty, trimmed, contains exactly one `@`,
/// with non-empty local and domain parts and a `.` in the domain.
extension type ValidatedEmail._(String value) {
  factory ValidatedEmail.parse(String value) {
    _requireEmail(value);
    return ValidatedEmail._(value.trim());
  }

  factory ValidatedEmail.fromJson(Object? json) {
    if (json is! String) {
      throw const IdValidationException(
        code: IdValidationErrorCode.wrongJsonType,
        message: 'ValidatedEmail.fromJson expects a String',
      );
    }
    return ValidatedEmail.parse(json);
  }

  String toJson() => value;
}

void _requirePositiveId(int value, String typeName) {
  if (value <= 0) {
    throw IdValidationException(
      code: IdValidationErrorCode.nonPositiveId,
      message: '$typeName requires a positive int, got $value',
    );
  }
}

int _requireJsonInt(Object? json, String typeName) {
  if (json is int) {
    return json;
  }
  throw IdValidationException(
    code: IdValidationErrorCode.wrongJsonType,
    message: '$typeName.fromJson expects an int, got ${json.runtimeType}',
  );
}

void _requireEmail(String value) {
  final String trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw const IdValidationException(
      code: IdValidationErrorCode.emptyEmail,
      message: 'email must not be empty or whitespace-only',
    );
  }
  final List<String> parts = trimmed.split('@');
  if (parts.length != 2) {
    throw IdValidationException(
      code: IdValidationErrorCode.invalidEmailFormat,
      message: 'email must contain exactly one @, got "$value"',
    );
  }
  final String local = parts[0];
  final String domain = parts[1];
  if (local.isEmpty || domain.isEmpty || !domain.contains('.')) {
    throw IdValidationException(
      code: IdValidationErrorCode.invalidEmailFormat,
      message: 'email local/domain shape invalid: "$value"',
    );
  }
}
