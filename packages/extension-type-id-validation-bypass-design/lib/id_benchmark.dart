import 'class_wrapper_ids.dart';
import 'validated_extension_type_ids.dart';

/// Deterministic micro-benchmark: build N ids and look them up in a Map.
///
/// Timing is environment-dependent; callers print numbers. Tests must not
/// assert durations.
class IdBenchmarkResult {
  const IdBenchmarkResult({
    required this.iterations,
    required this.validatedBuildUs,
    required this.validatedLookupUs,
    required this.classBuildUs,
    required this.classLookupUs,
  });

  final int iterations;
  final int validatedBuildUs;
  final int validatedLookupUs;
  final int classBuildUs;
  final int classLookupUs;
}

IdBenchmarkResult runIdMapBenchmark({int iterations = 200000}) {
  _warmup(iterations: 1000);
  final int validatedBuildUs = _measureValidatedBuild(iterations);
  final int validatedLookupUs = _measureValidatedLookup(iterations);
  final int classBuildUs = _measureClassBuild(iterations);
  final int classLookupUs = _measureClassLookup(iterations);
  return IdBenchmarkResult(
    iterations: iterations,
    validatedBuildUs: validatedBuildUs,
    validatedLookupUs: validatedLookupUs,
    classBuildUs: classBuildUs,
    classLookupUs: classLookupUs,
  );
}

void _warmup({required int iterations}) {
  _measureValidatedBuild(iterations);
  _measureValidatedLookup(iterations);
  _measureClassBuild(iterations);
  _measureClassLookup(iterations);
}

int _measureValidatedBuild(int iterations) {
  final Stopwatch watch = Stopwatch()..start();
  for (int i = 1; i <= iterations; i++) {
    ValidatedUserId.parse(i);
  }
  watch.stop();
  return watch.elapsedMicroseconds;
}

int _measureValidatedLookup(int iterations) {
  final Map<ValidatedUserId, int> map = <ValidatedUserId, int>{};
  for (int i = 1; i <= iterations; i++) {
    map[ValidatedUserId.parse(i)] = i;
  }
  final Stopwatch watch = Stopwatch()..start();
  int sum = 0;
  for (int i = 1; i <= iterations; i++) {
    sum += map[ValidatedUserId.parse(i)]!;
  }
  watch.stop();
  if (sum < 0) {
    throw StateError('unreachable');
  }
  return watch.elapsedMicroseconds;
}

int _measureClassBuild(int iterations) {
  final Stopwatch watch = Stopwatch()..start();
  for (int i = 1; i <= iterations; i++) {
    ClassUserId.parse(i);
  }
  watch.stop();
  return watch.elapsedMicroseconds;
}

int _measureClassLookup(int iterations) {
  final Map<ClassUserId, int> map = <ClassUserId, int>{};
  for (int i = 1; i <= iterations; i++) {
    map[ClassUserId.parse(i)] = i;
  }
  final Stopwatch watch = Stopwatch()..start();
  int sum = 0;
  for (int i = 1; i <= iterations; i++) {
    sum += map[ClassUserId.parse(i)]!;
  }
  watch.stop();
  if (sum < 0) {
    throw StateError('unreachable');
  }
  return watch.elapsedMicroseconds;
}
