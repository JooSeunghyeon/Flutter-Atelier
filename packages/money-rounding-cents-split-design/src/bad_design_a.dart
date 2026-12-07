int doubleToIntTruncate(double amount) {
  return (amount * 100).toInt();
}

double sumThenConvert(List<double> amounts) {
  final sum = amounts.fold(0.0, (a, b) => a + b);
  return doubleToIntTruncate(sum).toDouble();
}

double convertThenSum(List<double> amounts) {
  final sum = amounts.map(doubleToIntTruncate).fold(0, (a, b) => a + b);
  return sum.toDouble();
}
