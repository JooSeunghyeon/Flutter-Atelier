import 'deep_equality.dart';

/// Defensive-copy filter that freezes tags and uses ordered deep equality.
///
/// External mutation of the original List after construction does not change
/// equality or hashCode. Insertion-then-mutate lookup miss is covered by
/// packages/hash-key-mutation-lookup-miss-design and is not the focus here.
class FrozenFilter {
  final String name;
  final List<String> tags;

  FrozenFilter(this.name, List<String> tags)
    : tags = List<String>.unmodifiable(List<String>.of(tags));

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is FrozenFilter &&
        other.name == name &&
        deepEquals(other.tags, tags);
  }

  @override
  int get hashCode => Object.hash(name, deepHash(tags));

  @override
  String toString() => 'FrozenFilter($name, $tags)';
}
