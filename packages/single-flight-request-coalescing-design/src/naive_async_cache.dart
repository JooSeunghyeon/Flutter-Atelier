/// Naive async value cache that checks the map before awaiting the loader.
///
/// Concurrent cold misses for the same key all observe an empty slot before
/// the first `await` resolves, so each call invokes [loader] (cache stampede).
class NaiveAsyncCache<K, V> {
  final Map<K, V> _cache = <K, V>{};

  int get cachedCount => _cache.length;

  bool containsKey(K key) => _cache.containsKey(key);

  Future<V> getOrLoad(K key, Future<V> Function(K key) loader) async {
    if (_cache.containsKey(key)) {
      return _cache[key] as V;
    }
    final V value = await loader(key);
    _cache[key] = value;
    return value;
  }

  void invalidate(K key) {
    _cache.remove(key);
  }

  void clear() {
    _cache.clear();
  }
}
