import 'package:extension_type_id_validation_bypass_design/id_benchmark.dart';

void main() {
  const int iterations = 200000;
  print('=== Extension-type vs class-wrapper ID Map benchmark ===');
  print('iterations=$iterations, Dart VM wall-clock microseconds\n');
  final IdBenchmarkResult result = runIdMapBenchmark(iterations: iterations);
  print(
    'B Validated extension build: ${result.validatedBuildUs} us total, '
    '~${(result.validatedBuildUs / iterations).toStringAsFixed(3)} us/op',
  );
  print(
    'B Validated extension lookup: ${result.validatedLookupUs} us total, '
    '~${(result.validatedLookupUs / iterations).toStringAsFixed(3)} us/op',
  );
  print(
    'C Class wrapper build: ${result.classBuildUs} us total, '
    '~${(result.classBuildUs / iterations).toStringAsFixed(3)} us/op',
  );
  print(
    'C Class wrapper lookup: ${result.classLookupUs} us total, '
    '~${(result.classLookupUs / iterations).toStringAsFixed(3)} us/op',
  );
  print('\n수치는 실행 환경에 따라 달라지므로 상대 비교용으로만 본다.');
}
