import 'deep_equality.dart';
import 'frozen_filter.dart';
import 'joined_key.dart';

const int sampleCount = 10000;
const int warmupRuns = 3;
const int measuredRuns = 7;

void main() {
  final List<List<String>> tagBatches = _buildTagBatches(sampleCount);
  print('=== 컬렉션 필드 동등성 벤치마크 ===');
  print('샘플: $sampleCount개 (같은 이름, 서로 다른 List 인스턴스, 고정 중복 패턴)');
  print('워밍업: $warmupRuns회 / 측정: $measuredRuns회 (중앙값)\n');
  _runJoined(tagBatches);
  _runOrdered(tagBatches);
  _runUnordered(tagBatches);
  _runFrozen(tagBatches);
}

/// Fixed pattern over 5 content shapes so Set sizes differ by design.
List<List<String>> _buildTagBatches(int count) {
  final List<List<String>> batches = <List<String>>[];
  for (int i = 0; i < count; i++) {
    final int pattern = i % 5;
    if (pattern == 0) {
      batches.add(<String>['a', 'b']);
    } else if (pattern == 1) {
      batches.add(<String>['b', 'a']);
    } else if (pattern == 2) {
      batches.add(<String>['a', 'a']);
    } else if (pattern == 3) {
      batches.add(<String>['a']);
    } else {
      batches.add(<String>['a,b']);
    }
  }
  return batches;
}

int _medianMicros(List<int> samples) {
  final List<int> sorted = List<int>.of(samples)..sort();
  return sorted[sorted.length ~/ 2];
}

void _runJoined(List<List<String>> tagBatches) {
  for (int i = 0; i < warmupRuns; i++) {
    _measureJoined(tagBatches);
  }
  final List<int> micros = <int>[];
  int lastSize = 0;
  for (int i = 0; i < measuredRuns; i++) {
    final (int elapsed, int size) = _measureJoined(tagBatches);
    micros.add(elapsed);
    lastSize = size;
  }
  print('C JoinedKeyFilter: 중앙값 ${_medianMicros(micros)}us, Set 크기 $lastSize');
}

(int, int) _measureJoined(List<List<String>> tagBatches) {
  final Stopwatch watch = Stopwatch()..start();
  final Set<JoinedKeyFilter> set = <JoinedKeyFilter>{};
  for (final List<String> tags in tagBatches) {
    set.add(JoinedKeyFilter('f', tags));
  }
  watch.stop();
  return (watch.elapsedMicroseconds, set.length);
}

void _runOrdered(List<List<String>> tagBatches) {
  for (int i = 0; i < warmupRuns; i++) {
    _measureOrdered(tagBatches);
  }
  final List<int> micros = <int>[];
  int lastSize = 0;
  for (int i = 0; i < measuredRuns; i++) {
    final (int elapsed, int size) = _measureOrdered(tagBatches);
    micros.add(elapsed);
    lastSize = size;
  }
  print(
    'D OrderedDeepFilter: 중앙값 ${_medianMicros(micros)}us, Set 크기 $lastSize',
  );
}

(int, int) _measureOrdered(List<List<String>> tagBatches) {
  final Stopwatch watch = Stopwatch()..start();
  final Set<OrderedDeepFilter> set = <OrderedDeepFilter>{};
  for (final List<String> tags in tagBatches) {
    set.add(OrderedDeepFilter('f', tags));
  }
  watch.stop();
  return (watch.elapsedMicroseconds, set.length);
}

void _runUnordered(List<List<String>> tagBatches) {
  for (int i = 0; i < warmupRuns; i++) {
    _measureUnordered(tagBatches);
  }
  final List<int> micros = <int>[];
  int lastSize = 0;
  for (int i = 0; i < measuredRuns; i++) {
    final (int elapsed, int size) = _measureUnordered(tagBatches);
    micros.add(elapsed);
    lastSize = size;
  }
  print(
    'D UnorderedDeepFilter: 중앙값 ${_medianMicros(micros)}us, Set 크기 $lastSize',
  );
}

(int, int) _measureUnordered(List<List<String>> tagBatches) {
  final Stopwatch watch = Stopwatch()..start();
  final Set<UnorderedDeepFilter> set = <UnorderedDeepFilter>{};
  for (final List<String> tags in tagBatches) {
    set.add(UnorderedDeepFilter('f', tags));
  }
  watch.stop();
  return (watch.elapsedMicroseconds, set.length);
}

void _runFrozen(List<List<String>> tagBatches) {
  for (int i = 0; i < warmupRuns; i++) {
    _measureFrozen(tagBatches);
  }
  final List<int> micros = <int>[];
  int lastSize = 0;
  for (int i = 0; i < measuredRuns; i++) {
    final (int elapsed, int size) = _measureFrozen(tagBatches);
    micros.add(elapsed);
    lastSize = size;
  }
  print('E FrozenFilter: 중앙값 ${_medianMicros(micros)}us, Set 크기 $lastSize');
}

(int, int) _measureFrozen(List<List<String>> tagBatches) {
  final Stopwatch watch = Stopwatch()..start();
  final Set<FrozenFilter> set = <FrozenFilter>{};
  for (final List<String> tags in tagBatches) {
    set.add(FrozenFilter('f', tags));
  }
  watch.stop();
  return (watch.elapsedMicroseconds, set.length);
}
