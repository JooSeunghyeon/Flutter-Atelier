enum RoundingRule { halfAwayFromZero, halfEven, floor, ceil }

int _floorDiv(int numerator, int denominator) {
  final quotient = numerator ~/ denominator;
  final remainder = numerator % denominator;
  if (remainder == 0) {
    return quotient;
  }
  if ((numerator < 0) != (denominator < 0)) {
    return quotient - 1;
  }
  return quotient;
}

int applyRoundingRule(int numerator, int denominator, RoundingRule rule) {
  if (denominator == 0) {
    throw ArgumentError('Denominator cannot be zero');
  }
  var num = numerator;
  var den = denominator;
  if (den < 0) {
    num = -num;
    den = -den;
  }
  final floorQuotient = _floorDiv(num, den);
  final floorRemainder = num - floorQuotient * den;
  if (floorRemainder == 0) {
    return floorQuotient;
  }
  final isExactlyHalf = floorRemainder * 2 == den;
  switch (rule) {
    case RoundingRule.halfAwayFromZero:
      if (isExactlyHalf) {
        return floorQuotient >= 0 ? floorQuotient + 1 : floorQuotient;
      }
      if (floorRemainder * 2 > den) {
        return floorQuotient + 1;
      }
      return floorQuotient;
    case RoundingRule.halfEven:
      if (isExactlyHalf) {
        return floorQuotient.isEven ? floorQuotient : floorQuotient + 1;
      }
      if (floorRemainder * 2 > den) {
        return floorQuotient + 1;
      }
      return floorQuotient;
    case RoundingRule.floor:
      return floorQuotient;
    case RoundingRule.ceil:
      return floorQuotient + 1;
  }
}
