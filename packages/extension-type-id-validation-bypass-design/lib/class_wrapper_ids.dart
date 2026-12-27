import 'id_validation_error.dart';

/// Design C: real classes — runtime type identity survives, casts throw.
final class ClassUserId {
  const ClassUserId._(this.value);

  final int value;

  factory ClassUserId.parse(int value) {
    _requirePositiveId(value, 'ClassUserId');
    return ClassUserId._(value);
  }

  factory ClassUserId.fromJson(Object? json) {
    final int value = _requireJsonInt(json, 'ClassUserId');
    return ClassUserId.parse(value);
  }

  int toJson() => value;

  @override
  bool operator ==(Object other) =>
      other is ClassUserId && other.value == value;

  @override
  int get hashCode => Object.hash(runtimeType, value);

  @override
  String toString() => 'ClassUserId($value)';
}

final class ClassOrderId {
  const ClassOrderId._(this.value);

  final int value;

  factory ClassOrderId.parse(int value) {
    _requirePositiveId(value, 'ClassOrderId');
    return ClassOrderId._(value);
  }

  factory ClassOrderId.fromJson(Object? json) {
    final int value = _requireJsonInt(json, 'ClassOrderId');
    return ClassOrderId.parse(value);
  }

  int toJson() => value;

  @override
  bool operator ==(Object other) =>
      other is ClassOrderId && other.value == value;

  @override
  int get hashCode => Object.hash(runtimeType, value);

  @override
  String toString() => 'ClassOrderId($value)';
}

/// Same email rules as the validated extension-type design.
final class ClassEmail {
  const ClassEmail._(this.value);

  final String value;

  factory ClassEmail.parse(String value) {
    _requireEmail(value);
    return ClassEmail._(value.trim());
  }

  factory ClassEmail.fromJson(Object? json) {
    if (json is! String) {
      throw const IdValidationException(
        code: IdValidationErrorCode.wrongJsonType,
        message: 'ClassEmail.fromJson expects a String',
      );
    }
    return ClassEmail.parse(json);
  }

  String toJson() => value;

  @override
  bool operator ==(Object other) =>
      other is ClassEmail && other.value == value;

  @override
  int get hashCode => Object.hash(runtimeType, value);

  @override
  String toString() => 'ClassEmail($value)';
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
