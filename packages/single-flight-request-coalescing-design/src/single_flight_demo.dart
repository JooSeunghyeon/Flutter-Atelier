import 'dart:async';

import 'isolated_timeout_single_flight.dart';
import 'naive_async_cache.dart';
import 'poisoned_inflight_cache.dart';
import 'single_flight_group.dart';
import 'swr_single_flight_cache.dart';

Future<void> main() async {
  print('=== 재현 A: Naive async cache stampede ===\n');
  await demonstrateNaiveStampede();

  print('\n=== 재현 B: Poisoned in-flight map ===\n');
  await demonstratePoisonedInflight();

  print('\n=== 설계 C: Single-Flight group ===\n');
  await demonstrateSingleFlight();

  print('\n=== 설계 D: Per-caller timeout isolation ===\n');
  await demonstrateIsolatedTimeout();

  print('\n=== 설계 E: SWR + Single-Flight ===\n');
  await demonstrateSwr();
}

Future<void> demonstrateNaiveStampede() async {
  final NaiveAsyncCache<String, String> cache = NaiveAsyncCache<String, String>();
  int backendCalls = 0;
  final Completer<void> gate = Completer<void>();
  final List<Future<String>> requests = List<Future<String>>.generate(5, (
    int _,
  ) {
    return cache.getOrLoad('user', (String key) async {
      backendCalls++;
      await gate.future;
      return 'v-$key';
    });
  });
  await Future<void>.delayed(Duration.zero);
  final int stampedeCalls = backendCalls;
  gate.complete();
  await Future.wait<String>(requests);
  print('동시 cold-miss 5회 → 백엔드 호출: $stampedeCalls회 (스탬피드)');
}

Future<void> demonstratePoisonedInflight() async {
  final PoisonedInflightCache<String, String> cache =
      PoisonedInflightCache<String, String>();
  try {
    await cache.getOrLoad('k', (String _) async {
      throw StateError('boom');
    });
  } catch (_) {}
  Object? secondError;
  try {
    await cache.getOrLoad('k', (String _) async => 'never');
  } catch (error) {
    secondError = error;
  }
  print(
    '비동기 실패 후 inFlight 잔류: ${cache.containsInFlight('k')}, '
    '재호출 동일 에러: ${secondError is StateError}',
  );
  Object? syncError;
  try {
    cache.getOrLoad('sync', (String _) {
      throw FormatException('sync-throw');
    });
  } catch (error) {
    syncError = error;
  }
  print(
    '동기 throw는 Future 파이프라인 우회: ${syncError is FormatException}, '
    'inFlight 미등록: ${!cache.containsInFlight('sync')}',
  );
}

Future<void> demonstrateSingleFlight() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>();
  int backendCalls = 0;
  final Completer<String> gate = Completer<String>();
  final List<Future<String>> requests = List<Future<String>>.generate(8, (
    int _,
  ) {
    return group.run('k', (String key) => gate.future.then((String v) {
      backendCalls++;
      return '$v-$key';
    }));
  });
  await Future<void>.delayed(Duration.zero);
  gate.complete('ok');
  await Future.wait<String>(requests);
  print(
    '동시 8회 → 리더/병합/백엔드: ${group.leaderCalls}/${group.coalescedCalls}/$backendCalls',
  );
  int otherCalls = 0;
  await Future.wait<String>(<Future<String>>[
    group.run('a', (String key) async {
      otherCalls++;
      return key;
    }),
    group.run('b', (String key) async {
      otherCalls++;
      return key;
    }),
  ]);
  print('서로 다른 키 2개는 동시 진행: 백엔드 $otherCalls회');
}

Future<void> demonstrateIsolatedTimeout() async {
  final IsolatedTimeoutSingleFlight<String, String> group =
      IsolatedTimeoutSingleFlight<String, String>();
  final Completer<String> gate = Completer<String>();
  Object? shortError;
  String? longValue;
  final Future<void> shortWait = group
      .run(
        'k',
        (String _) => gate.future,
        timeout: const Duration(milliseconds: 20),
      )
      .then<void>((String _) {}, onError: (Object error, StackTrace _) {
        shortError = error;
      });
  final Future<void> longWait = group
      .run(
        'k',
        (String _) => gate.future,
        timeout: const Duration(milliseconds: 200),
      )
      .then<void>((String value) {
        longValue = value;
      });
  await Future<void>.delayed(const Duration(milliseconds: 40));
  gate.complete('shared');
  await Future.wait<void>(<Future<void>>[shortWait, longWait]);
  print(
    '짧은 타임아웃은 TimeoutException, 긴 호출은 결과 수신: '
    '${shortError is TimeoutException} / $longValue',
  );
}

Future<void> demonstrateSwr() async {
  int clock = 0;
  int backendCalls = 0;
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 100,
        staleMs: 100,
      );
  final String cold = await cache.getOrLoad('k', (String key) async {
    backendCalls++;
    return 'v1';
  });
  clock = 50;
  final String fresh = await cache.getOrLoad('k', (String key) async {
    backendCalls++;
    return 'v2';
  });
  final int callsAfterFresh = backendCalls;
  clock = 150;
  final String stale = await cache.getOrLoad('k', (String key) async {
    backendCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    return 'v3';
  });
  await Future<void>.delayed(const Duration(milliseconds: 30));
  print(
    'cold=$cold, fresh-hit=$fresh(호출유지=$callsAfterFresh), '
    'stale-즉시=$stale → 백그라운드 후 peek=${cache.peek('k')} (총호출=$backendCalls)',
  );
}
