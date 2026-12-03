import 'mutable_tag.dart';

class TagNameConflictError extends Error {
  final String conflictingName;

  TagNameConflictError(this.conflictingName);

  @override
  String toString() =>
      'TagNameConflictError: name "$conflictingName" already exists';
}

bool renameInSet(Set<MutableTag> set, MutableTag tag, String newName) {
  if (!set.contains(tag)) {
    return false;
  }
  final testTag = MutableTag(newName);
  if (set.contains(testTag)) {
    throw TagNameConflictError(newName);
  }
  set.remove(tag);
  tag.name = newName;
  set.add(tag);
  return true;
}

bool renameInMap<V>(
  Map<MutableTag, V> map,
  MutableTag tag,
  String newName,
) {
  if (!map.containsKey(tag)) {
    return false;
  }
  final testTag = MutableTag(newName);
  if (map.containsKey(testTag)) {
    throw TagNameConflictError(newName);
  }
  final value = map.remove(tag);
  tag.name = newName;
  map[tag] = value as V;
  return true;
}
