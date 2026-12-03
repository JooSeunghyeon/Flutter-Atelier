class MutableTag {
  String name;

  MutableTag(this.name);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MutableTag && other.name == name;
  }

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'MutableTag($name)';
}
