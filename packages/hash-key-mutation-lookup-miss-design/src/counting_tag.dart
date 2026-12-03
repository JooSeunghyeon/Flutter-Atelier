class CountingTag {
  String name;
  int hashCodeCallCount = 0;

  CountingTag(this.name);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CountingTag && other.name == name;
  }

  @override
  int get hashCode {
    hashCodeCallCount++;
    return name.hashCode;
  }

  @override
  String toString() => 'CountingTag($name, hashCodeCalls: $hashCodeCallCount)';
}
