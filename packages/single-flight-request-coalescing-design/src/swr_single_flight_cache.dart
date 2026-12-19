import 'dart:async';

import 'single_flight_group.dart';

class _CacheEntry<V> {
  _CacheEntry(this.value, this.storedAtMs);

  final V value;
  final int storedAtMs;
}

/// Injected-clock TTL cache with Stale-While-Revalidate and Single-Flight.
///
/// - Fresh (`age < freshMs`): return cached value, zero backend calls.
/// - Stale (`freshMs <= age < freshMs + staleMs`): return stale value and
///   trigger at most one coalesced background refresh.
/// - Expired / cold miss: await a Single-Flight load and cache on success.
///
/// Background refresh failures preserve the stale value and report through
/// [onBackgroundError] without leaking unhandled Zone errors.
class SwrSingleFlightCache<K, V> {
  SwrSingleFlightCache({
    required this.nowMs,
    required this.freshMs,
    required this.staleMs,
    this.onBackgroundError,
  }) {
    if (freshMs < 0) {
      throw ArgumentError.value(freshMs, 'freshMs', 'must be >= 0');
    }
    if (staleMs < 0) {
      throw ArgumentError.value(staleMs, 'staleMs', 'must be >= 0');
    }
  }

  final int Function() nowMs;
  final int freshMs;
  final int staleMs;
  final void Function(Object error, StackTrace stack)? onBackgroundError;

  final SingleFlightGroup<K, V> _group = SingleFlightGroup<K, V>();
  final Map<K, _CacheEntry<V>> _cache = <K, _CacheEntry<V>>{};

  int get inFlightCount => _group.inFlightCount;

  int get cachedCount => _cache.length;

  int get leaderCalls => _group.leaderCalls;

  int get coalescedCalls => _group.coalescedCalls;

  bool containsKey(K key) => _cache.containsKey(key);

  V? peek(K key) => _cache[key]?.value;

  Future<V> getOrLoad(K key, FutureOr<V> Function(K key) loader) {
    final _CacheEntry<V>? entry = _cache[key];
    if (entry != null) {
      final int age = nowMs() - entry.storedAtMs;
      if (age < freshMs) {
        return Future<V>.value(entry.value);
      }
      if (age < freshMs + staleMs) {
        _refreshInBackground(key, loader);
        return Future<V>.value(entry.value);
      }
    }
    return _loadAndStore(key, loader);
  }

  Future<V> _loadAndStore(K key, FutureOr<V> Function(K key) loader) {
    return _group.run(key, loader).then((V value) {
      _cache[key] = _CacheEntry<V>(value, nowMs());
      return value;
    });
  }

  void _refreshInBackground(K key, FutureOr<V> Function(K key) loader) {
    final Future<V> refresh = _group.run(key, loader);
    refresh.then<void>(
      (V value) {
        _cache[key] = _CacheEntry<V>(value, nowMs());
      },
      onError: (Object error, StackTrace stackTrace) {
        onBackgroundError?.call(error, stackTrace);
      },
    );
  }

  void invalidate(K key) {
    _cache.remove(key);
  }

  void clear() {
    _cache.clear();
    _group.clear();
  }
}
