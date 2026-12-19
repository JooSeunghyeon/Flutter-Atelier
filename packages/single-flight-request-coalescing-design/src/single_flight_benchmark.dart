import 'dart:async';

import 'naive_async_cache.dart';
import 'single_flight_group.dart';
import 'swr_single_flight_cache.dart';

const int requestCount = 500;
const int keyCount = 5;
const int warmupRuns = 2;
const int measuredRuns = 5;
const int artificialLatencyMs = 5;

Future<void> main() async {
  print('=== Single-Flight 요청 병합 벤치마크 ===');
  print(
    '동시 요청: $requestCount개 / 키: $keyCount개 / '
    '워밍업: $warmupRuns회 / 측정: $measuredRuns회 (중앙값)\n',
  );
  await _runNaive();
  await _runSingleFlight();
  await _runSwr();
}

List<String> _buildKeys() {
  return List<String>.generate(requestCount, (int i) => 'k${i % keyCount}');
}

int _medianMicros(List<int> samples) {
  final List<int> sorted = List<int>.of(samples)..sort();
  return sorted[sorted.length ~/ 2];
}

Future<void> _runNaive() async {
  for (int i = 0; i < warmupRuns; i++) {
    await _measureNaive();
  }
  final List<int> micros = <int>[];
  int lastBackendCalls = 0;
  for (int i = 0; i < measuredRuns; i++) {
    final (int elapsed, int backendCalls) = await _measureNaive();
    micros.add(elapsed);
    lastBackendCalls = backendCalls;
  }
  print(
    'A NaiveAsyncCache: 중앙값 ${_medianMicros(micros)}us, '
    '백엔드 호출 $lastBackendCalls회',
  );
}

Future<(int, int)> _measureNaive() async {
  final NaiveAsyncCache<String, String> cache = NaiveAsyncCache<String, String>();
  int backendCalls = 0;
  final List<String> keys = _buildKeys();
  final Stopwatch watch = Stopwatch()..start();
  await Future.wait<String>(
    keys.map((String key) {
      return cache.getOrLoad(key, (String k) async {
        backendCalls++;
        await Future<void>.delayed(
          const Duration(milliseconds: artificialLatencyMs),
        );
        return 'v-$k';
      });
    }),
  );
  watch.stop();
  return (watch.elapsedMicroseconds, backendCalls);
}

Future<void> _runSingleFlight() async {
  for (int i = 0; i < warmupRuns; i++) {
    await _measureSingleFlight();
  }
  final List<int> micros = <int>[];
  int lastBackendCalls = 0;
  for (int i = 0; i < measuredRuns; i++) {
    final (int elapsed, int backendCalls) = await _measureSingleFlight();
    micros.add(elapsed);
    lastBackendCalls = backendCalls;
  }
  print(
    'C SingleFlightGroup: 중앙값 ${_medianMicros(micros)}us, '
    '백엔드 호출 $lastBackendCalls회',
  );
}

Future<(int, int)> _measureSingleFlight() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>();
  int backendCalls = 0;
  final List<String> keys = _buildKeys();
  final Stopwatch watch = Stopwatch()..start();
  await Future.wait<String>(
    keys.map((String key) {
      return group.run(key, (String k) async {
        backendCalls++;
        await Future<void>.delayed(
          const Duration(milliseconds: artificialLatencyMs),
        );
        return 'v-$k';
      });
    }),
  );
  watch.stop();
  return (watch.elapsedMicroseconds, backendCalls);
}

Future<void> _runSwr() async {
  for (int i = 0; i < warmupRuns; i++) {
    await _measureSwr();
  }
  final List<int> micros = <int>[];
  int lastBackendCalls = 0;
  for (int i = 0; i < measuredRuns; i++) {
    final (int elapsed, int backendCalls) = await _measureSwr();
    micros.add(elapsed);
    lastBackendCalls = backendCalls;
  }
  print(
    'E SwrSingleFlightCache (cold burst): 중앙값 ${_medianMicros(micros)}us, '
    '백엔드 호출 $lastBackendCalls회',
  );
}

Future<(int, int)> _measureSwr() async {
  int clock = 0;
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 10 * 1000,
        staleMs: 10 * 1000,
      );
  int backendCalls = 0;
  final List<String> keys = _buildKeys();
  final Stopwatch watch = Stopwatch()..start();
  await Future.wait<String>(
    keys.map((String key) {
      return cache.getOrLoad(key, (String k) async {
        backendCalls++;
        await Future<void>.delayed(
          const Duration(milliseconds: artificialLatencyMs),
        );
        return 'v-$k';
      });
    }),
  );
  watch.stop();
  return (watch.elapsedMicroseconds, backendCalls);
}
