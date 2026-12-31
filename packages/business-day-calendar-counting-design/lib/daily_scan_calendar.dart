import 'calendar_errors.dart';
import 'civil_date.dart';

/// Design B: day-by-day scan over the half-open interval `[start, end)`.
///
/// Counts Monday–Friday dates that are not present in the holiday set.
/// Holidays are caller-supplied; this class does not ship a country database.
final class DailyScanCalendar {
  DailyScanCalendar({Iterable<CivilDate> holidays = const <CivilDate>[]})
      : _holidays = Set<CivilDate>.of(holidays);

  final Set<CivilDate> _holidays;

  /// Business days in `[start, end)`. Equal dates return 0; reversed throws.
  int countBusinessDays(CivilDate start, CivilDate end) {
    if (start == end) {
      return 0;
    }
    if (start > end) {
      throw const CalendarException(
        code: CalendarErrorCode.reversedInterval,
        message: 'start must be <= end for countBusinessDays.',
      );
    }
    int count = 0;
    CivilDate cursor = start;
    while (cursor < end) {
      if (cursor.isWeekday && !_holidays.contains(cursor)) {
        count += 1;
      }
      cursor = cursor.addDays(1);
    }
    return count;
  }

  /// True when [date] is Monday–Friday and not a holiday.
  bool isBusinessDay(CivilDate date) {
    return date.isWeekday && !_holidays.contains(date);
  }
}
