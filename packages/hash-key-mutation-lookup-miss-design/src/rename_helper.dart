import 'mutable_tag.dart';

class TagNameConflictError extends Error {
  final String conflictingName;

  TagNameConflictError(this.conflictingName);

  @override
  String toString() =>
      'TagNameConflictError: name "$conflictingName" already exists';
}

bool renameInSet(Set<MutableTag> set, MutableTag tag, String newName) {
  final stored = set.lookup(tag);
  if (stored == null) {
    return false;
  }
  if (!identical(stored, tag)) {
    return false;
  }
  if (stored.name == newName) {
    return true;
  }
  final testTag = MutableTag(newName);
  if (set.contains(testTag)) {
    throw TagNameConflictError(newName);
  }
  set.remove(stored);
  stored.name = newName;
  set.add(stored);
  return true;
}

bool renameInMap<V>(Map<MutableTag, V> map, MutableTag tag, String newName) {
  if (!map.containsKey(tag)) {
    return false;
  }
  MutableTag? stored;
  for (final key in map.keys) {
    if (identical(key, tag)) {
      stored = key;
      break;
    }
  }
  if (stored == null) {
    return false;
  }
  if (stored.name == newName) {
    return true;
  }
  final testTag = MutableTag(newName);
  if (map.containsKey(testTag)) {
    throw TagNameConflictError(newName);
  }
  final value = map.remove(stored);
  stored.name = newName;
  map[stored] = value as V;
  return true;
}
