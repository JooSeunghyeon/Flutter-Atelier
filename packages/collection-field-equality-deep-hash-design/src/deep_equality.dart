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
  if (left.length != right.length) {
    return false;
  }
  for (final Object? item in left) {
    bool found = false;
    for (final Object? candidate in right) {
      if (deepEquals(item, candidate)) {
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
    final List<int> entryHashes = <int>[];
    for (final MapEntry<Object?, Object?> entry in value.entries) {
      entryHashes.add(Object.hash(deepHash(entry.key), deepHash(entry.value)));
    }
    return Object.hashAllUnordered(entryHashes);
  }
  if (value is Set) {
    return Object.hashAllUnordered(value.map(deepHash));
  }
  return value.hashCode;
}

/// Set-style unordered equality: duplicates are ignored.
bool unorderedDeepEquals(List<Object?> left, List<Object?> right) {
  return deepEquals(left.toSet(), right.toSet());
}

/// Set-style unordered hash: duplicates are collapsed before hashing.
int unorderedDeepHash(List<Object?> values) {
  return Object.hashAllUnordered(values.toSet().map(deepHash));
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
