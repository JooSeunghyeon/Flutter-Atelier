import 'money.dart';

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
  final remainders = <(int, double)>[];
  for (var i = 0; i < weights.length; i++) {
    final weight = weights[i];
    final exact = (total.cents * weight) / totalWeight;
    final floored = exact.floor();
    result.add(Money(floored));
    allocated += floored;
    remainders.add((i, exact - floored));
  }
  var remaining = total.cents - allocated;
  remainders.sort((a, b) => b.$2.compareTo(a.$2));
  if (remaining > 0) {
    for (var i = 0; i < remaining; i++) {
      final index = remainders[i].$1;
      result[index] = Money(result[index].cents + 1);
    }
  } else if (remaining < 0) {
    for (var i = 0; i < -remaining; i++) {
      final index = remainders[i].$1;
      result[index] = Money(result[index].cents - 1);
    }
  }
  return result;
}
