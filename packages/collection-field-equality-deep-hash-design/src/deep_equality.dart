/// Deep structural equality and hashing for nested List/Map/Set values.
///
/// Ordered helpers preserve sequence. Unordered helpers treat list tags as a
/// set (duplicates do not change identity), because tags usually name unique
/// labels rather than a multiset of occurrences.

bool deepEquals(Object? left, Object? right) {
  if (identical(left, right)) {
    return true;
  }
  if (left == null || right == null) {
    return left == right;
  }
  if (left is List && right is List) {
    return _deepEqualsList(left, right);
  }
  if (left is Map && right is Map) {
    return _deepEqualsMap(left, right);
  }
  if (left is Set && right is Set) {
    return _deepEqualsSet(left, right);
  }
  return left == right;
}

bool _deepEqualsList(List<Object?> left, List<Object?> right) {
  if (left.length != right.length) {
    return false;
  }
  for (int i = 0; i < left.length; i++) {
    if (!deepEquals(left[i], right[i])) {
      return false;
    }
  }
  return true;
}

/// Map keys are resolved with [Map.containsKey] / `==`, not [deepEquals].
/// A List key therefore matches only the same instance (or equal-by-`==` key),
/// even when another List has the same deep content.
bool _deepEqualsMap(Map<Object?, Object?> left, Map<Object?, Object?> right) {
  if (left.length != right.length) {
    return false;
  }
  for (final MapEntry<Object?, Object?> entry in left.entries) {
    if (!right.containsKey(entry.key)) {
      return false;
    }
    if (!deepEquals(entry.value, right[entry.key])) {
      return false;
    }
  }
  return true;
}

bool _deepEqualsSet(Set<Object?> left, Set<Object?> right) {
  return _deepEqualsUniqueCollections(left, right);
}

/// Set-style equality for any iterable: deep-deduplicate both sides, then
/// require bidirectional deep membership (which also forces equal counts).
bool _deepEqualsUniqueCollections(
  Iterable<Object?> left,
  Iterable<Object?> right,
) {
  final List<Object?> leftUnique = _deepUniqueRepresentatives(left);
  final List<Object?> rightUnique = _deepUniqueRepresentatives(right);
  return _deepContainsAll(leftUnique, rightUnique) &&
      _deepContainsAll(rightUnique, leftUnique);
}

/// Keeps the first element of each deepEquals-equivalence class.
List<Object?> _deepUniqueRepresentatives(Iterable<Object?> values) {
  final List<Object?> unique = <Object?>[];
  for (final Object? value in values) {
    bool alreadySeen = false;
    for (final Object? existing in unique) {
      if (deepEquals(value, existing)) {
        alreadySeen = true;
        break;
      }
    }
    if (!alreadySeen) {
      unique.add(value);
    }
  }
  return unique;
}

bool _deepContainsAll(List<Object?> needles, List<Object?> haystack) {
  for (final Object? needle in needles) {
    bool found = false;
    for (final Object? candidate in haystack) {
      if (deepEquals(needle, candidate)) {
        found = true;
        break;
      }
    }
    if (!found) {
      return false;
    }
  }
  return true;
}

int deepHash(Object? value) {
  if (value == null) {
    return null.hashCode;
  }
  if (value is List) {
    return Object.hashAll(value.map(deepHash));
  }
  if (value is Map) {
    // Keys contribute deepHash for stability when equal-by-`==` keys collide
    // in content-aware designs, but lookup still uses Map `==` (see above).
    final List<int> entryHashes = <int>[];
    for (final MapEntry<Object?, Object?> entry in value.entries) {
      entryHashes.add(Object.hash(deepHash(entry.key), deepHash(entry.value)));
    }
    return Object.hashAllUnordered(entryHashes);
  }
  if (value is Set) {
    return _deepUniqueUnorderedHash(value);
  }
  return value.hashCode;
}

int _deepUniqueUnorderedHash(Iterable<Object?> values) {
  final List<Object?> unique = _deepUniqueRepresentatives(values);
  return Object.hashAllUnordered(unique.map(deepHash));
}

/// Set-style unordered equality: deepEquals duplicates are ignored.
bool unorderedDeepEquals(List<Object?> left, List<Object?> right) {
  return _deepEqualsUniqueCollections(left, right);
}

/// Set-style unordered hash after deepEquals-based duplicate collapse.
int unorderedDeepHash(List<Object?> values) {
  return _deepUniqueUnorderedHash(values);
}

/// Filter with ordered deep List equality and Object.hashAll-based hashing.
class OrderedDeepFilter {
  final String name;
  final List<String> tags;
  final Map<String, Object?>? metadata;

  const OrderedDeepFilter(this.name, this.tags, [this.metadata]);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is OrderedDeepFilter &&
        other.name == name &&
        deepEquals(other.tags, tags) &&
        deepEquals(other.metadata, metadata);
  }

  @override
  int get hashCode => Object.hash(name, deepHash(tags), deepHash(metadata));

  @override
  String toString() => 'OrderedDeepFilter($name, $tags, $metadata)';
}

/// Filter with unordered (set) tag equality for order-insensitive tags.
class UnorderedDeepFilter {
  final String name;
  final List<String> tags;

  const UnorderedDeepFilter(this.name, this.tags);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is UnorderedDeepFilter &&
        other.name == name &&
        unorderedDeepEquals(other.tags, tags);
  }

  @override
  int get hashCode => Object.hash(name, unorderedDeepHash(tags));

  @override
  String toString() => 'UnorderedDeepFilter($name, $tags)';
}
