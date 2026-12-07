enum RoundingRule { halfAwayFromZero, halfEven, floor, ceil }

int applyRoundingRule(int numerator, int denominator, RoundingRule rule) {
  final quotient = numerator ~/ denominator;
  final remainder = numerator % denominator;
  if (remainder == 0) {
    return quotient;
  }
  final absRemainder = remainder.abs();
  final absDenominator = denominator.abs();
  final halfDenominator = absDenominator ~/ 2;
  final isExactlyHalf = absRemainder * 2 == absDenominator;
  switch (rule) {
    case RoundingRule.halfAwayFromZero:
      if (isExactlyHalf || absRemainder > halfDenominator) {
        return numerator >= 0 ? quotient + 1 : quotient - 1;
      }
      return quotient;
    case RoundingRule.halfEven:
      if (isExactlyHalf) {
        return quotient.isEven
            ? quotient
            : (numerator >= 0 ? quotient + 1 : quotient - 1);
      }
      if (absRemainder > halfDenominator) {
        return numerator >= 0 ? quotient + 1 : quotient - 1;
      }
      return quotient;
    case RoundingRule.floor:
      return quotient;
    case RoundingRule.ceil:
      if (remainder != 0) {
        return numerator >= 0 ? quotient + 1 : quotient;
      }
      return quotient;
  }
}
