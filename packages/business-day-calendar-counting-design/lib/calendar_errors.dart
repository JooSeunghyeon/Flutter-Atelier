/// Documented failure modes for civil dates and business-day calendars.
enum CalendarErrorCode {
  malformedDateString,
  invalidCivilDate,
  dateOutOfSupportedRange,
  reversedInterval,
  offsetOutOfRange,
  resultOutOfSupportedRange,
}

/// Typed calendar error with a stable [code] for callers and tests.
final class CalendarException implements Exception {
  const CalendarException({
    required this.code,
    required this.message,
  });

  final CalendarErrorCode code;
  final String message;

  @override
  String toString() => 'CalendarException(${code.name}): $message';
}
