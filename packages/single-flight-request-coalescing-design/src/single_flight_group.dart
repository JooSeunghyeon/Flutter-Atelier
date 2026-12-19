import 'dart:async';

/// Single-Flight group: coalesces concurrent loads for the same key.
///
/// Uses [Future.sync] so synchronous throws become failed futures, and
/// removes the in-flight entry in [Future.whenComplete] so both success and
/// failure clean up. Optional success-only caching never stores failures.
class SingleFlightGroup<K, V> {
  SingleFlightGroup({bool cacheSuccessfulResults = false})
    : _successCache = cacheSuccessfulResults ? <K, V>{} : null;

  final Map<K, Future<V>> _inFlight = <K, Future<V>>{};
  final Map<K, V>? _successCache;

  int leaderCalls = 0;
  int coalescedCalls = 0;

  int get inFlightCount => _inFlight.length;

  int get cachedCount => _successCache?.length ?? 0;

  bool containsCached(K key) => _successCache?.containsKey(key) ?? false;

  Future<V> run(K key, FutureOr<V> Function(K key) loader) {
    final Map<K, V>? successCache = _successCache;
    if (successCache != null && successCache.containsKey(key)) {
      return Future<V>.value(successCache[key] as V);
    }
    final Future<V>? existing = _inFlight[key];
    if (existing != null) {
      coalescedCalls++;
      return existing;
    }
    leaderCalls++;
    final Future<V> future = Future<V>.sync(() => loader(key));
    _inFlight[key] = future;
    if (successCache != null) {
      future.then<void>(
        (V value) {
          successCache[key] = value;
        },
        onError: (Object _, StackTrace __) {},
      );
    }
    // whenComplete removes the entry on success and failure. Absorb the
    // derived future's error so this cleanup listener does not leak into Zone.
    future
        .whenComplete(() {
          if (identical(_inFlight[key], future)) {
            _inFlight.remove(key);
          }
        })
        .then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return future;
  }

  void invalidate(K key) {
    _successCache?.remove(key);
  }

  void clear() {
    _inFlight.clear();
    _successCache?.clear();
    leaderCalls = 0;
    coalescedCalls = 0;
  }
}
