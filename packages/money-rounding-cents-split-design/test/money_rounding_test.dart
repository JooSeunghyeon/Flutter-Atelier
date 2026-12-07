import 'dart:io';

import '../src/bad_design_a.dart';
import '../src/bad_design_b.dart';
import '../src/money.dart';
import '../src/rounding_rule.dart';
import '../src/percentage_calculator.dart';
import '../src/split_allocator.dart';

void main() {
  final tests = <(String, void Function())>[
    ('testBadDesignA_toIntTruncation', testBadDesignA_toIntTruncation),
    ('testBadDesignA_sumMismatch', testBadDesignA_sumMismatch),
    (
      'testBadDesignB_toStringAsFixedVsRound',
      testBadDesignB_toStringAsFixedVsRound,
    ),
    ('testBadDesignB_minusZeroString', testBadDesignB_minusZeroString),
    ('testBadDesignB_negativeDecimal', testBadDesignB_negativeDecimal),
    ('testBadDesignB_nanException', testBadDesignB_nanException),
    ('testBadDesignB_infinityException', testBadDesignB_infinityException),
    ('testMoney_parseValid', testMoney_parseValid),
    ('testMoney_parseNegative', testMoney_parseNegative),
    (
      'testMoney_parseMinusZeroNormalization',
      testMoney_parseMinusZeroNormalization,
    ),
    ('testMoney_parseDecimalPlaces', testMoney_parseDecimalPlaces),
    ('testMoney_parseEmptyString', testMoney_parseEmptyString),
    ('testMoney_parseSignOnly', testMoney_parseSignOnly),
    ('testMoney_parseNanString', testMoney_parseNanString),
    ('testMoney_parseWhitespace', testMoney_parseWhitespace),
    (
      'testMoney_parseMoreThanTwoDecimalPlaces',
      testMoney_parseMoreThanTwoDecimalPlaces,
    ),
    ('testMoney_parseInvalidFormats', testMoney_parseInvalidFormats),
    ('testMoney_addition', testMoney_addition),
    ('testMoney_subtraction', testMoney_subtraction),
    ('testMoney_negation', testMoney_negation),
    ('testMoney_toString', testMoney_toString),
    ('testMoney_toStringWithCommas', testMoney_toStringWithCommas),
    ('testMoney_equality', testMoney_equality),
    ('testMoney_hashCode', testMoney_hashCode),
    ('testPercentage_halfAwayFromZero', testPercentage_halfAwayFromZero),
    ('testPercentage_halfEven', testPercentage_halfEven),
    ('testPercentage_floor', testPercentage_floor),
    ('testPercentage_ceil', testPercentage_ceil),
    ('testPercentage_negative', testPercentage_negative),
    ('testPercentage_exactlyHalf', testPercentage_exactlyHalf),
    ('testPercentage_zero', testPercentage_zero),
    ('testPercentage_denominatorZero', testPercentage_denominatorZero),
    ('testPercentage_negativeImprecise', testPercentage_negativeImprecise),
    ('testPercentage_negativeDenominator', testPercentage_negativeDenominator),
    ('testPercentage_negativeImprecise', testPercentage_negativeImprecise),
    ('testPercentage_negativeDenominator', testPercentage_negativeDenominator),
    ('testSplitEvenly_basic', testSplitEvenly_basic),
    ('testSplitEvenly_remainder', testSplitEvenly_remainder),
    ('testSplitEvenly_negative', testSplitEvenly_negative),
    ('testSplitEvenly_one', testSplitEvenly_one),
    ('testSplitEvenly_zero', testSplitEvenly_zero),
    ('testSplitEvenly_invalidParts', testSplitEvenly_invalidParts),
    ('testSplitEvenly_sumPreservation', testSplitEvenly_sumPreservation),
    ('testAllocate_basic', testAllocate_basic),
    ('testAllocate_remainder', testAllocate_remainder),
    ('testAllocate_negative', testAllocate_negative),
    ('testAllocate_emptyWeights', testAllocate_emptyWeights),
    ('testAllocate_negativeWeight', testAllocate_negativeWeight),
    ('testAllocate_zeroTotalWeight', testAllocate_zeroTotalWeight),
    ('testAllocate_sumPreservation', testAllocate_sumPreservation),
    ('testAllocate_tieBreaking', testAllocate_tieBreaking),
    ('testAllocate_largeTieBreaking', testAllocate_largeTieBreaking),
  ];

  int passed = 0;
  int failed = 0;

  for (final test in tests) {
    try {
      test.$2();
      passed++;
      print('✓ ${test.$1}');
    } catch (e, stack) {
      failed++;
      print('✗ ${test.$1}: $e');
      if (failed <= 3) {
        print('  ${stack.toString().split('\n').take(3).join('\n  ')}');
      }
    }
  }

  print('\n전체: ${tests.length}개 / 통과: $passed개 / 실패: $failed개');

  if (failed > 0) {
    exit(1);
  }
}

void testBadDesignA_toIntTruncation() {
  _assertEqual(doubleToIntTruncate(19.99), 1998);
  _assertEqual(doubleToIntTruncate(1.15), 114);
  _assertEqual(doubleToIntTruncate(0.07), 7);
}

void testBadDesignA_sumMismatch() {
  final amounts = [10.10, 20.20, 30.30];
  final sumThen = sumThenConvert(amounts);
  final convertThen = convertThenSum(amounts);
  _assert(sumThen != convertThen, 'Sum order should produce different results');
}

void testBadDesignB_toStringAsFixedVsRound() {
  _assertEqual(doubleToStringAsFixedToCents(2.675), 267);
  _assertEqual(doubleToRoundedCents(2.675), 268);
  _assertEqual(doubleToStringAsFixedToCents(1.005), 100);
  _assertEqual(doubleToRoundedCents(1.005), 100);
}

void testBadDesignB_minusZeroString() {
  final result = (-0.001).toStringAsFixed(2);
  _assertEqual(result, '-0.00');
  _assertEqual(doubleToStringAsFixedToCents(-0.001), 0);
}

void testBadDesignB_nanException() {
  try {
    double.nan.round();
    throw Exception('Expected UnsupportedError');
  } on UnsupportedError {
    // Expected
  }
}

void testBadDesignB_infinityException() {
  try {
    double.infinity.toInt();
    throw Exception('Expected UnsupportedError');
  } on UnsupportedError {
    // Expected
  }
}

void testMoney_parseValid() {
  _assertEqual(Money.parse('19.99').cents, 1999);
  _assertEqual(Money.parse('100').cents, 10000);
  _assertEqual(Money.parse('0.1').cents, 10);
  _assertEqual(Money.parse('0.01').cents, 1);
}

void testMoney_parseNegative() {
  _assertEqual(Money.parse('-0.05').cents, -5);
  _assertEqual(Money.parse('-100').cents, -10000);
  _assertEqual(Money.parse('-1.23').cents, -123);
}

void testMoney_parseMinusZeroNormalization() {
  _assertEqual(Money.parse('-0.00').cents, 0);
  _assertEqual(Money.parse('-0').cents, 0);
  _assertEqual(Money.parse('0.00').cents, 0);
}

void testMoney_parseDecimalPlaces() {
  _assertEqual(Money.parse('1.5').cents, 150);
  _assertEqual(Money.parse('1.50').cents, 150);
  _assertEqual(Money.parse('1').cents, 100);
}

void testMoney_parseEmptyString() {
  _assertThrows<FormatException>(() => Money.parse(''));
  _assertThrows<FormatException>(() => Money.parse('   '));
}

void testMoney_parseSignOnly() {
  _assertThrows<FormatException>(() => Money.parse('-'));
  _assertThrows<FormatException>(() => Money.parse('+'));
}

void testMoney_parseNanString() {
  _assertThrows<FormatException>(() => Money.parse('NaN'));
  _assertThrows<FormatException>(() => Money.parse('nan'));
}

void testMoney_parseWhitespace() {
  _assertEqual(Money.parse('  10.00  ').cents, 1000);
}

void testMoney_parseMoreThanTwoDecimalPlaces() {
  _assertThrows<FormatException>(() => Money.parse('1.123'));
  _assertThrows<FormatException>(() => Money.parse('1.999'));
}

void testMoney_addition() {
  final m1 = Money(1999);
  final m2 = Money(10);
  _assertEqual((m1 + m2).cents, 2009);
}

void testMoney_subtraction() {
  final m1 = Money(1999);
  final m2 = Money(10);
  _assertEqual((m1 - m2).cents, 1989);
}

void testMoney_negation() {
  final m = Money(100);
  _assertEqual((-m).cents, -100);
  _assertEqual((-Money(-100)).cents, 100);
}

void testMoney_toString() {
  _assertEqual(Money(1999).toString(), '19.99');
  _assertEqual(Money(-5).toString(), '-0.05');
  _assertEqual(Money(10000).toString(), '100.00');
  _assertEqual(Money(0).toString(), '0.00');
}

void testMoney_toStringWithCommas() {
  _assertEqual(Money(123456789).toStringWithCommas(), '1,234,567.89');
  _assertEqual(Money(1000).toStringWithCommas(), '10.00');
  _assertEqual(Money(-123456789).toStringWithCommas(), '-1,234,567.89');
}

void testMoney_equality() {
  final m1 = Money(1000);
  final m2 = Money(1000);
  final m3 = Money(2000);
  _assert(m1 == m2, 'Same cents should be equal');
  _assert(m1 != m3, 'Different cents should not be equal');
}

void testMoney_hashCode() {
  final m1 = Money(1000);
  final m2 = Money(1000);
  _assertEqual(m1.hashCode, m2.hashCode);
}

void testPercentage_halfAwayFromZero() {
  final base = Money(10000);
  _assertEqual(
    percentOf(base, 1, 3, RoundingRule.halfAwayFromZero).cents,
    3333,
  );
  _assertEqual(
    percentOf(Money(5), 1, 2, RoundingRule.halfAwayFromZero).cents,
    3,
  );
}

void testPercentage_halfEven() {
  final base = Money(10000);
  _assertEqual(percentOf(base, 1, 3, RoundingRule.halfEven).cents, 3333);
  _assertEqual(percentOf(Money(5), 1, 2, RoundingRule.halfEven).cents, 2);
  _assertEqual(percentOf(Money(7), 1, 2, RoundingRule.halfEven).cents, 4);
}

void testPercentage_floor() {
  final base = Money(10000);
  _assertEqual(percentOf(base, 1, 3, RoundingRule.floor).cents, 3333);
  _assertEqual(percentOf(Money(5), 1, 2, RoundingRule.floor).cents, 2);
}

void testPercentage_ceil() {
  final base = Money(10000);
  _assertEqual(percentOf(base, 1, 3, RoundingRule.ceil).cents, 3334);
  _assertEqual(percentOf(Money(5), 1, 2, RoundingRule.ceil).cents, 3);
}

void testPercentage_negative() {
  final base = Money(-500);
  _assertEqual(
    percentOf(base, 1, 2, RoundingRule.halfAwayFromZero).cents,
    -250,
  );
  _assertEqual(percentOf(base, 1, 2, RoundingRule.floor).cents, -250);
}

void testPercentage_exactlyHalf() {
  _assertEqual(
    percentOf(Money(5), 1, 2, RoundingRule.halfAwayFromZero).cents,
    3,
  );
  _assertEqual(percentOf(Money(5), 1, 2, RoundingRule.halfEven).cents, 2);
  _assertEqual(
    percentOf(Money(-5), 1, 2, RoundingRule.halfAwayFromZero).cents,
    -3,
  );
}

void testPercentage_zero() {
  _assertEqual(
    percentOf(Money(0), 1, 2, RoundingRule.halfAwayFromZero).cents,
    0,
  );
}

void testPercentage_denominatorZero() {
  _assertThrows<ArgumentError>(
    () => percentOf(Money(100), 1, 0, RoundingRule.halfAwayFromZero),
  );
}

void testSplitEvenly_basic() {
  final parts = splitEvenly(Money(300), 3);
  _assertEqual(parts.length, 3);
  _assertEqual(parts[0].cents, 100);
  _assertEqual(parts[1].cents, 100);
  _assertEqual(parts[2].cents, 100);
}

void testSplitEvenly_remainder() {
  final parts = splitEvenly(Money(10), 3);
  _assertEqual(parts.length, 3);
  _assertEqual(parts[0].cents, 4);
  _assertEqual(parts[1].cents, 3);
  _assertEqual(parts[2].cents, 3);
  final sum = parts.fold(Money(0), (a, b) => a + b);
  _assertEqual(sum.cents, 10);
}

void testSplitEvenly_negative() {
  final parts = splitEvenly(Money(-10), 3);
  _assertEqual(parts.length, 3);
  _assertEqual(parts[0].cents, -4);
  _assertEqual(parts[1].cents, -3);
  _assertEqual(parts[2].cents, -3);
  final sum = parts.fold(Money(0), (a, b) => a + b);
  _assertEqual(sum.cents, -10);
}

void testSplitEvenly_one() {
  final parts = splitEvenly(Money(100), 1);
  _assertEqual(parts.length, 1);
  _assertEqual(parts[0].cents, 100);
}

void testSplitEvenly_zero() {
  final parts = splitEvenly(Money(0), 3);
  _assertEqual(parts.length, 3);
  _assertEqual(parts[0].cents, 0);
  _assertEqual(parts[1].cents, 0);
  _assertEqual(parts[2].cents, 0);
}

void testSplitEvenly_invalidParts() {
  _assertThrows<ArgumentError>(() => splitEvenly(Money(100), 0));
  _assertThrows<ArgumentError>(() => splitEvenly(Money(100), -1));
}

void testSplitEvenly_sumPreservation() {
  for (var parts = 1; parts <= 12; parts++) {
    for (final totalCents in [1, 10, 100, 1000, 9999]) {
      final total = Money(totalCents);
      final split = splitEvenly(total, parts);
      final sum = split.fold(Money(0), (a, b) => a + b);
      _assertEqual(
        sum.cents,
        totalCents,
        'Split $totalCents into $parts parts',
      );
    }
  }
}

void testAllocate_basic() {
  final parts = allocate(Money(100), [1, 1, 1]);
  _assertEqual(parts.length, 3);
  final sum = parts.fold(Money(0), (a, b) => a + b);
  _assertEqual(sum.cents, 100);
}

void testAllocate_remainder() {
  final parts = allocate(Money(100), [1, 2, 3]);
  _assertEqual(parts.length, 3);
  final sum = parts.fold(Money(0), (a, b) => a + b);
  _assertEqual(sum.cents, 100);
}

void testAllocate_negative() {
  final parts = allocate(Money(-100), [1, 2, 3]);
  _assertEqual(parts.length, 3);
  final sum = parts.fold(Money(0), (a, b) => a + b);
  _assertEqual(sum.cents, -100);
}

void testAllocate_emptyWeights() {
  _assertThrows<ArgumentError>(() => allocate(Money(100), []));
}

void testAllocate_negativeWeight() {
  _assertThrows<ArgumentError>(() => allocate(Money(100), [1, -1, 2]));
}

void testAllocate_zeroTotalWeight() {
  _assertThrows<ArgumentError>(() => allocate(Money(100), [0, 0, 0]));
}

void testAllocate_sumPreservation() {
  final weights = [1, 2, 3, 4, 5];
  for (final totalCents in [1, 10, 100, 999, 10000]) {
    final total = Money(totalCents);
    final parts = allocate(total, weights);
    final sum = parts.fold(Money(0), (a, b) => a + b);
    _assertEqual(
      sum.cents,
      totalCents,
      'Allocate $totalCents with weights $weights',
    );
  }
}

void _assert(bool condition, String message) {
  if (!condition) {
    throw Exception('Assertion failed: $message');
  }
}

void _assertEqual<T>(T actual, T expected, [String? context]) {
  if (actual != expected) {
    final msg = context != null
        ? '$context: Expected $expected, got $actual'
        : 'Expected $expected, got $actual';
    throw Exception(msg);
  }
}

void _assertThrows<T extends Object>(void Function() fn) {
  try {
    fn();
    throw Exception('Expected $T to be thrown');
  } on T {
    // Expected
  } catch (e) {
    throw Exception('Expected $T but got ${e.runtimeType}');
  }
}

void testBadDesignB_negativeDecimal() {
  _assertEqual(doubleToStringAsFixedToCents(-0.05), -5);
  _assertEqual(doubleToStringAsFixedToCents(-0.01), -1);
}

void testMoney_parseInvalidFormats() {
  _assertThrows<FormatException>(() => Money.parse('1.-5'));
  _assertThrows<FormatException>(() => Money.parse('1.+5'));
  _assertThrows<FormatException>(() => Money.parse('5.'));
  _assertThrows<FormatException>(() => Money.parse('.5'));
  _assertThrows<FormatException>(() => Money.parse('1.5.0'));
  _assertThrows<FormatException>(() => Money.parse('1 .5'));
  _assertThrows<FormatException>(() => Money.parse('--1'));
  _assertThrows<FormatException>(() => Money.parse('+-1'));
}

void testPercentage_negativeImprecise() {
  _assertEqual(percentOf(Money(-7), 1, 3, RoundingRule.floor).cents, -3);
  _assertEqual(
    percentOf(Money(-7), 1, 3, RoundingRule.halfAwayFromZero).cents,
    -2,
  );
  _assertEqual(percentOf(Money(-7), 1, 3, RoundingRule.ceil).cents, -2);
  _assertEqual(percentOf(Money(-7), 1, 3, RoundingRule.halfEven).cents, -2);
  _assertEqual(percentOf(Money(-5), 1, 2, RoundingRule.floor).cents, -3);
  _assertEqual(percentOf(Money(-1), 1, 2, RoundingRule.floor).cents, -1);
}

void testPercentage_negativeDenominator() {
  _assertEqual(percentOf(Money(10), 1, -2, RoundingRule.floor).cents, -5);
  _assertEqual(percentOf(Money(-10), 1, -2, RoundingRule.floor).cents, 5);
}

void testAllocate_tieBreaking() {
  final parts = allocate(Money(11), [3, 3, 2, 2]);
  _assertEqual(
    parts[0].cents + parts[1].cents + parts[2].cents + parts[3].cents,
    11,
  );
  _assertEqual(parts[0].cents, 4);
  _assertEqual(parts[1].cents, 3);
  _assertEqual(parts[2].cents, 2);
  _assertEqual(parts[3].cents, 2);
}

void testAllocate_largeTieBreaking() {
  final weights40 = List<int>.filled(40, 1);
  final parts7 = allocate(Money(7), weights40);
  _assertEqual(parts7.fold(Money(0), (a, b) => a + b).cents, 7);
  for (var i = 0; i < 7; i++) {
    _assertEqual(parts7[i].cents, 1, 'parts7[$i]');
  }
  for (var i = 7; i < 40; i++) {
    _assertEqual(parts7[i].cents, 0, 'parts7[$i]');
  }
  final parts45 = allocate(Money(45), weights40);
  _assertEqual(parts45.fold(Money(0), (a, b) => a + b).cents, 45);
  for (var i = 0; i < 5; i++) {
    _assertEqual(parts45[i].cents, 2, 'parts45[$i]');
  }
  for (var i = 5; i < 40; i++) {
    _assertEqual(parts45[i].cents, 1, 'parts45[$i]');
  }
}
