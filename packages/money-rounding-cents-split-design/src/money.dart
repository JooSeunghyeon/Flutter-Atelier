class Money {
  final int cents;

  const Money(this.cents);

  factory Money.parse(String str) {
    if (str.isEmpty) {
      throw FormatException('Empty string');
    }
    final trimmed = str.trim();
    if (trimmed.isEmpty) {
      throw FormatException('Empty string');
    }
    final pattern = RegExp(r'^[+-]?\d+(\.\d{1,2})?$');
    if (!pattern.hasMatch(trimmed)) {
      throw FormatException('Invalid format: $str');
    }
    final isNegative = trimmed.startsWith('-');
    final parts = trimmed.split('.');
    final dollars = int.parse(parts[0]);
    if (parts.length == 1) {
      return Money(dollars * 100);
    }
    final centsStr = parts[1];
    final paddedCents = centsStr.padRight(2, '0');
    final centsValue = int.parse(paddedCents);
    final totalCents =
        dollars * 100 +
        (isNegative && dollars == 0
            ? -centsValue
            : (dollars < 0 ? -centsValue : centsValue));
    return Money(totalCents);
  }

  Money operator +(Money other) => Money(cents + other.cents);

  Money operator -(Money other) => Money(cents - other.cents);

  Money operator -() => Money(-cents);

  @override
  String toString() {
    final absCents = cents.abs();
    final dollars = absCents ~/ 100;
    final centsRemainder = absCents % 100;
    final sign = cents < 0 ? '-' : '';
    return '$sign$dollars.${centsRemainder.toString().padLeft(2, '0')}';
  }

  String toStringWithCommas() {
    final absCents = cents.abs();
    final dollars = absCents ~/ 100;
    final centsRemainder = absCents % 100;
    final sign = cents < 0 ? '-' : '';
    final dollarsStr = _formatWithCommas(dollars);
    return '$sign$dollarsStr.${centsRemainder.toString().padLeft(2, '0')}';
  }

  String _formatWithCommas(int value) {
    final str = value.toString();
    final buffer = StringBuffer();
    var count = 0;
    for (var i = str.length - 1; i >= 0; i--) {
      if (count > 0 && count % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(str[i]);
      count++;
    }
    return buffer.toString().split('').reversed.join();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Money &&
          runtimeType == other.runtimeType &&
          cents == other.cents;

  @override
  int get hashCode => cents.hashCode;
}
