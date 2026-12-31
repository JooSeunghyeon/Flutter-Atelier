import 'package:business_day_calendar_counting_design/business_day_benchmark.dart';
import 'package:business_day_calendar_counting_design/civil_date.dart';
import 'package:business_day_calendar_counting_design/daily_scan_calendar.dart';
import 'package:business_day_calendar_counting_design/indexed_calendar.dart';
import 'package:business_day_calendar_counting_design/naive_count.dart';
import 'package:business_day_calendar_counting_design/weekly_formula_calendar.dart';

void main() {
  print('=== Business Day Calendar Counting Design Demo ===\n');
  demonstrateNaiveFailures();
  print('');
  demonstrateAgreement();
  print('');
  demonstrateAddBusinessDays();
  print('');
  runBenchmark();
}

void demonstrateNaiveFailures() {
  print('--- A. NaiveCount 실패 사례 ---');
  const NaiveCount naive = NaiveCount();
  final CivilDate start = CivilDate.parse('2026-01-01'); // Thursday
  final CivilDate end = CivilDate.parse('2026-01-08'); // Thursday
  // Half-open truth for [Thu..Thu): Thu,Fri,Mon,Tue,Wed = 5 (no holidays)
  final DailyScanCalendar empty = DailyScanCalendar();
  final int truth = empty.countBusinessDays(start, end);
  final int inclusiveOvercount =
      naive.countInclusive(start, end, const <CivilDate>[]);
  print('B truth [2026-01-01, 2026-01-08): $truth');
  print('A inclusive both endpoints (no holidays): $inclusiveOvercount');

  final CivilDate saturdayHoliday = CivilDate.parse('2026-01-03'); // Sat
  final int weekendHolidayDouble = naive.countInclusive(
    start,
    end,
    <CivilDate>[saturdayHoliday],
  );
  print(
    'A holiday on weekend subtracted (Sat 2026-01-03): $weekendHolidayDouble',
  );

  final CivilDate mondayHoliday = CivilDate.parse('2026-01-05');
  final int duplicateHolidays = naive.countInclusive(
    start,
    end,
    <CivilDate>[mondayHoliday, mondayHoliday],
  );
  print('A duplicate Mon holiday subtracted twice: $duplicateHolidays');
}

void demonstrateAgreement() {
  print('--- B/C/D 합의 (관측값) ---');
  final List<CivilDate> holidays = <CivilDate>[
    CivilDate.parse('2026-01-01'), // Thu New Year
    CivilDate.parse('2026-01-03'), // Sat (ignored by B/C/D logic)
    CivilDate.parse('2026-01-01'), // duplicate
    CivilDate.parse('2025-12-25'), // Thu Christmas (outside some ranges)
  ];
  final CivilDate start = CivilDate.parse('2025-12-29'); // Monday
  final CivilDate end = CivilDate.parse('2026-01-10'); // Saturday
  final DailyScanCalendar daily = DailyScanCalendar(holidays: holidays);
  final WeeklyFormulaCalendar weekly =
      WeeklyFormulaCalendar(holidays: holidays);
  final IndexedCalendar indexed = IndexedCalendar(holidays: holidays);
  final int b = daily.countBusinessDays(start, end);
  final int c = weekly.countBusinessDays(start, end);
  final int d = indexed.countBusinessDays(start, end);
  print('interval [$start, $end)');
  print('B DailyScan: $b');
  print('C WeeklyFormula: $c');
  print('D Indexed: $d');
  print('indexed holidays (weekday unique): ${indexed.holidays}');
}

void demonstrateAddBusinessDays() {
  print('--- D. addBusinessDays 관측값 ---');
  final IndexedCalendar calendar = IndexedCalendar(
    holidays: <CivilDate>[
      CivilDate.parse('2026-01-01'),
      CivilDate.parse('2026-01-02'), // Fri consecutive
    ],
  );
  final CivilDate friday = CivilDate.parse('2025-12-26'); // Friday
  final CivilDate saturday = CivilDate.parse('2025-12-27');
  print(
      'add(+0) on Saturday $saturday -> ${calendar.addBusinessDays(saturday, 0)}');
  print(
      'add(+1) from Friday $friday -> ${calendar.addBusinessDays(friday, 1)}');
  print(
      'add(+3) from Friday $friday -> ${calendar.addBusinessDays(friday, 3)}');
  print(
    'add(+4) from Friday $friday (skips New Year week holidays) -> ${calendar.addBusinessDays(friday, 4)}',
  );
  print(
    'add(-1) from Monday 2026-01-05 -> ${calendar.addBusinessDays(CivilDate.parse('2026-01-05'), -1)}',
  );
}

void runBenchmark() {
  print('--- Benchmark (machine dependent) ---');
  final List<CivilDate> holidays = <CivilDate>[
    for (int year = 2020; year <= 2030; year++) ...<CivilDate>[
      CivilDate(year, 1, 1),
      CivilDate(year, 12, 25),
      if (CivilDate(year, 7, 4).isWeekday) CivilDate(year, 7, 4),
    ],
  ];
  final BusinessDayBenchmark benchmark = BusinessDayBenchmark(
    holidays: holidays,
    queryPairs: 200,
    repeats: 40,
  );
  for (final BenchmarkSample sample in benchmark.run()) {
    print(
      '${sample.label}: ${sample.elapsedMicroseconds} us '
      '(${sample.iterations} ops, ${sample.microsecondsPerOp.toStringAsFixed(3)} us/op)',
    );
  }
}
