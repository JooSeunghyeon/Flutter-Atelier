import 'dart:async';

/// Single-Flight with per-caller timeout isolation and zero unhandled errors.
///
/// Caller A may time out early while the shared load continues for caller B.
/// When every waiter abandons via timeout, [onAllAbandoned] callbacks run.
/// A late shared failure after all waiters left is absorbed so it does not
/// leak into the surrounding [Zone].
class IsolatedTimeoutSingleFlight<K, V> {
  final Map<K, _SharedLoad<V>> _inFlight = <K, _SharedLoad<V>>{};

  int leaderCalls = 0;
  int coalescedCalls = 0;

  int get inFlightCount => _inFlight.length;

  Future<V> run(
    K key,
    FutureOr<V> Function(K key) loader, {
    Duration? timeout,
    void Function()? onAllAbandoned,
  }) async {
    _SharedLoad<V>? shared = _inFlight[key];
    if (shared == null) {
      leaderCalls++;
      shared = _SharedLoad<V>();
      final Future<V> future = Future<V>.sync(() => loader(key));
      shared.future = future;
      _inFlight[key] = shared;
      // Cleanup + permanent error sink on one listener. If every waiter already
      // abandoned, the shared failure must not leak into the surrounding Zone.
      future.then<void>(
        (V _) {
          if (identical(_inFlight[key], shared)) {
            _inFlight.remove(key);
          }
        },
        onError: (Object _, StackTrace __) {
          if (identical(_inFlight[key], shared)) {
            _inFlight.remove(key);
          }
        },
      );
    } else {
      coalescedCalls++;
    }
    shared.joinedCount++;
    shared.activeWaiters++;
    if (onAllAbandoned != null) {
      shared.abandonCallbacks.add(onAllAbandoned);
    }
    final _SharedLoad<V> load = shared;
    final Completer<V> callerCompleter = Completer<V>();
    Timer? timer;
    void completeOnce(void Function() action) {
      if (!callerCompleter.isCompleted) {
        action();
      }
    }
    load.future.then<void>(
      (V value) {
        completeOnce(() {
          callerCompleter.complete(value);
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        completeOnce(() {
          callerCompleter.completeError(error, stackTrace);
        });
      },
    );
    if (timeout != null) {
      timer = Timer(timeout, () {
        completeOnce(() {
          callerCompleter.completeError(
            TimeoutException('single-flight caller timeout', timeout),
          );
        });
      });
    }
    try {
      final V value = await callerCompleter.future;
      load.deliveredCount++;
      return value;
    } on TimeoutException {
      load.timedOutCount++;
      rethrow;
    } catch (error) {
      load.deliveredCount++;
      rethrow;
    } finally {
      timer?.cancel();
      load.activeWaiters--;
      if (load.activeWaiters == 0 &&
          load.timedOutCount == load.joinedCount &&
          load.timedOutCount > 0) {
        for (final void Function() callback in load.abandonCallbacks) {
          callback();
        }
      }
    }
  }

  void clear() {
    _inFlight.clear();
    leaderCalls = 0;
    coalescedCalls = 0;
  }
}

class _SharedLoad<V> {
  late final Future<V> future;
  int joinedCount = 0;
  int activeWaiters = 0;
  int timedOutCount = 0;
  int deliveredCount = 0;
  final List<void Function()> abandonCallbacks = <void Function()>[];
}
