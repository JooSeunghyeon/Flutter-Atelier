/// In-flight map that removes entries only inside a success `.then(...)`.
///
/// Asynchronous loader failures never run that callback, so the failed
/// [Future] stays forever and every later caller receives the same error
/// (error poisoning). Calling [loader] without [Future.sync] also lets a
/// synchronous throw escape before the [Future] pipeline is installed.
class PoisonedInflightCache<K, V> {
  final Map<K, Future<V>> _inFlight = <K, Future<V>>{};

  int get inFlightCount => _inFlight.length;

  bool containsInFlight(K key) => _inFlight.containsKey(key);

  /// Starts [loader] directly. A synchronous throw never enters [_inFlight].
  Future<V> getOrLoad(K key, Future<V> Function(K key) loader) {
    final Future<V>? existing = _inFlight[key];
    if (existing != null) {
      return existing;
    }
    final Future<V> future = loader(key);
    _inFlight[key] = future;
    // Remove only on success. onError absorbs this listener's failure so the
    // Zone stays quiet, while leaving the poisoned Future in the map.
    future.then<void>(
      (V _) {
        _inFlight.remove(key);
      },
      onError: (Object _, StackTrace __) {},
    );
    return future;
  }

  void clear() {
    _inFlight.clear();
  }
}
