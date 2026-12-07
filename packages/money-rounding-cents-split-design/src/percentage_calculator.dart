import 'money.dart';
import 'rounding_rule.dart';

Money percentOf(Money base, int numerator, int denominator, RoundingRule rule) {
  if (denominator == 0) {
    throw ArgumentError('Denominator cannot be zero');
  }
  final totalCents = base.cents * numerator;
  final resultCents = applyRoundingRule(totalCents, denominator, rule);
  return Money(resultCents);
}
