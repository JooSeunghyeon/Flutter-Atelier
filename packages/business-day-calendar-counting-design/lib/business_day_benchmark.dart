import 'civil_date.dart';
import 'daily_scan_calendar.dart';
import 'indexed_calendar.dart';
import 'weekly_formula_calendar.dart';

/// Micro-benchmark sample for designs B/C/D (wall-clock; machine dependent).
final class BenchmarkSample {
  const BenchmarkSample({
    required this.label,
    required this.iterations,
    required this.elapsedMicroseconds,
  });

  final String label;
  final int iterations;
  final int elapsedMicroseconds;

  double get microsecondsPerOp => elapsedMicroseconds / iterations;
}

/// Builds shared holidays and runs repeated count / add queries.
final class BusinessDayBenchmark {
  BusinessDayBenchmark({
    required this.holidays,
    this.queryPairs = 200,
    this.repeats = 50,
  });

  final List<CivilDate> holidays;
  final int queryPairs;
  final int repeats;

  List<BenchmarkSample> run() {
    final List<(CivilDate, CivilDate)> pairs = _buildPairs();
    final Stopwatch watch = Stopwatch();
    watch.start();
    final IndexedCalendar indexed = IndexedCalendar(holidays: holidays);
    watch.stop();
    final int indexBuildUs = watch.elapsedMicroseconds;
    final DailyScanCalendar daily = DailyScanCalendar(holidays: holidays);
    final WeeklyFormulaCalendar weekly =
        WeeklyFormulaCalendar(holidays: holidays);
    final List<BenchmarkSample> samples = <BenchmarkSample>[
      BenchmarkSample(
        label: 'D IndexedCalendar construction',
        iterations: 1,
        elapsedMicroseconds: indexBuildUs,
      ),
      _measure(
        'B DailyScan countBusinessDays',
        () {
          for (final (CivilDate start, CivilDate end) in pairs) {
            daily.countBusinessDays(start, end);
          }
        },
      ),
      _measure(
        'C WeeklyFormula countBusinessDays',
        () {
          for (final (CivilDate start, CivilDate end) in pairs) {
            weekly.countBusinessDays(start, end);
          }
        },
      ),
      _measure(
        'D Indexed countBusinessDays',
        () {
          for (final (CivilDate start, CivilDate end) in pairs) {
            indexed.countBusinessDays(start, end);
          }
        },
      ),
      _measure(
        'D Indexed addBusinessDays(+5)',
        () {
          for (final (CivilDate start, CivilDate _) in pairs) {
            indexed.addBusinessDays(start, 5);
          }
        },
      ),
    ];
    return samples;
  }

  BenchmarkSample _measure(String label, void Function() body) {
    for (int i = 0; i < 2; i++) {
      body();
    }
    final Stopwatch watch = Stopwatch()..start();
    for (int i = 0; i < repeats; i++) {
      body();
    }
    watch.stop();
    return BenchmarkSample(
      label: label,
      iterations: repeats * queryPairs,
      elapsedMicroseconds: watch.elapsedMicroseconds,
    );
  }

  List<(CivilDate, CivilDate)> _buildPairs() {
    final CivilDate origin = CivilDate.parse('2024-01-02');
    final List<(CivilDate, CivilDate)> pairs = <(CivilDate, CivilDate)>[];
    for (int i = 0; i < queryPairs; i++) {
      final CivilDate start = origin.addDays(i * 3);
      final CivilDate end = start.addDays(30 + (i % 17));
      pairs.add((start, end));
    }
    return pairs;
  }
}
