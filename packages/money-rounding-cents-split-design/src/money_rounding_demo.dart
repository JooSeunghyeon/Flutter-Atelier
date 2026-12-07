import 'bad_design_a.dart';
import 'bad_design_b.dart';
import 'money.dart';
import 'rounding_rule.dart';
import 'percentage_calculator.dart';
import 'split_allocator.dart';

void main() {
  print('=== 나쁜 설계 A: double + toInt() 절삭 ===\n');
  demonstrateBadDesignA();

  print('\n=== 나쁜 설계 B: double + toStringAsFixed/round 혼용 ===\n');
  demonstrateBadDesignB();

  print('\n=== 설계 C: 정수 센트 Money 값 타입 ===\n');
  demonstrateMoneyValueType();

  print('\n=== 설계 D: 규칙 명시 비율 계산 ===\n');
  demonstratePercentageCalculation();

  print('\n=== 설계 E: 나머지 분배 (합계 보존) ===\n');
  demonstrateSplitAllocation();
}

void demonstrateBadDesignA() {
  print('19.99 * 100 toInt: ${doubleToIntTruncate(19.99)}');
  print('1.15 * 100 toInt: ${doubleToIntTruncate(1.15)}');
  print('0.07 * 100 toInt: ${doubleToIntTruncate(0.07)}');

  final amounts = [10.10, 20.20, 30.30];
  print('\n합계 불일치:');
  print('  항목: ${amounts.join(", ")}');
  print('  합 뒤 변환: ${sumThenConvert(amounts)}');
  print('  변환 뒤 합: ${convertThenSum(amounts)}');
}

void demonstrateBadDesignB() {
  print(
    '2.675 toStringAsFixed(2) → cents: ${doubleToStringAsFixedToCents(2.675)}',
  );
  print('2.675 round → cents: ${doubleToRoundedCents(2.675)}');
  print(
    '1.005 toStringAsFixed(2) → cents: ${doubleToStringAsFixedToCents(1.005)}',
  );
  print('1.005 round → cents: ${doubleToRoundedCents(1.005)}');

  print('\n특수 문자열:');
  print('  -0.001 toStringAsFixed(2) = "${(-0.001).toStringAsFixed(2)}"');
  print(
    '  -0.001 toStringAsFixed → cents: ${doubleToStringAsFixedToCents(-0.001)}',
  );

  print('\nNaN/Infinity:');
  try {
    print('  double.nan.round() = ${double.nan.round()}');
  } catch (e) {
    print('  double.nan.round() 예외: ${e.toString().split('\n').first}');
  }
}

void demonstrateMoneyValueType() {
  final m1 = Money.parse('19.99');
  final m2 = Money.parse('-0.05');
  final m3 = Money.parse('100');
  final m4 = Money.parse('0.1');

  print('파싱 결과:');
  print('  "19.99" → ${m1.cents} cents → ${m1.toString()}');
  print('  "-0.05" → ${m2.cents} cents → ${m2.toString()}');
  print('  "100" → ${m3.cents} cents → ${m3.toString()}');
  print('  "0.1" → ${m4.cents} cents → ${m4.toString()}');

  print('\n"-0.00" 정규화:');
  final zero = Money.parse('-0.00');
  print('  Money.parse("-0.00").cents = ${zero.cents}');
  print('  Money.parse("-0.00").toString() = "${zero.toString()}"');

  print('\n덧셈/뺄셈:');
  final sum = m1 + m4;
  final diff = m1 - m4;
  print('  19.99 + 0.1 = ${sum.toString()}');
  print('  19.99 - 0.1 = ${diff.toString()}');

  print('\n천 단위 쉼표:');
  final large = Money(123456789);
  print('  123456789 cents → ${large.toStringWithCommas()}');

  print('\n등가성:');
  final m5 = Money.parse('10.00');
  final m6 = Money(1000);
  print('  Money.parse("10.00") == Money(1000): ${m5 == m6}');
}

void demonstratePercentageCalculation() {
  final base = Money(10000);

  print('10000 cents (100.00)의 비율:');
  print(
    '  1/3 halfAwayFromZero: ${percentOf(base, 1, 3, RoundingRule.halfAwayFromZero).cents}',
  );
  print(
    '  1/3 halfEven: ${percentOf(base, 1, 3, RoundingRule.halfEven).cents}',
  );
  print('  1/3 floor: ${percentOf(base, 1, 3, RoundingRule.floor).cents}');
  print('  1/3 ceil: ${percentOf(base, 1, 3, RoundingRule.ceil).cents}');

  final baseNeg = Money(-500);
  print('\n-500 cents (-5.00)의 1/2 (정확):');
  print(
    '  halfAwayFromZero: ${percentOf(baseNeg, 1, 2, RoundingRule.halfAwayFromZero).cents}',
  );
  print('  halfEven: ${percentOf(baseNeg, 1, 2, RoundingRule.halfEven).cents}');
  print('  floor: ${percentOf(baseNeg, 1, 2, RoundingRule.floor).cents}');
  print('  ceil: ${percentOf(baseNeg, 1, 2, RoundingRule.ceil).cents}');

  final baseNegImprecise = Money(-7);
  print('\n-7 cents의 1/3 (비정확, -2.33...):');
  print(
    '  floor: ${percentOf(baseNegImprecise, 1, 3, RoundingRule.floor).cents}',
  );
  print(
    '  halfAwayFromZero: ${percentOf(baseNegImprecise, 1, 3, RoundingRule.halfAwayFromZero).cents}',
  );
  print(
    '  ceil: ${percentOf(baseNegImprecise, 1, 3, RoundingRule.ceil).cents}',
  );

  final baseHalf = Money(5);
  print('\n5 cents (0.05)의 1/2 (정확히 2.5 cents):');
  print(
    '  halfAwayFromZero: ${percentOf(baseHalf, 1, 2, RoundingRule.halfAwayFromZero).cents}',
  );
  print(
    '  halfEven: ${percentOf(baseHalf, 1, 2, RoundingRule.halfEven).cents}',
  );
  print('  floor: ${percentOf(baseHalf, 1, 2, RoundingRule.floor).cents}');
  print('  ceil: ${percentOf(baseHalf, 1, 2, RoundingRule.ceil).cents}');
}

void demonstrateSplitAllocation() {
  final total1 = Money(1000);
  final parts1 = splitEvenly(total1, 3);
  print('10.00을 3등분:');
  print('  결과: ${parts1.map((m) => m.toString()).join(", ")}');
  print('  합계: ${parts1.fold(Money(0), (a, b) => a + b).toString()}');
  print('  독립 반올림: 3.33 × 3 = 9.99 (불일치 예시)');

  final total2 = Money(10);
  final parts2 = splitEvenly(total2, 3);
  print('\n0.10을 3등분:');
  print('  결과: ${parts2.map((m) => m.cents).join(", ")} cents');
  print('  합계: ${parts2.fold(Money(0), (a, b) => a + b).cents} cents');

  final total3 = Money(-10);
  final parts3 = splitEvenly(total3, 3);
  print('\n-0.10을 3등분 (음수):');
  print('  결과: ${parts3.map((m) => m.cents).join(", ")} cents');
  print('  합계: ${parts3.fold(Money(0), (a, b) => a + b).cents} cents');

  final total4 = Money(100);
  final weights = [1, 2, 3];
  final parts4 = allocate(total4, weights);
  print('\n1.00을 가중치 [1, 2, 3]로 분배:');
  print('  결과: ${parts4.map((m) => m.cents).join(", ")} cents');
  print('  합계: ${parts4.fold(Money(0), (a, b) => a + b).cents} cents');

  final total5 = Money(100);
  final weights5 = [1, 1, 1];
  final parts5 = allocate(total5, weights5);
  print('\n1.00을 가중치 [1, 1, 1]로 분배 (동률):');
  print('  결과: ${parts5.map((m) => m.cents).join(", ")} cents');
  print('  합계: ${parts5.fold(Money(0), (a, b) => a + b).cents} cents');

  final total6 = Money(7);
  final weights40 = List<int>.filled(40, 1);
  final parts6 = allocate(total6, weights40);
  final nonZeroCount = parts6.where((m) => m.cents > 0).length;
  print('\n0.07을 가중치 40개(모두 1)로 분배 (큰 동률):');
  print('  앞 7개: 1 cent, 나머지 33개: 0 cents');
  print(
    '  실제: 1 cent 항목 $nonZeroCount개, 합계 ${parts6.fold(Money(0), (a, b) => a + b).cents} cents',
  );

  final total7 = Money(1);
  final parts7 = splitEvenly(total7, 1);
  print('\n경계: 0.01을 1등분:');
  print('  결과: ${parts7[0].cents} cents');
  print('  합계: ${parts7.fold(Money(0), (a, b) => a + b).cents} cents');
}
