import 'calendar_errors.dart';

/// Inclusive supported year range for [CivilDate].
const int kMinSupportedYear = 1900;

/// Inclusive supported year range for [CivilDate].
const int kMaxSupportedYear = 2100;

/// Validated civil calendar date `YYYY-MM-DD` in years [kMinSupportedYear]..[kMaxSupportedYear].
///
/// Unlike [DateTime.utc], this type rejects impossible dates such as
/// `2026-02-29`, `2026-13-01`, and `2026-04-31` instead of normalizing them.
final class CivilDate implements Comparable<CivilDate> {
  CivilDate._(this.year, this.month, this.day, this.epochDay);

  /// Creates a date after validating range and calendar correctness.
  factory CivilDate(int year, int month, int day) {
    _validateComponents(year, month, day);
    return CivilDate._(year, month, day, _computeEpochDay(year, month, day));
  }

  /// Parses `YYYY-MM-DD` strictly (zero-padded month/day required).
  factory CivilDate.parse(String text) {
    if (!_isoDatePattern.hasMatch(text)) {
      throw CalendarException(
        code: CalendarErrorCode.malformedDateString,
        message: 'Expected YYYY-MM-DD, got "$text".',
      );
    }
    final int year = int.parse(text.substring(0, 4));
    final int month = int.parse(text.substring(5, 7));
    final int day = int.parse(text.substring(8, 10));
    return CivilDate(year, month, day);
  }

  static final RegExp _isoDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final int year;
  final int month;
  final int day;

  /// Days since 1970-01-01 (proleptic Gregorian), for arithmetic and ordering.
  final int epochDay;

  /// ISO weekday: Monday = 1 … Sunday = 7.
  ///
  /// Unix epoch day 0 (1970-01-01) is Thursday (= 4).
  int get weekday {
    int mod = (epochDay + 3) % 7;
    if (mod < 0) {
      mod += 7;
    }
    return mod + 1;
  }

  /// Monday–Friday.
  bool get isWeekday => weekday <= 5;

  /// Saturday or Sunday.
  bool get isWeekend => weekday >= 6;

  CivilDate addDays(int days) {
    final CivilDate result = CivilDate.fromEpochDay(epochDay + days);
    return result;
  }

  /// Reconstructs a date from [epochDay], enforcing the supported year range.
  factory CivilDate.fromEpochDay(int epochDay) {
    final _Ymd ymd = _civilFromEpochDay(epochDay);
    if (ymd.year < kMinSupportedYear || ymd.year > kMaxSupportedYear) {
      throw CalendarException(
        code: CalendarErrorCode.dateOutOfSupportedRange,
        message:
            'Epoch day $epochDay maps to year ${ymd.year}, outside $kMinSupportedYear..$kMaxSupportedYear.',
      );
    }
    return CivilDate._(ymd.year, ymd.month, ymd.day, epochDay);
  }

  static void _validateComponents(int year, int month, int day) {
    if (year < kMinSupportedYear || year > kMaxSupportedYear) {
      throw CalendarException(
        code: CalendarErrorCode.dateOutOfSupportedRange,
        message: 'Year $year outside $kMinSupportedYear..$kMaxSupportedYear.',
      );
    }
    if (month < 1 || month > 12) {
      throw CalendarException(
        code: CalendarErrorCode.invalidCivilDate,
        message: 'Month $month is not in 1..12.',
      );
    }
    final int maxDay = daysInMonth(year, month);
    if (day < 1 || day > maxDay) {
      throw CalendarException(
        code: CalendarErrorCode.invalidCivilDate,
        message: 'Day $day is invalid for $year-${_pad2(month)} (max $maxDay).',
      );
    }
  }

  static int daysInMonth(int year, int month) {
    const List<int> lengths = <int>[
      31,
      28,
      31,
      30,
      31,
      30,
      31,
      31,
      30,
      31,
      30,
      31,
    ];
    if (month == 2 && isLeapYear(year)) {
      return 29;
    }
    return lengths[month - 1];
  }

  static bool isLeapYear(int year) {
    if (year % 400 == 0) {
      return true;
    }
    if (year % 100 == 0) {
      return false;
    }
    return year % 4 == 0;
  }

  static int _computeEpochDay(int year, int month, int day) {
    final int y = month <= 2 ? year - 1 : year;
    final int era = (y >= 0 ? y : y - 399) ~/ 400;
    final int yoe = y - era * 400;
    final int mAdj = month + (month > 2 ? -3 : 9);
    final int doy = (153 * mAdj + 2) ~/ 5 + day - 1;
    final int doe = yoe * 365 + yoe ~/ 4 - yoe ~/ 100 + doy;
    return era * 146097 + doe - 719468;
  }

  static _Ymd _civilFromEpochDay(int epochDay) {
    final int z = epochDay + 719468;
    final int era = (z >= 0 ? z : z - 146096) ~/ 146097;
    final int doe = z - era * 146097;
    final int yoe = (doe - doe ~/ 1460 + doe ~/ 36524 - doe ~/ 146096) ~/ 365;
    final int y = yoe + era * 400;
    final int doy = doe - (365 * yoe + yoe ~/ 4 - yoe ~/ 100);
    final int mp = (5 * doy + 2) ~/ 153;
    final int d = doy - (153 * mp + 2) ~/ 5 + 1;
    final int m = mp < 10 ? mp + 3 : mp - 9;
    final int year = m <= 2 ? y + 1 : y;
    return _Ymd(year, m, d);
  }

  static String _pad2(int value) => value.toString().padLeft(2, '0');

  @override
  int compareTo(CivilDate other) => epochDay.compareTo(other.epochDay);

  bool operator <(CivilDate other) => epochDay < other.epochDay;
  bool operator <=(CivilDate other) => epochDay <= other.epochDay;
  bool operator >(CivilDate other) => epochDay > other.epochDay;
  bool operator >=(CivilDate other) => epochDay >= other.epochDay;

  @override
  bool operator ==(Object other) =>
      other is CivilDate && epochDay == other.epochDay;

  @override
  int get hashCode => epochDay.hashCode;

  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-${_pad2(month)}-${_pad2(day)}';
}

final class _Ymd {
  const _Ymd(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;
}
