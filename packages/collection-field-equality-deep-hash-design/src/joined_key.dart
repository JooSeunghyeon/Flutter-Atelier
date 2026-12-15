/// String-key design that joins tags with a comma.
///
/// Appears to work for simple tags, but collides when a tag itself contains
/// the separator (for example `['a,b']` and `['a', 'b']` both become `a,b`).
class JoinedKeyFilter {
  final String name;
  final List<String> tags;

  const JoinedKeyFilter(this.name, this.tags);

  String get joinedTags => tags.join(',');

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is JoinedKeyFilter &&
        other.name == name &&
        other.joinedTags == joinedTags;
  }

  @override
  int get hashCode => Object.hash(name, joinedTags);

  @override
  String toString() => 'JoinedKeyFilter($name, $joinedTags)';
}
