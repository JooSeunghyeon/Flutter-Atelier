class ImmutableTag {
  final String name;

  const ImmutableTag(this.name);

  ImmutableTag copyWith({String? name}) {
    return ImmutableTag(name ?? this.name);
  }

  ImmutableTag rename(String newName) {
    return ImmutableTag(newName);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ImmutableTag && other.name == name;
  }

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'ImmutableTag($name)';
}
