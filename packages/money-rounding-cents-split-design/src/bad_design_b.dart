int doubleToStringAsFixedToCents(double amount) {
  final str = amount.toStringAsFixed(2);
  if (str.contains('e') || str.contains('E')) {
    return (amount * 100).round();
  }
  final isNegative = str.startsWith('-');
  final parts = str.split('.');
  final dollars = int.parse(parts[0]);
  final cents = parts.length > 1 ? int.parse(parts[1]) : 0;
  return dollars * 100 +
      (isNegative && dollars == 0 ? -cents : (dollars < 0 ? -cents : cents));
}

int doubleToRoundedCents(double amount) {
  return (amount * 100).round();
}
