import 'dart:async';
import 'dart:io';

import '../src/isolated_timeout_single_flight.dart';
import '../src/naive_async_cache.dart';
import '../src/poisoned_inflight_cache.dart';
import '../src/single_flight_group.dart';
import '../src/swr_single_flight_cache.dart';

Future<void> main() async {
  final List<(String, Future<void> Function())> tests =
      <(String, Future<void> Function())>[
        ('testNaiveStampedeEqualsN', testNaiveStampedeEqualsN),
        ('testNaiveHitSkipsLoader', testNaiveHitSkipsLoader),
        ('testNaiveDifferentKeysIndependent', testNaiveDifferentKeysIndependent),
        (
          'testPoisonedKeepsFailedFutureForever',
          testPoisonedKeepsFailedFutureForever,
        ),
        (
          'testPoisonedSubsequentCallReturnsSameError',
          testPoisonedSubsequentCallReturnsSameError,
        ),
        (
          'testPoisonedSyncThrowBypassesPipeline',
          testPoisonedSyncThrowBypassesPipeline,
        ),
        (
          'testPoisonedSuccessRemovesInFlight',
          testPoisonedSuccessRemovesInFlight,
        ),
        ('testSingleFlightCoalescesSameKey', testSingleFlightCoalescesSameKey),
        (
          'testSingleFlightIsolatesDifferentKeys',
          testSingleFlightIsolatesDifferentKeys,
        ),
        (
          'testSingleFlightRetryAfterFailure',
          testSingleFlightRetryAfterFailure,
        ),
        (
          'testSingleFlightSyncThrowCleansInFlight',
          testSingleFlightSyncThrowCleansInFlight,
        ),
        (
          'testSingleFlightSuccessOnlyCache',
          testSingleFlightSuccessOnlyCache,
        ),
        (
          'testSingleFlightSuccessCacheNeverStoresFailure',
          testSingleFlightSuccessCacheNeverStoresFailure,
        ),
        (
          'testSingleFlightSequentialRefetchWhenUncached',
          testSingleFlightSequentialRefetchWhenUncached,
        ),
        (
          'testSingleFlightMetricsLeaderAndCoalesced',
          testSingleFlightMetricsLeaderAndCoalesced,
        ),
        (
          'testSingleFlightInFlightCountDuringLoad',
          testSingleFlightInFlightCountDuringLoad,
        ),
        (
          'testTimeoutAFailsBSucceeds',
          testTimeoutAFailsBSucceeds,
        ),
        (
          'testTimeoutLateSharedFailureZeroUnhandled',
          testTimeoutLateSharedFailureZeroUnhandled,
        ),
        (
          'testTimeoutOnAllAbandonedWhenAllTimeOut',
          testTimeoutOnAllAbandonedWhenAllTimeOut,
        ),
        (
          'testTimeoutOnAllAbandonedNotWhenOneSucceeds',
          testTimeoutOnAllAbandonedNotWhenOneSucceeds,
        ),
        (
          'testTimeoutNullWaitsForShared',
          testTimeoutNullWaitsForShared,
        ),
        (
          'testTimeoutCoalescesLeaders',
          testTimeoutCoalescesLeaders,
        ),
        ('testSwrFreshReturnsCached', testSwrFreshReturnsCached),
        (
          'testSwrExactFreshBoundaryIsStale',
          testSwrExactFreshBoundaryIsStale,
        ),
        ('testSwrStaleReturnsAndRefreshes', testSwrStaleReturnsAndRefreshes),
        (
          'testSwrExactStaleBoundaryIsExpired',
          testSwrExactStaleBoundaryIsExpired,
        ),
        ('testSwrExpiredAwaitsNewLoad', testSwrExpiredAwaitsNewLoad),
        (
          'testSwrConcurrentStaleCoalescesOneRefresh',
          testSwrConcurrentStaleCoalescesOneRefresh,
        ),
        (
          'testSwrBackgroundFailurePreservesStale',
          testSwrBackgroundFailurePreservesStale,
        ),
        (
          'testSwrBackgroundFailureZeroUnhandled',
          testSwrBackgroundFailureZeroUnhandled,
        ),
        (
          'testSwrInvalidFreshMsThrows',
          testSwrInvalidFreshMsThrows,
        ),
        (
          'testSwrInvalidStaleMsThrows',
          testSwrInvalidStaleMsThrows,
        ),
        ('testSwrInvalidateForcesReload', testSwrInvalidateForcesReload),
        (
          'testSwrColdMissCachesOnSuccess',
          testSwrColdMissCachesOnSuccess,
        ),
        (
          'testSwrExpiredLoadFailureDoesNotCache',
          testSwrExpiredLoadFailureDoesNotCache,
        ),
        (
          'testSwrZeroFreshAlwaysStaleOrExpired',
          testSwrZeroFreshAlwaysStaleOrExpired,
        ),
        (
          'testSwrZeroStaleSkipsStaleWindow',
          testSwrZeroStaleSkipsStaleWindow,
        ),
        (
          'testSwrInFlightCountDuringRefresh',
          testSwrInFlightCountDuringRefresh,
        ),
        (
          'testSingleFlightFutureSyncCapturesSyncThrow',
          testSingleFlightFutureSyncCapturesSyncThrow,
        ),
        (
          'testPoisonedDoesNotCoalesceAfterSyncThrow',
          testPoisonedDoesNotCoalesceAfterSyncThrow,
        ),
        (
          'testNaiveInvalidateAllowsReload',
          testNaiveInvalidateAllowsReload,
        ),
        (
          'testTimeoutSharedSuccessAfterMixedWaiters',
          testTimeoutSharedSuccessAfterMixedWaiters,
        ),
        (
          'testSwrPeekReflectsBackgroundUpdate',
          testSwrPeekReflectsBackgroundUpdate,
        ),
        (
          'testSingleFlightClearResetsMetrics',
          testSingleFlightClearResetsMetrics,
        ),
      ];

  int passed = 0;
  int failed = 0;

  for (final (String, Future<void> Function()) test in tests) {
    try {
      await test.$2();
      passed++;
      print('✓ ${test.$1}');
    } catch (e, stack) {
      failed++;
      print('✗ ${test.$1}: $e');
      print('  $stack');
    }
  }

  print('');
  print('전체: ${tests.length}개 / 통과: $passed개 / 실패: $failed개');

  if (failed > 0) {
    exit(1);
  }
}

void _assert(bool condition, String message) {
  if (!condition) {
    throw AssertionError(message);
  }
}

Future<void> _pump() => Future<void>.delayed(Duration.zero);

Future<void> testNaiveStampedeEqualsN() async {
  final NaiveAsyncCache<String, int> cache = NaiveAsyncCache<String, int>();
  int backendCalls = 0;
  final Completer<void> gate = Completer<void>();
  const int n = 10;
  final List<Future<int>> requests = List<Future<int>>.generate(n, (int _) {
    return cache.getOrLoad('k', (String key) async {
      backendCalls++;
      await gate.future;
      return 1;
    });
  });
  await _pump();
  _assert(backendCalls == n, 'stampede should call loader N=$n times, got $backendCalls');
  gate.complete();
  await Future.wait<int>(requests);
}

Future<void> testNaiveHitSkipsLoader() async {
  final NaiveAsyncCache<String, String> cache = NaiveAsyncCache<String, String>();
  int backendCalls = 0;
  await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'a';
  });
  final String second = await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'b';
  });
  _assert(second == 'a', 'cached value expected');
  _assert(backendCalls == 1, 'hit should skip loader');
}

Future<void> testNaiveDifferentKeysIndependent() async {
  final NaiveAsyncCache<String, String> cache = NaiveAsyncCache<String, String>();
  int backendCalls = 0;
  await Future.wait<String>(<Future<String>>[
    cache.getOrLoad('a', (String key) async {
      backendCalls++;
      return key;
    }),
    cache.getOrLoad('b', (String key) async {
      backendCalls++;
      return key;
    }),
  ]);
  _assert(backendCalls == 2, 'different keys should each load');
}

Future<void> testPoisonedKeepsFailedFutureForever() async {
  final PoisonedInflightCache<String, String> cache =
      PoisonedInflightCache<String, String>();
  try {
    await cache.getOrLoad('k', (String _) async {
      throw StateError('fail');
    });
  } catch (_) {}
  await _pump();
  _assert(cache.containsInFlight('k'), 'failed future must remain in map');
  _assert(cache.inFlightCount == 1, 'inFlightCount should stay 1');
}

Future<void> testPoisonedSubsequentCallReturnsSameError() async {
  final PoisonedInflightCache<String, String> cache =
      PoisonedInflightCache<String, String>();
  final StateError firstError = StateError('poison');
  try {
    await cache.getOrLoad('k', (String _) async {
      throw firstError;
    });
  } catch (_) {}
  int loaderCalls = 0;
  Object? second;
  try {
    await cache.getOrLoad('k', (String _) async {
      loaderCalls++;
      return 'nope';
    });
  } catch (error) {
    second = error;
  }
  _assert(identical(second, firstError), 'must reuse poisoned error');
  _assert(loaderCalls == 0, 'loader must not run again');
}

Future<void> testPoisonedSyncThrowBypassesPipeline() async {
  final PoisonedInflightCache<String, String> cache =
      PoisonedInflightCache<String, String>();
  Object? caught;
  try {
    cache.getOrLoad('k', (String _) {
      throw FormatException('sync');
    });
  } catch (error) {
    caught = error;
  }
  _assert(caught is FormatException, 'sync throw should escape immediately');
  _assert(!cache.containsInFlight('k'), 'sync throw must not register inFlight');
}

Future<void> testPoisonedSuccessRemovesInFlight() async {
  final PoisonedInflightCache<String, String> cache =
      PoisonedInflightCache<String, String>();
  final String value = await cache.getOrLoad('k', (String _) async => 'ok');
  await _pump();
  _assert(value == 'ok', 'success value');
  _assert(!cache.containsInFlight('k'), 'success should remove inFlight via then');
}

Future<void> testSingleFlightCoalescesSameKey() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>();
  int backendCalls = 0;
  final Completer<String> gate = Completer<String>();
  final List<Future<String>> requests = List<Future<String>>.generate(12, (
    int _,
  ) {
    return group.run('k', (String _) {
      backendCalls++;
      return gate.future;
    });
  });
  await _pump();
  _assert(backendCalls == 1, 'only one loader');
  _assert(group.leaderCalls == 1, 'one leader');
  _assert(group.coalescedCalls == 11, 'eleven coalesced');
  gate.complete('v');
  final List<String> values = await Future.wait<String>(requests);
  _assert(values.every((String v) => v == 'v'), 'all share result');
}

Future<void> testSingleFlightIsolatesDifferentKeys() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>();
  int backendCalls = 0;
  final Completer<void> gate = Completer<void>();
  final Future<String> a = group.run('a', (String key) async {
    backendCalls++;
    await gate.future;
    return key;
  });
  final Future<String> b = group.run('b', (String key) async {
    backendCalls++;
    await gate.future;
    return key;
  });
  await _pump();
  _assert(backendCalls == 2, 'different keys run concurrently');
  _assert(group.inFlightCount == 2, 'two in flight');
  gate.complete();
  _assert(await a == 'a' && await b == 'b', 'key isolation');
}

Future<void> testSingleFlightRetryAfterFailure() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>();
  try {
    await group.run('k', (String _) async {
      throw StateError('temp');
    });
  } catch (_) {}
  await _pump();
  _assert(group.inFlightCount == 0, 'failure must clean inFlight');
  final String value = await group.run('k', (String _) async => 'recovered');
  _assert(value == 'recovered', 'retry after failure');
  _assert(group.leaderCalls == 2, 'second attempt is a new leader');
}

Future<void> testSingleFlightSyncThrowCleansInFlight() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>();
  Object? error;
  try {
    await group.run('k', (String _) {
      throw ArgumentError('sync');
    });
  } catch (e) {
    error = e;
  }
  await _pump();
  _assert(error is ArgumentError, 'sync throw becomes async error');
  _assert(group.inFlightCount == 0, 'whenComplete cleans sync failure');
}

Future<void> testSingleFlightSuccessOnlyCache() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>(cacheSuccessfulResults: true);
  int backendCalls = 0;
  await group.run('k', (String _) async {
    backendCalls++;
    return 'cached';
  });
  final String second = await group.run('k', (String _) async {
    backendCalls++;
    return 'new';
  });
  _assert(second == 'cached', 'success cache hit');
  _assert(backendCalls == 1, 'cached success skips loader');
  _assert(group.containsCached('k'), 'key marked cached');
}

Future<void> testSingleFlightSuccessCacheNeverStoresFailure() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>(cacheSuccessfulResults: true);
  try {
    await group.run('k', (String _) async {
      throw StateError('no-cache');
    });
  } catch (_) {}
  _assert(!group.containsCached('k'), 'failures must not be cached');
  final String value = await group.run('k', (String _) async => 'ok');
  _assert(value == 'ok', 'retry works after uncached failure');
}

Future<void> testSingleFlightSequentialRefetchWhenUncached() async {
  final SingleFlightGroup<String, int> group = SingleFlightGroup<String, int>();
  int backendCalls = 0;
  await group.run('k', (String _) async {
    backendCalls++;
    return 1;
  });
  await group.run('k', (String _) async {
    backendCalls++;
    return 2;
  });
  _assert(backendCalls == 2, 'uncached mode refetches sequentially');
}

Future<void> testSingleFlightMetricsLeaderAndCoalesced() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>();
  final Completer<String> gate = Completer<String>();
  final List<Future<String>> batch = List<Future<String>>.generate(5, (int _) {
    return group.run('x', (String _) => gate.future);
  });
  await _pump();
  _assert(group.leaderCalls == 1, 'leaderCalls');
  _assert(group.coalescedCalls == 4, 'coalescedCalls');
  gate.complete('x');
  await Future.wait<String>(batch);
}

Future<void> testSingleFlightInFlightCountDuringLoad() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>();
  final Completer<String> gate = Completer<String>();
  final Future<String> pending = group.run('k', (String _) => gate.future);
  await _pump();
  _assert(group.inFlightCount == 1, 'in flight during load');
  gate.complete('done');
  await pending;
  await _pump();
  _assert(group.inFlightCount == 0, 'cleared after complete');
}

Future<void> testTimeoutAFailsBSucceeds() async {
  final IsolatedTimeoutSingleFlight<String, String> group =
      IsolatedTimeoutSingleFlight<String, String>();
  final Completer<String> gate = Completer<String>();
  Object? shortError;
  String? longValue;
  final Future<void> shortWait = group
      .run(
        'k',
        (String _) => gate.future,
        timeout: const Duration(milliseconds: 15),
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
  gate.complete('shared-value');
  await Future.wait<void>(<Future<void>>[shortWait, longWait]);
  _assert(shortError is TimeoutException, 'A times out');
  _assert(longValue == 'shared-value', 'B still receives shared result');
}

Future<void> testTimeoutLateSharedFailureZeroUnhandled() async {
  final List<Object> unhandled = <Object>[];
  await runZonedGuarded(() async {
    final IsolatedTimeoutSingleFlight<String, String> group =
        IsolatedTimeoutSingleFlight<String, String>();
    final Completer<String> gate = Completer<String>();
    final Future<void> a = group
        .run(
          'k',
          (String _) => gate.future,
          timeout: const Duration(milliseconds: 10),
        )
        .then<void>((String _) {}, onError: (Object _, StackTrace __) {});
    final Future<void> b = group
        .run(
          'k',
          (String _) => gate.future,
          timeout: const Duration(milliseconds: 10),
        )
        .then<void>((String _) {}, onError: (Object _, StackTrace __) {});
    await Future.wait<void>(<Future<void>>[a, b]);
    gate.completeError(StateError('late-fail'));
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }, (Object error, StackTrace stack) {
    unhandled.add(error);
  });
  _assert(unhandled.isEmpty, 'late shared failure must not leak: $unhandled');
}

Future<void> testTimeoutOnAllAbandonedWhenAllTimeOut() async {
  int abandoned = 0;
  final IsolatedTimeoutSingleFlight<String, String> group =
      IsolatedTimeoutSingleFlight<String, String>();
  final Completer<String> gate = Completer<String>();
  final Future<void> a = group
      .run(
        'k',
        (String _) => gate.future,
        timeout: const Duration(milliseconds: 10),
        onAllAbandoned: () {
          abandoned++;
        },
      )
      .then<void>((String _) {}, onError: (Object _, StackTrace __) {});
  final Future<void> b = group
      .run(
        'k',
        (String _) => gate.future,
        timeout: const Duration(milliseconds: 10),
        onAllAbandoned: () {
          abandoned++;
        },
      )
      .then<void>((String _) {}, onError: (Object _, StackTrace __) {});
  await Future.wait<void>(<Future<void>>[a, b]);
  await _pump();
  _assert(abandoned >= 1, 'onAllAbandoned must fire when all time out');
  gate.completeError(StateError('unused'));
  await Future<void>.delayed(const Duration(milliseconds: 10));
}

Future<void> testTimeoutOnAllAbandonedNotWhenOneSucceeds() async {
  int abandoned = 0;
  final IsolatedTimeoutSingleFlight<String, String> group =
      IsolatedTimeoutSingleFlight<String, String>();
  final Completer<String> gate = Completer<String>();
  final Future<void> shortWait = group
      .run(
        'k',
        (String _) => gate.future,
        timeout: const Duration(milliseconds: 10),
        onAllAbandoned: () {
          abandoned++;
        },
      )
      .then<void>((String _) {}, onError: (Object _, StackTrace __) {});
  final Future<void> longWait = group
      .run(
        'k',
        (String _) => gate.future,
        timeout: const Duration(milliseconds: 200),
        onAllAbandoned: () {
          abandoned++;
        },
      )
      .then<void>((String _) {});
  await Future<void>.delayed(const Duration(milliseconds: 30));
  gate.complete('ok');
  await Future.wait<void>(<Future<void>>[shortWait, longWait]);
  await _pump();
  _assert(abandoned == 0, 'must not fire when a waiter succeeds');
}

Future<void> testTimeoutNullWaitsForShared() async {
  final IsolatedTimeoutSingleFlight<String, String> group =
      IsolatedTimeoutSingleFlight<String, String>();
  final Completer<String> gate = Completer<String>();
  final Future<String> pending = group.run('k', (String _) => gate.future);
  gate.complete('done');
  _assert(await pending == 'done', 'null timeout waits for shared');
}

Future<void> testTimeoutCoalescesLeaders() async {
  final IsolatedTimeoutSingleFlight<String, String> group =
      IsolatedTimeoutSingleFlight<String, String>();
  final Completer<String> gate = Completer<String>();
  final List<Future<String>> batch = List<Future<String>>.generate(4, (int _) {
    return group.run('k', (String _) => gate.future);
  });
  await _pump();
  _assert(group.leaderCalls == 1, 'one shared leader');
  _assert(group.coalescedCalls == 3, 'three coalesced');
  gate.complete('v');
  await Future.wait<String>(batch);
}

Future<void> testSwrFreshReturnsCached() async {
  int clock = 0;
  int backendCalls = 0;
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 100,
        staleMs: 50,
      );
  await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'v1';
  });
  clock = 99;
  final String hit = await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'v2';
  });
  _assert(hit == 'v1', 'fresh hit returns cached');
  _assert(backendCalls == 1, 'fresh has zero extra backend calls');
}

Future<void> testSwrExactFreshBoundaryIsStale() async {
  int clock = 0;
  int backendCalls = 0;
  final Completer<String> refresh = Completer<String>();
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 100,
        staleMs: 50,
      );
  await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'v1';
  });
  clock = 100;
  final String stale = await cache.getOrLoad('k', (String _) {
    backendCalls++;
    return refresh.future;
  });
  _assert(stale == 'v1', 'age==freshMs is stale, returns immediately');
  _assert(backendCalls == 2, 'stale triggers background refresh');
  refresh.complete('v2');
  await Future<void>.delayed(const Duration(milliseconds: 10));
  _assert(cache.peek('k') == 'v2', 'background refresh updates value');
}

Future<void> testSwrStaleReturnsAndRefreshes() async {
  int clock = 0;
  int backendCalls = 0;
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 10,
        staleMs: 20,
      );
  await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'old';
  });
  clock = 15;
  final String immediate = await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return 'new';
  });
  _assert(immediate == 'old', 'stale returns old immediately');
  await Future<void>.delayed(const Duration(milliseconds: 40));
  _assert(cache.peek('k') == 'new', 'refresh replaces value');
  _assert(backendCalls == 2, 'one background refresh');
}

Future<void> testSwrExactStaleBoundaryIsExpired() async {
  int clock = 0;
  int backendCalls = 0;
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 100,
        staleMs: 50,
      );
  await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'v1';
  });
  clock = 150;
  final String value = await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'v2';
  });
  _assert(value == 'v2', 'age==fresh+stale is expired and awaits load');
  _assert(backendCalls == 2, 'expired awaits new load');
}

Future<void> testSwrExpiredAwaitsNewLoad() async {
  int clock = 0;
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 5,
        staleMs: 5,
      );
  await cache.getOrLoad('k', (String _) async => 'old');
  clock = 100;
  final String value = await cache.getOrLoad('k', (String _) async => 'fresh');
  _assert(value == 'fresh', 'expired awaits and returns new value');
}

Future<void> testSwrConcurrentStaleCoalescesOneRefresh() async {
  int clock = 0;
  int backendCalls = 0;
  final Completer<String> gate = Completer<String>();
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 10,
        staleMs: 100,
      );
  await cache.getOrLoad('k', (String _) async => 'seed');
  clock = 50;
  final List<Future<String>> hits = List<Future<String>>.generate(8, (int _) {
    return cache.getOrLoad('k', (String _) {
      backendCalls++;
      return gate.future;
    });
  });
  await _pump();
  _assert(backendCalls == 1, 'concurrent stale hits coalesce to 1 refresh');
  _assert(
    (await Future.wait<String>(hits)).every((String v) => v == 'seed'),
    'all stale hits return seed immediately',
  );
  gate.complete('refreshed');
  await Future<void>.delayed(const Duration(milliseconds: 10));
  _assert(cache.peek('k') == 'refreshed', 'single refresh updates cache');
}

Future<void> testSwrBackgroundFailurePreservesStale() async {
  int clock = 0;
  Object? reported;
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 10,
        staleMs: 100,
        onBackgroundError: (Object error, StackTrace stack) {
          reported = error;
        },
      );
  await cache.getOrLoad('k', (String _) async => 'stale-value');
  clock = 50;
  final String immediate = await cache.getOrLoad('k', (String _) async {
    throw StateError('refresh-fail');
  });
  await Future<void>.delayed(const Duration(milliseconds: 20));
  _assert(immediate == 'stale-value', 'stale returned immediately');
  _assert(cache.peek('k') == 'stale-value', 'failure preserves stale');
  _assert(reported is StateError, 'onBackgroundError invoked');
}

Future<void> testSwrBackgroundFailureZeroUnhandled() async {
  final List<Object> unhandled = <Object>[];
  await runZonedGuarded(() async {
    int clock = 0;
    final SwrSingleFlightCache<String, String> cache =
        SwrSingleFlightCache<String, String>(
          nowMs: () => clock,
          freshMs: 10,
          staleMs: 100,
          onBackgroundError: (Object _, StackTrace __) {},
        );
    await cache.getOrLoad('k', (String _) async => 'seed');
    clock = 50;
    await cache.getOrLoad('k', (String _) async {
      throw StateError('bg');
    });
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }, (Object error, StackTrace stack) {
    unhandled.add(error);
  });
  _assert(unhandled.isEmpty, 'background failure must not leak: $unhandled');
}

Future<void> testSwrInvalidFreshMsThrows() async {
  Object? error;
  try {
    SwrSingleFlightCache<String, String>(
      nowMs: () => 0,
      freshMs: -1,
      staleMs: 0,
    );
  } catch (e) {
    error = e;
  }
  _assert(error is ArgumentError, 'negative freshMs throws ArgumentError');
}

Future<void> testSwrInvalidStaleMsThrows() async {
  Object? error;
  try {
    SwrSingleFlightCache<String, String>(
      nowMs: () => 0,
      freshMs: 0,
      staleMs: -5,
    );
  } catch (e) {
    error = e;
  }
  _assert(error is ArgumentError, 'negative staleMs throws ArgumentError');
}

Future<void> testSwrInvalidateForcesReload() async {
  int clock = 0;
  int backendCalls = 0;
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 1000,
        staleMs: 1000,
      );
  await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'a';
  });
  cache.invalidate('k');
  final String value = await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'b';
  });
  _assert(value == 'b', 'invalidate forces reload');
  _assert(backendCalls == 2, 'loader runs again after invalidate');
}

Future<void> testSwrColdMissCachesOnSuccess() async {
  final SwrSingleFlightCache<String, int> cache =
      SwrSingleFlightCache<String, int>(
        nowMs: () => 0,
        freshMs: 10,
        staleMs: 10,
      );
  final int value = await cache.getOrLoad('k', (String _) async => 7);
  _assert(value == 7, 'cold miss returns loaded value');
  _assert(cache.containsKey('k'), 'success is cached');
  _assert(cache.peek('k') == 7, 'peek matches');
}

Future<void> testSwrExpiredLoadFailureDoesNotCache() async {
  int clock = 0;
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 1,
        staleMs: 1,
      );
  await cache.getOrLoad('k', (String _) async => 'old');
  clock = 100;
  try {
    await cache.getOrLoad('k', (String _) async {
      throw StateError('expire-fail');
    });
  } catch (_) {}
  _assert(cache.peek('k') == 'old', 'failed expired load keeps previous entry');
}

Future<void> testSwrZeroFreshAlwaysStaleOrExpired() async {
  int clock = 0;
  int backendCalls = 0;
  final Completer<String> gate = Completer<String>();
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 0,
        staleMs: 50,
      );
  await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'seed';
  });
  clock = 1;
  final String stale = await cache.getOrLoad('k', (String _) {
    backendCalls++;
    return gate.future;
  });
  _assert(stale == 'seed', 'freshMs=0 makes age>0 stale immediately');
  _assert(backendCalls == 2, 'triggers refresh');
  gate.complete('next');
  await Future<void>.delayed(const Duration(milliseconds: 10));
}

Future<void> testSwrZeroStaleSkipsStaleWindow() async {
  int clock = 0;
  int backendCalls = 0;
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 10,
        staleMs: 0,
      );
  await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'a';
  });
  clock = 10;
  final String value = await cache.getOrLoad('k', (String _) async {
    backendCalls++;
    return 'b';
  });
  _assert(value == 'b', 'staleMs=0 expires at fresh boundary');
  _assert(backendCalls == 2, 'awaits reload instead of SWR');
}

Future<void> testSwrInFlightCountDuringRefresh() async {
  int clock = 0;
  final Completer<String> gate = Completer<String>();
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 5,
        staleMs: 50,
      );
  await cache.getOrLoad('k', (String _) async => 'seed');
  clock = 20;
  final Future<String> staleHit = cache.getOrLoad('k', (String _) => gate.future);
  await _pump();
  _assert(await staleHit == 'seed', 'stale immediate');
  _assert(cache.inFlightCount == 1, 'background refresh in flight');
  gate.complete('done');
  await Future<void>.delayed(const Duration(milliseconds: 10));
  _assert(cache.inFlightCount == 0, 'cleared after refresh');
}

Future<void> testSingleFlightFutureSyncCapturesSyncThrow() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>();
  final Future<String> future = group.run('k', (String _) {
    throw StateError('captured');
  });
  Object? error;
  try {
    await future;
  } catch (e) {
    error = e;
  }
  _assert(error is StateError, 'Future.sync captures sync throw');
}

Future<void> testPoisonedDoesNotCoalesceAfterSyncThrow() async {
  final PoisonedInflightCache<String, String> cache =
      PoisonedInflightCache<String, String>();
  try {
    cache.getOrLoad('k', (String _) {
      throw StateError('sync');
    });
  } catch (_) {}
  int calls = 0;
  final String value = await cache.getOrLoad('k', (String _) async {
    calls++;
    return 'ok';
  });
  _assert(value == 'ok', 'after sync throw a new load can succeed');
  _assert(calls == 1, 'loader runs because sync throw left no inFlight');
}

Future<void> testNaiveInvalidateAllowsReload() async {
  final NaiveAsyncCache<String, String> cache = NaiveAsyncCache<String, String>();
  await cache.getOrLoad('k', (String _) async => 'a');
  cache.invalidate('k');
  final String value = await cache.getOrLoad('k', (String _) async => 'b');
  _assert(value == 'b', 'invalidate allows reload');
}

Future<void> testTimeoutSharedSuccessAfterMixedWaiters() async {
  final IsolatedTimeoutSingleFlight<String, String> group =
      IsolatedTimeoutSingleFlight<String, String>();
  final Completer<String> gate = Completer<String>();
  Object? timedOutError;
  String? noTimeoutValue;
  final Future<void> timedOutWait = group
      .run(
        'k',
        (String _) => gate.future,
        timeout: const Duration(milliseconds: 10),
      )
      .then<void>((String _) {}, onError: (Object error, StackTrace _) {
        timedOutError = error;
      });
  final Future<void> noTimeoutWait = group
      .run('k', (String _) => gate.future)
      .then<void>((String value) {
        noTimeoutValue = value;
      });
  await Future<void>.delayed(const Duration(milliseconds: 30));
  gate.complete('late');
  await Future.wait<void>(<Future<void>>[timedOutWait, noTimeoutWait]);
  _assert(timedOutError is TimeoutException, 'short waiter times out');
  _assert(noTimeoutValue == 'late', 'unterminated waiter still gets result');
}

Future<void> testSwrPeekReflectsBackgroundUpdate() async {
  int clock = 0;
  final Completer<String> gate = Completer<String>();
  final SwrSingleFlightCache<String, String> cache =
      SwrSingleFlightCache<String, String>(
        nowMs: () => clock,
        freshMs: 1,
        staleMs: 100,
      );
  await cache.getOrLoad('k', (String _) async => 'before');
  clock = 10;
  await cache.getOrLoad('k', (String _) => gate.future);
  _assert(cache.peek('k') == 'before', 'peek before refresh completes');
  gate.complete('after');
  await Future<void>.delayed(const Duration(milliseconds: 10));
  _assert(cache.peek('k') == 'after', 'peek after refresh');
}

Future<void> testSingleFlightClearResetsMetrics() async {
  final SingleFlightGroup<String, String> group =
      SingleFlightGroup<String, String>();
  final Completer<String> gate = Completer<String>();
  final Future<String> pending = group.run('k', (String _) => gate.future);
  group.run('k', (String _) => gate.future);
  await _pump();
  group.clear();
  _assert(group.leaderCalls == 0, 'clear resets leaderCalls');
  _assert(group.coalescedCalls == 0, 'clear resets coalescedCalls');
  _assert(group.inFlightCount == 0, 'clear drops inFlight');
  gate.complete('x');
  try {
    await pending;
  } catch (_) {}
}
