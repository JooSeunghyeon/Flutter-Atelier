/// Identity-based field comparison for List tags.
///
/// `tags == other.tags` and `Object.hash(name, tags)` use List identity,
/// so equal content on different List instances compares as unequal.
class NaiveFilter {
  final String name;
  final List<String> tags;

  const NaiveFilter(this.name, this.tags);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is NaiveFilter && other.name == name && other.tags == tags;
  }

  @override
  int get hashCode => Object.hash(name, tags);

  @override
  String toString() => 'NaiveFilter($name, $tags)';
}
