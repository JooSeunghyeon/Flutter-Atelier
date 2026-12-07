import 'money.dart';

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

List<Money> splitEvenly(Money total, int parts) {
  if (parts <= 0) {
    throw ArgumentError('Parts must be positive');
  }
  final baseAmount = total.cents ~/ parts;
  final remainder = total.cents - (baseAmount * parts);
  final result = List<Money>.filled(parts, Money(baseAmount));
  final absRemainder = remainder.abs();
  if (remainder > 0) {
    for (var i = 0; i < absRemainder; i++) {
      result[i] = Money(result[i].cents + 1);
    }
  } else if (remainder < 0) {
    for (var i = 0; i < absRemainder; i++) {
      result[i] = Money(result[i].cents - 1);
    }
  }
  return result;
}

List<Money> allocate(Money total, List<int> weights) {
  if (weights.isEmpty) {
    throw ArgumentError('Weights cannot be empty');
  }
  if (weights.any((w) => w < 0)) {
    throw ArgumentError('Weights cannot be negative');
  }
  final totalWeight = weights.fold(0, (a, b) => a + b);
  if (totalWeight == 0) {
    throw ArgumentError('Total weight cannot be zero');
  }
  final result = <Money>[];
  var allocated = 0;
  final remainders = <(int, int)>[];
  for (var i = 0; i < weights.length; i++) {
    final weight = weights[i];
    final product = total.cents * weight;
    final floorQuotient = _floorDiv(product, totalWeight);
    final floorRemainder = product - floorQuotient * totalWeight;
    result.add(Money(floorQuotient));
    allocated += floorQuotient;
    remainders.add((i, floorRemainder));
  }
  final remaining = total.cents - allocated;
  remainders.sort((a, b) {
    final cmp = b.$2.compareTo(a.$2);
    if (cmp != 0) return cmp;
    return a.$1.compareTo(b.$1);
  });
  for (var i = 0; i < remaining; i++) {
    final index = remainders[i].$1;
    result[index] = Money(result[index].cents + 1);
  }
  return result;
}
