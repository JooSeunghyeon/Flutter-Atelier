import 'civil_date.dart';

/// Design A: deliberately naive business-day estimate.
///
/// Uses calendar-day span with both endpoints included, subtracts
/// `2 * (totalDays ~/ 7)`, then subtracts every supplied holiday that falls
/// inside the closed interval — without checking weekends or duplicates.
///
/// Observed wrong results include:
/// - holiday on a weekend subtracted twice (weekend via formula + holiday),
/// - duplicate holidays subtracted repeatedly,
/// - inclusive endpoints overcounting by one versus half-open `[start, end)`.
final class NaiveCount {
  const NaiveCount();

  /// Returns the naive estimate for the closed interval `[start, end]`.
  ///
  /// Does not validate order. When `end < start`, the span can be negative.
  int countInclusive(CivilDate start, CivilDate end, List<CivilDate> holidays) {
    final int totalDays = end.epochDay - start.epochDay + 1;
    final int weekendApprox = 2 * (totalDays ~/ 7);
    int count = totalDays - weekendApprox;
    for (final CivilDate holiday in holidays) {
      if (holiday.epochDay >= start.epochDay &&
          holiday.epochDay <= end.epochDay) {
        count -= 1;
      }
    }
    return count;
  }
}
