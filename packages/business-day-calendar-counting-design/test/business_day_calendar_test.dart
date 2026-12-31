import 'package:business_day_calendar_counting_design/calendar_errors.dart';
import 'package:business_day_calendar_counting_design/civil_date.dart';
import 'package:business_day_calendar_counting_design/daily_scan_calendar.dart';
import 'package:business_day_calendar_counting_design/indexed_calendar.dart';
import 'package:business_day_calendar_counting_design/naive_count.dart';
import 'package:business_day_calendar_counting_design/weekly_formula_calendar.dart';
import 'package:test/test.dart';

void main() {
  group('CivilDate parsing and validation', () {
    test('parses leap day 2024-02-29', () {
      final CivilDate actual = CivilDate.parse('2024-02-29');
      expect(actual.toString(), '2024-02-29');
      expect(actual.weekday, 4); // Thursday
    });

    test('rejects non-leap 2026-02-29', () {
      expect(
        () => CivilDate.parse('2026-02-29'),
        throwsA(
          isA<CalendarException>().having(
            (CalendarException e) => e.code,
            'code',
            CalendarErrorCode.invalidCivilDate,
          ),
        ),
      );
    });

    test('rejects month 13', () {
      expect(
        () => CivilDate.parse('2026-13-01'),
        throwsA(
          isA<CalendarException>().having(
            (CalendarException e) => e.code,
            'code',
            CalendarErrorCode.invalidCivilDate,
          ),
        ),
      );
    });

    test('rejects April 31', () {
      expect(
        () => CivilDate.parse('2026-04-31'),
        throwsA(
          isA<CalendarException>().having(
            (CalendarException e) => e.code,
            'code',
            CalendarErrorCode.invalidCivilDate,
          ),
        ),
      );
    });

    test('rejects malformed strings', () {
      expect(
        () => CivilDate.parse('2026/01/01'),
        throwsA(
          isA<CalendarException>().having(
            (CalendarException e) => e.code,
            'code',
            CalendarErrorCode.malformedDateString,
          ),
        ),
      );
      expect(
        () => CivilDate.parse('26-01-01'),
        throwsA(isA<CalendarException>()),
      );
      expect(
        () => CivilDate.parse('2026-1-01'),
        throwsA(isA<CalendarException>()),
      );
    });

    test('rejects years outside 1900..2100', () {
      expect(
        () => CivilDate.parse('1899-12-31'),
        throwsA(
          isA<CalendarException>().having(
            (CalendarException e) => e.code,
            'code',
            CalendarErrorCode.dateOutOfSupportedRange,
          ),
        ),
      );
      expect(
        () => CivilDate.parse('2101-01-01'),
        throwsA(
          isA<CalendarException>().having(
            (CalendarException e) => e.code,
            'code',
            CalendarErrorCode.dateOutOfSupportedRange,
          ),
        ),
      );
    });

    test('accepts range endpoints 1900-01-01 and 2100-12-31', () {
      expect(CivilDate.parse('1900-01-01').toString(), '1900-01-01');
      expect(CivilDate.parse('2100-12-31').toString(), '2100-12-31');
    });
  });

  group('NaiveCount wrong results', () {
    const NaiveCount naive = NaiveCount();
    final CivilDate start = CivilDate.parse('2026-01-01');
    final CivilDate end = CivilDate.parse('2026-01-08');
    final DailyScanCalendar truth = DailyScanCalendar();

    test('inclusive endpoints overcount versus half-open truth', () {
      final int actualNaive =
          naive.countInclusive(start, end, const <CivilDate>[]);
      final int actualTruth = truth.countBusinessDays(start, end);
      expect(actualTruth, 5);
      expect(actualNaive, isNot(actualTruth));
      expect(actualNaive, greaterThan(actualTruth));
    });

    test('holiday on weekend is subtracted even though it is not a weekday',
        () {
      final CivilDate saturday = CivilDate.parse('2026-01-03');
      final int without = naive.countInclusive(start, end, const <CivilDate>[]);
      final int withWeekendHoliday =
          naive.countInclusive(start, end, <CivilDate>[saturday]);
      expect(saturday.isWeekend, isTrue);
      expect(withWeekendHoliday, without - 1);
    });

    test('duplicate holidays are subtracted repeatedly', () {
      final CivilDate monday = CivilDate.parse('2026-01-05');
      final int once = naive.countInclusive(start, end, <CivilDate>[monday]);
      final int twice = naive.countInclusive(
        start,
        end,
        <CivilDate>[monday, monday],
      );
      expect(twice, once - 1);
    });
  });

  group('Interval and agreement', () {
    final List<CivilDate> holidays = <CivilDate>[
      CivilDate.parse('2026-01-01'),
      CivilDate.parse('2026-01-03'),
      CivilDate.parse('2026-01-01'),
      CivilDate.parse('2025-12-25'),
    ];

    test('equal start/end returns 0 for B/C/D', () {
      final CivilDate day = CivilDate.parse('2026-03-15');
      expect(
          DailyScanCalendar(holidays: holidays).countBusinessDays(day, day), 0);
      expect(
        WeeklyFormulaCalendar(holidays: holidays).countBusinessDays(day, day),
        0,
      );
      expect(
          IndexedCalendar(holidays: holidays).countBusinessDays(day, day), 0);
    });

    test('reversed interval throws typed error', () {
      final CivilDate a = CivilDate.parse('2026-01-10');
      final CivilDate b = CivilDate.parse('2026-01-01');
      expect(
        () => DailyScanCalendar().countBusinessDays(a, b),
        throwsA(
          isA<CalendarException>().having(
            (CalendarException e) => e.code,
            'code',
            CalendarErrorCode.reversedInterval,
          ),
        ),
      );
      expect(
        () => WeeklyFormulaCalendar().countBusinessDays(a, b),
        throwsA(isA<CalendarException>()),
      );
      expect(
        () => IndexedCalendar().countBusinessDays(a, b),
        throwsA(isA<CalendarException>()),
      );
    });

    test('B C D agree on sample interval with weekend and duplicate holidays',
        () {
      final CivilDate start = CivilDate.parse('2025-12-29');
      final CivilDate end = CivilDate.parse('2026-01-10');
      final int b =
          DailyScanCalendar(holidays: holidays).countBusinessDays(start, end);
      final int c = WeeklyFormulaCalendar(holidays: holidays)
          .countBusinessDays(start, end);
      final int d =
          IndexedCalendar(holidays: holidays).countBusinessDays(start, end);
      expect(b, c);
      expect(c, d);
      // Mon 29, Tue 30, Wed 31, Thu 1 holiday, Fri 2, Mon 5..Fri 9 => 9
      expect(b, 9);
    });

    test('B C D agree across small cross-product of dates', () {
      final List<CivilDate> dates = <CivilDate>[
        for (int i = 0; i < 14; i++) CivilDate.parse('2026-02-01').addDays(i),
      ];
      final List<CivilDate> localHolidays = <CivilDate>[
        CivilDate.parse('2026-02-05'),
        CivilDate.parse('2026-02-07'), // Saturday
        CivilDate.parse('2026-02-05'),
      ];
      final DailyScanCalendar daily =
          DailyScanCalendar(holidays: localHolidays);
      final WeeklyFormulaCalendar weekly =
          WeeklyFormulaCalendar(holidays: localHolidays);
      final IndexedCalendar indexed = IndexedCalendar(holidays: localHolidays);
      for (int i = 0; i < dates.length; i++) {
        for (int j = i; j < dates.length; j++) {
          final CivilDate start = dates[i];
          final CivilDate end = dates[j];
          final int b = daily.countBusinessDays(start, end);
          final int c = weekly.countBusinessDays(start, end);
          final int d = indexed.countBusinessDays(start, end);
          expect(b, c, reason: 'B!=C for [$start,$end)');
          expect(c, d, reason: 'C!=D for [$start,$end)');
        }
      }
    });

    test('B C D agree on seeded random-like offsets', () {
      final CivilDate origin = CivilDate.parse('2024-03-01');
      final List<CivilDate> localHolidays = <CivilDate>[
        CivilDate.parse('2024-03-08'),
        CivilDate.parse('2024-03-29'),
        CivilDate.parse('2024-02-29'),
      ];
      final DailyScanCalendar daily =
          DailyScanCalendar(holidays: localHolidays);
      final WeeklyFormulaCalendar weekly =
          WeeklyFormulaCalendar(holidays: localHolidays);
      final IndexedCalendar indexed = IndexedCalendar(holidays: localHolidays);
      int seed = 42;
      for (int i = 0; i < 40; i++) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        final int startOffset = seed % 60;
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        final int span = 1 + seed % 45;
        final CivilDate start = origin.addDays(startOffset);
        final CivilDate end = start.addDays(span);
        final int b = daily.countBusinessDays(start, end);
        final int c = weekly.countBusinessDays(start, end);
        final int d = indexed.countBusinessDays(start, end);
        expect(b, c);
        expect(c, d);
      }
    });
  });

  group('Boundaries: year, leap, weekend start, consecutive holidays', () {
    test('year boundary around New Year', () {
      final List<CivilDate> holidays = <CivilDate>[
        CivilDate.parse('2026-01-01'),
      ];
      final CivilDate start = CivilDate.parse('2025-12-31'); // Wednesday
      final CivilDate end = CivilDate.parse('2026-01-03'); // Saturday
      final int actual =
          IndexedCalendar(holidays: holidays).countBusinessDays(start, end);
      // Wed Dec 31, Thu Jan 1 holiday, Fri Jan 2 => 2
      expect(actual, 2);
    });

    test('leap day weekday counts when it is Friday', () {
      final CivilDate leap = CivilDate.parse('2024-02-29');
      expect(leap.weekday, 4);
      final int actual = DailyScanCalendar().countBusinessDays(
        CivilDate.parse('2024-02-29'),
        CivilDate.parse('2024-03-01'),
      );
      expect(actual, 1);
    });

    test('start on weekend is not counted in half-open interval', () {
      final CivilDate saturday = CivilDate.parse('2026-01-03');
      final CivilDate monday = CivilDate.parse('2026-01-05');
      final CivilDate tuesday = CivilDate.parse('2026-01-06');
      // [Sat, Mon) = weekend only => 0; [Sat, Tue) includes Monday => 1
      expect(DailyScanCalendar().countBusinessDays(saturday, monday), 0);
      expect(DailyScanCalendar().countBusinessDays(saturday, tuesday), 1);
    });

    test('consecutive weekday holidays are both excluded', () {
      final List<CivilDate> holidays = <CivilDate>[
        CivilDate.parse('2026-01-01'),
        CivilDate.parse('2026-01-02'),
      ];
      final int actual = IndexedCalendar(holidays: holidays).countBusinessDays(
        CivilDate.parse('2025-12-31'),
        CivilDate.parse('2026-01-06'),
      );
      // Wed 31, Thu 1 hol, Fri 2 hol, Mon 5 => 2
      expect(actual, 2);
    });
  });

  group('IndexedCalendar addBusinessDays and state', () {
    test('n == 0 returns start unchanged on weekend', () {
      final IndexedCalendar calendar = IndexedCalendar();
      final CivilDate saturday = CivilDate.parse('2026-01-03');
      expect(calendar.addBusinessDays(saturday, 0), saturday);
    });

    test('n == 0 returns start unchanged on holiday', () {
      final CivilDate holiday = CivilDate.parse('2026-01-01');
      final IndexedCalendar calendar =
          IndexedCalendar(holidays: <CivilDate>[holiday]);
      expect(calendar.addBusinessDays(holiday, 0), holiday);
    });

    test('forward skips weekend and holidays; start not counted', () {
      final IndexedCalendar calendar = IndexedCalendar(
        holidays: <CivilDate>[
          CivilDate.parse('2026-01-01'),
          CivilDate.parse('2026-01-02'),
        ],
      );
      final CivilDate friday = CivilDate.parse('2025-12-26');
      expect(calendar.addBusinessDays(friday, 1).toString(), '2025-12-29');
      expect(calendar.addBusinessDays(friday, 3).toString(), '2025-12-31');
      // +4 skips New Year Thu/Fri holidays -> Mon 2026-01-05
      expect(calendar.addBusinessDays(friday, 4).toString(), '2026-01-05');
    });

    test('backward addBusinessDays', () {
      final IndexedCalendar calendar = IndexedCalendar(
        holidays: <CivilDate>[CivilDate.parse('2026-01-01')],
      );
      final CivilDate monday = CivilDate.parse('2026-01-05');
      expect(calendar.addBusinessDays(monday, -1).toString(), '2026-01-02');
      expect(calendar.addBusinessDays(monday, -2).toString(), '2025-12-31');
    });

    test('offset out of range throws', () {
      final IndexedCalendar calendar = IndexedCalendar();
      expect(
        () => calendar.addBusinessDays(CivilDate.parse('2026-01-05'), 100001),
        throwsA(
          isA<CalendarException>().having(
            (CalendarException e) => e.code,
            'code',
            CalendarErrorCode.offsetOutOfRange,
          ),
        ),
      );
    });

    test('result outside supported range throws', () {
      final IndexedCalendar calendar = IndexedCalendar();
      expect(
        () => calendar.addBusinessDays(CivilDate.parse('2100-12-31'), 5),
        throwsA(
          isA<CalendarException>().having(
            (CalendarException e) => e.code,
            'code',
            CalendarErrorCode.resultOutOfSupportedRange,
          ),
        ),
      );
    });

    test('addHoliday rebuilds index atomically and ignores weekend', () {
      final IndexedCalendar calendar = IndexedCalendar();
      final List<CivilDate> before = calendar.holidays;
      calendar.addHoliday(CivilDate.parse('2026-01-03')); // Saturday
      expect(calendar.holidays, before);
      calendar.addHoliday(CivilDate.parse('2026-01-05'));
      expect(calendar.holidays, <CivilDate>[CivilDate.parse('2026-01-05')]);
      calendar.addHoliday(CivilDate.parse('2026-01-05'));
      expect(calendar.holidays.length, 1);
      expect(
        calendar.countBusinessDays(
          CivilDate.parse('2026-01-05'),
          CivilDate.parse('2026-01-06'),
        ),
        0,
      );
    });

    test('construction drops weekend and duplicate holidays', () {
      final IndexedCalendar calendar = IndexedCalendar(
        holidays: <CivilDate>[
          CivilDate.parse('2026-01-05'),
          CivilDate.parse('2026-01-03'),
          CivilDate.parse('2026-01-05'),
          CivilDate.parse('2026-01-01'),
        ],
      );
      expect(
        calendar.holidays.map((CivilDate d) => d.toString()).toList(),
        <String>['2026-01-01', '2026-01-05'],
      );
    });

    test('addBusinessDays agrees with daily scan stepping', () {
      final List<CivilDate> holidays = <CivilDate>[
        CivilDate.parse('2026-04-03'),
        CivilDate.parse('2026-04-06'),
      ];
      final IndexedCalendar indexed = IndexedCalendar(holidays: holidays);
      final DailyScanCalendar daily = DailyScanCalendar(holidays: holidays);
      final CivilDate start = CivilDate.parse('2026-03-30');
      for (final int n in <int>[-5, -1, 0, 1, 2, 7, 12]) {
        final CivilDate actual = indexed.addBusinessDays(start, n);
        if (n == 0) {
          expect(actual, start);
          continue;
        }
        CivilDate cursor = start;
        int remaining = n.abs();
        final int step = n > 0 ? 1 : -1;
        while (remaining > 0) {
          cursor = cursor.addDays(step);
          if (daily.isBusinessDay(cursor)) {
            remaining -= 1;
          }
        }
        expect(actual, cursor, reason: 'n=$n');
      }
    });
  });

  group('Weekday formula unit', () {
    test('full weeks contribute five weekdays each', () {
      final CivilDate start = CivilDate.parse('2026-01-05'); // Monday
      final CivilDate end = start.addDays(14);
      expect(WeeklyFormulaCalendar.countWeekdays(start, end), 10);
    });

    test('DateTime.utc would normalize invalid dates that CivilDate rejects',
        () {
      final DateTime normalized = DateTime.utc(2026, 2, 29);
      expect(normalized.month, 3);
      expect(normalized.day, 1);
      expect(
        () => CivilDate(2026, 2, 29),
        throwsA(isA<CalendarException>()),
      );
    });
  });
}
