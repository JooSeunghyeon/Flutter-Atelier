import 'calendar_errors.dart';
import 'civil_date.dart';
import 'weekly_formula_calendar.dart';

/// Maximum absolute business-day offset accepted by [IndexedCalendar.addBusinessDays].
const int kMaxBusinessDayOffset = 100000;

/// Design D: defensive holiday index with binary search and addBusinessDays.
///
/// Construction copies holidays, drops duplicates and weekend holidays, and
/// stores a sorted unique list. Counting uses the weekly weekday formula plus
/// binary search over the holiday index. [addBusinessDays] binary-searches the
/// calendar-day offset; [addHoliday] rebuilds the index atomically.
final class IndexedCalendar {
  IndexedCalendar({Iterable<CivilDate> holidays = const <CivilDate>[]})
      : _holidays = _normalizeHolidays(holidays);

  List<CivilDate> _holidays;

  static final int _minEpochDay = CivilDate(kMinSupportedYear, 1, 1).epochDay;
  static final int _maxEpochDay = CivilDate(kMaxSupportedYear, 12, 31).epochDay;

  /// Sorted unique weekday holidays currently indexed.
  List<CivilDate> get holidays => List<CivilDate>.unmodifiable(_holidays);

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
    final int weekdays = WeeklyFormulaCalendar.countWeekdays(start, end);
    final int holidayHits = _countHolidaysInHalfOpen(start, end);
    return weekdays - holidayHits;
  }

  /// True when [date] is Monday–Friday and not an indexed holiday.
  bool isBusinessDay(CivilDate date) {
    if (!date.isWeekday) {
      return false;
    }
    return !_containsHoliday(date);
  }

  /// Moves [start] by [n] business days.
  ///
  /// - `n == 0` returns [start] unchanged even if it is a weekend/holiday.
  /// - For `n != 0`, [start] itself is not counted; the search begins after/before it.
  /// - Forward when `n > 0`, backward when `n < 0`.
  CivilDate addBusinessDays(CivilDate start, int n) {
    if (n.abs() > kMaxBusinessDayOffset) {
      throw CalendarException(
        code: CalendarErrorCode.offsetOutOfRange,
        message: 'Offset $n exceeds ±$kMaxBusinessDayOffset business days.',
      );
    }
    if (n == 0) {
      return start;
    }
    if (n > 0) {
      return _addForward(start, n);
    }
    return _addBackward(start, -n);
  }

  /// Inserts a weekday holiday and rebuilds the index atomically.
  ///
  /// Weekend holidays are ignored (index unchanged). Duplicate weekday
  /// holidays leave the index unchanged (idempotent).
  void addHoliday(CivilDate holiday) {
    if (!holiday.isWeekday) {
      return;
    }
    if (_containsHoliday(holiday)) {
      return;
    }
    final List<CivilDate> next = List<CivilDate>.of(_holidays)
      ..add(holiday)
      ..sort();
    _holidays = next;
  }

  CivilDate _addForward(CivilDate start, int n) {
    final int maxOffset = _maxEpochDay - start.epochDay;
    if (maxOffset < 1) {
      throw CalendarException(
        code: CalendarErrorCode.resultOutOfSupportedRange,
        message: 'No calendar day after $start within supported range.',
      );
    }
    int low = 1;
    int high = _estimateUpperBound(n);
    if (high > maxOffset) {
      high = maxOffset;
    }
    if (high < 1) {
      throw CalendarException(
        code: CalendarErrorCode.resultOutOfSupportedRange,
        message: 'Cannot move $n business days after $start.',
      );
    }
    while (low < high) {
      final int mid = low + ((high - low) >> 1);
      final CivilDate candidate = CivilDate.fromEpochDay(start.epochDay + mid);
      final int reached = _businessDaysAfterThrough(start, candidate);
      if (reached >= n) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    final CivilDate result = CivilDate.fromEpochDay(start.epochDay + low);
    final int reached = _businessDaysAfterThrough(start, result);
    if (reached != n || !isBusinessDay(result)) {
      throw CalendarException(
        code: CalendarErrorCode.resultOutOfSupportedRange,
        message:
            'Could not place $n business days after $start within supported range.',
      );
    }
    return result;
  }

  CivilDate _addBackward(CivilDate start, int n) {
    final int maxOffset = start.epochDay - _minEpochDay;
    if (maxOffset < 1) {
      throw CalendarException(
        code: CalendarErrorCode.resultOutOfSupportedRange,
        message: 'No calendar day before $start within supported range.',
      );
    }
    int low = 1;
    int high = _estimateUpperBound(n);
    if (high > maxOffset) {
      high = maxOffset;
    }
    if (high < 1) {
      throw CalendarException(
        code: CalendarErrorCode.resultOutOfSupportedRange,
        message: 'Cannot move -$n business days before $start.',
      );
    }
    while (low < high) {
      final int mid = low + ((high - low) >> 1);
      final CivilDate candidate = CivilDate.fromEpochDay(start.epochDay - mid);
      final int reached = countBusinessDays(candidate, start);
      if (reached >= n) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    final CivilDate result = CivilDate.fromEpochDay(start.epochDay - low);
    final int reached = countBusinessDays(result, start);
    if (reached != n || !isBusinessDay(result)) {
      throw CalendarException(
        code: CalendarErrorCode.resultOutOfSupportedRange,
        message:
            'Could not place $n business days before $start within supported range.',
      );
    }
    return result;
  }

  /// Business days in `(start, end]` — start is excluded, end is included.
  int _businessDaysAfterThrough(CivilDate start, CivilDate end) {
    if (end <= start) {
      return 0;
    }
    int result = countBusinessDays(start, end);
    if (isBusinessDay(start)) {
      result -= 1;
    }
    if (isBusinessDay(end)) {
      result += 1;
    }
    return result;
  }

  int _estimateUpperBound(int businessDays) {
    final int holidayPad = _holidays.length + 8;
    return businessDays * 2 + holidayPad + 14;
  }

  int _countHolidaysInHalfOpen(CivilDate start, CivilDate end) {
    final int left = _lowerBound(start.epochDay);
    final int right = _lowerBound(end.epochDay);
    return right - left;
  }

  bool _containsHoliday(CivilDate date) {
    final int index = _lowerBound(date.epochDay);
    return index < _holidays.length &&
        _holidays[index].epochDay == date.epochDay;
  }

  int _lowerBound(int epochDay) {
    int low = 0;
    int high = _holidays.length;
    while (low < high) {
      final int mid = low + ((high - low) >> 1);
      if (_holidays[mid].epochDay < epochDay) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  static List<CivilDate> _normalizeHolidays(Iterable<CivilDate> holidays) {
    final Set<int> seen = <int>{};
    final List<CivilDate> unique = <CivilDate>[];
    for (final CivilDate holiday in holidays) {
      if (!holiday.isWeekday) {
        continue;
      }
      if (seen.add(holiday.epochDay)) {
        unique.add(holiday);
      }
    }
    unique.sort();
    return unique;
  }
}
