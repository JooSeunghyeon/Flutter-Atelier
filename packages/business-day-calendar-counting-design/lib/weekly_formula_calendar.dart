import 'calendar_errors.dart';
import 'civil_date.dart';

/// Design C: O(1) weekday formula plus a scan of the holiday list.
///
/// Counts weekdays in `[start, end)` as `5 * fullWeeks + remainderWeekdays`,
/// then subtracts unique weekday holidays that fall inside the interval.
final class WeeklyFormulaCalendar {
  WeeklyFormulaCalendar({Iterable<CivilDate> holidays = const <CivilDate>[]})
      : _holidays = List<CivilDate>.of(holidays);

  final List<CivilDate> _holidays;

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
    final int weekdays = countWeekdays(start, end);
    final int holidayHits = _countUniqueWeekdayHolidays(start, end);
    return weekdays - holidayHits;
  }

  /// Weekdays (Mon–Fri) in `[start, end)` without holiday adjustment.
  static int countWeekdays(CivilDate start, CivilDate end) {
    if (start >= end) {
      return 0;
    }
    final int span = end.epochDay - start.epochDay;
    final int fullWeeks = span ~/ 7;
    final int remainder = span % 7;
    int count = fullWeeks * 5;
    final int startWeekday = start.weekday;
    for (int i = 0; i < remainder; i++) {
      final int weekday = ((startWeekday - 1 + i) % 7) + 1;
      if (weekday <= 5) {
        count += 1;
      }
    }
    return count;
  }

  int _countUniqueWeekdayHolidays(CivilDate start, CivilDate end) {
    final Set<int> seen = <int>{};
    int hits = 0;
    for (final CivilDate holiday in _holidays) {
      if (holiday.epochDay < start.epochDay ||
          holiday.epochDay >= end.epochDay) {
        continue;
      }
      if (!holiday.isWeekday) {
        continue;
      }
      if (seen.add(holiday.epochDay)) {
        hits += 1;
      }
    }
    return hits;
  }
}
