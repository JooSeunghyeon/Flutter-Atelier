import 'dart:collection';

import 'mutable_tag.dart';

Set<MutableTag> createIdentitySet() {
  return LinkedHashSet<MutableTag>(
    equals: identical,
    hashCode: identityHashCode,
  );
}

Map<MutableTag, V> createIdentityMap<V>() {
  return LinkedHashMap<MutableTag, V>(
    equals: identical,
    hashCode: identityHashCode,
  );
}
