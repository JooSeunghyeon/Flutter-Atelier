import 'dart:io';

import '../src/mutable_tag.dart';
import '../src/immutable_tag.dart';
import '../src/rename_helper.dart';
import '../src/stable_id_tag.dart';
import '../src/identity_set.dart';
import '../src/counting_tag.dart';

void main() {
  final tests = <(String, void Function())>[
    (
      'testMutableSetContainsAfterMutation',
      testMutableSetContainsAfterMutation,
    ),
    ('testMutableSetRemoveAfterMutation', testMutableSetRemoveAfterMutation),
    (
      'testMutableSetIterationAfterMutation',
      testMutableSetIterationAfterMutation,
    ),
    (
      'testMutableSetDuplicateAfterMutation',
      testMutableSetDuplicateAfterMutation,
    ),
    ('testMutableSetRehashRecovery', testMutableSetRehashRecovery),
    ('testSetCopyMethodsHashCodeCalls', testSetCopyMethodsHashCodeCalls),
    ('testMutableMapLookupAfterMutation', testMutableMapLookupAfterMutation),
    (
      'testMutableMapKeysIterationAfterMutation',
      testMutableMapKeysIterationAfterMutation,
    ),
    ('testMutableMapRevertRecovery', testMutableMapRevertRecovery),
    ('testImmutableTagNoMutation', testImmutableTagNoMutation),
    ('testImmutableTagRename', testImmutableTagRename),
    ('testImmutableTagSetStability', testImmutableTagSetStability),
    ('testRenameHelperSetSuccess', testRenameHelperSetSuccess),
    ('testRenameHelperSetNotFound', testRenameHelperSetNotFound),
    ('testRenameHelperSetConflict', testRenameHelperSetConflict),
    (
      'testRenameHelperSetOriginalPreserved',
      testRenameHelperSetOriginalPreserved,
    ),
    ('testRenameHelperSetSameName', testRenameHelperSetSameName),
    ('testRenameHelperSetDifferentObject', testRenameHelperSetDifferentObject),
    ('testRenameHelperMapSuccess', testRenameHelperMapSuccess),
    ('testRenameHelperMapNotFound', testRenameHelperMapNotFound),
    ('testRenameHelperMapConflict', testRenameHelperMapConflict),
    ('testRenameHelperMapSameName', testRenameHelperMapSameName),
    ('testRenameHelperMapDifferentObject', testRenameHelperMapDifferentObject),
    ('testStableIdAdd', testStableIdAdd),
    ('testStableIdRename', testStableIdRename),
    ('testStableIdRemove', testStableIdRemove),
    ('testStableIdFindByName', testStableIdFindByName),
    ('testStableIdNameConflict', testStableIdNameConflict),
    ('testStableIdRenameToSameName', testStableIdRenameToSameName),
    ('testIdentitySetMutationStability', testIdentitySetMutationStability),
    (
      'testIdentitySetNoDuplicateDetection',
      testIdentitySetNoDuplicateDetection,
    ),
    ('testIdentityMapMutationStability', testIdentityMapMutationStability),
    (
      'testIdentityMapNoDuplicateDetection',
      testIdentityMapNoDuplicateDetection,
    ),
    ('testEmptySetOperations', testEmptySetOperations),
    ('testEmptyMapOperations', testEmptyMapOperations),
  ];

  int passed = 0;
  int failed = 0;

  for (final test in tests) {
    try {
      test.$2();
      passed++;
      print('✓ ${test.$1}');
    } catch (e, stack) {
      failed++;
      print('✗ ${test.$1}: $e');
      print('  $stack');
    }
  }

  print('');
  print('전체: ${tests.length}개 / 통과: $passed개 / 실패: $failed개');

  if (failed > 0) {
    exit(1);
  }
}

void _assert(bool condition, String message) {
  if (!condition) {
    throw AssertionError(message);
  }
}

void testMutableSetContainsAfterMutation() {
  final tag = MutableTag('original');
  final set = {tag};
  _assert(set.contains(tag), 'Should contain tag before mutation');
  tag.name = 'changed';
  _assert(!set.contains(tag), 'Should not contain same object after mutation');
  final newTag = MutableTag('changed');
  _assert(
    !set.contains(newTag),
    'Should not contain new tag with changed name',
  );
}

void testMutableSetRemoveAfterMutation() {
  final tag = MutableTag('original');
  final set = {tag};
  _assert(set.length == 1, 'Initial length should be 1');
  tag.name = 'changed';
  final removed = set.remove(tag);
  _assert(!removed, 'Should not remove after mutation');
  _assert(set.length == 1, 'Length should still be 1');
}

void testMutableSetIterationAfterMutation() {
  final tag = MutableTag('original');
  final set = {tag};
  tag.name = 'changed';
  _assert(set.any((e) => identical(e, tag)), 'Should find via iteration');
  int count = 0;
  for (final e in set) {
    if (identical(e, tag)) {
      count++;
    }
  }
  _assert(count == 1, 'Should iterate over the mutated tag');
}

void testMutableSetDuplicateAfterMutation() {
  final tag1 = MutableTag('original');
  final set = {tag1};
  tag1.name = 'changed';
  final tag2 = MutableTag('changed');
  set.add(tag2);
  _assert(
    set.length == 2,
    'Should have 2 elements after adding duplicate name',
  );
  _assert(set.any((e) => identical(e, tag1)), 'Should contain first tag');
  _assert(set.any((e) => identical(e, tag2)), 'Should contain second tag');
}

void testMutableSetRehashRecovery() {
  final tag1 = MutableTag('original');
  final set = {tag1};
  tag1.name = 'changed';
  final newSet = set.toSet();
  _assert(!newSet.contains(tag1), 'toSet does not rehash existing elements');
  final tag2 = MutableTag('changed');
  newSet.add(tag2);
  _assert(
    newSet.length == 2,
    'toSet does not prevent duplicates from mutation',
  );
  final rebuiltSet = <MutableTag>{};
  for (final e in set) {
    rebuiltSet.add(e);
  }
  _assert(rebuiltSet.contains(tag1), 'Manual rebuild should rehash');
  final tag3 = MutableTag('changed');
  rebuiltSet.add(tag3);
  _assert(rebuiltSet.length == 1, 'Duplicates merge after manual rebuild');
}

void testSetCopyMethodsHashCodeCalls() {
  final tag = CountingTag('original');
  final set = <CountingTag>{tag};
  _assert(tag.hashCodeCallCount >= 1, 'Initial add should call hashCode');
  final initialCalls = tag.hashCodeCallCount;
  tag.name = 'changed';
  final toSetCopy = set.toSet();
  final toSetCopyCalls = tag.hashCodeCallCount - initialCalls;
  _assert(toSetCopyCalls == 0, 'toSet copy should not call hashCode');
  _assert(!toSetCopy.contains(tag), 'toSet copy should not find mutated tag');
  var callsBefore = tag.hashCodeCallCount;
  final setOfCopy = Set<CountingTag>.of(set);
  final setOfCopyCalls = tag.hashCodeCallCount - callsBefore;
  _assert(setOfCopyCalls == 0, 'Set.of copy should not call hashCode');
  _assert(!setOfCopy.contains(tag), 'Set.of copy should not find mutated tag');
  callsBefore = tag.hashCodeCallCount;
  final spreadCopy = <CountingTag>{...set};
  final spreadCopyCalls = tag.hashCodeCallCount - callsBefore;
  _assert(spreadCopyCalls == 0, 'Spread copy should not call hashCode');
  _assert(!spreadCopy.contains(tag), 'Spread copy should not find mutated tag');
  callsBefore = tag.hashCodeCallCount;
  final addAllCopy = <CountingTag>{}..addAll(set);
  final addAllCopyCalls = tag.hashCodeCallCount - callsBefore;
  _assert(addAllCopyCalls == 0, 'addAll copy should not call hashCode');
  _assert(!addAllCopy.contains(tag), 'addAll copy should not find mutated tag');
  callsBefore = tag.hashCodeCallCount;
  final rebuiltSet = <CountingTag>{};
  for (final e in set) {
    rebuiltSet.add(e);
  }
  final forAddCalls = tag.hashCodeCallCount - callsBefore;
  _assert(forAddCalls >= 1, 'for-add should call hashCode during add');
  _assert(rebuiltSet.contains(tag), 'for-add copy should find mutated tag');
}

void testMutableMapLookupAfterMutation() {
  final tag = MutableTag('key');
  final map = {tag: 'value'};
  _assert(map[tag] == 'value', 'Should lookup before mutation');
  _assert(map.containsKey(tag), 'Should contain key before mutation');
  tag.name = 'changed';
  _assert(map[tag] == null, 'Should not lookup after mutation');
  _assert(!map.containsKey(tag), 'Should not contain key after mutation');
}

void testMutableMapKeysIterationAfterMutation() {
  final tag = MutableTag('key');
  final map = {tag: 'value'};
  tag.name = 'changed';
  _assert(
    map.keys.any((e) => identical(e, tag)),
    'Should find key via iteration',
  );
}

void testMutableMapRevertRecovery() {
  final tag = MutableTag('key');
  final map = {tag: 'value'};
  tag.name = 'changed';
  _assert(map[tag] == null, 'Should not lookup after mutation');
  tag.name = 'key';
  _assert(map[tag] == 'value', 'Should lookup after reverting');
  _assert(map.containsKey(tag), 'Should contain key after reverting');
}

void testImmutableTagNoMutation() {
  final tag = ImmutableTag('immutable');
  final set = {tag};
  _assert(set.contains(tag), 'Should contain immutable tag');
  _assert(tag.name == 'immutable', 'Name should not change');
}

void testImmutableTagRename() {
  final tag1 = ImmutableTag('old');
  final set = {tag1};
  final tag2 = tag1.rename('new');
  _assert(tag1.name == 'old', 'Original should not change');
  _assert(tag2.name == 'new', 'Renamed should have new name');
  _assert(set.contains(tag1), 'Should contain original');
  _assert(!set.contains(tag2), 'Should not contain renamed');
}

void testImmutableTagSetStability() {
  final tag1 = ImmutableTag('name');
  final set = {tag1};
  final tag2 = tag1.rename('changed');
  set.remove(tag1);
  set.add(tag2);
  _assert(!set.contains(tag1), 'Should not contain removed');
  _assert(set.contains(tag2), 'Should contain added');
  _assert(set.length == 1, 'Length should be 1');
}

void testRenameHelperSetSuccess() {
  final tag = MutableTag('old');
  final set = {tag};
  final result = renameInSet(set, tag, 'new');
  _assert(result, 'Should succeed');
  _assert(tag.name == 'new', 'Name should change');
  _assert(set.contains(tag), 'Should contain renamed tag');
  final newTag = MutableTag('new');
  _assert(set.contains(newTag), 'Should contain by new name');
  _assert(set.length == 1, 'Set length should remain 1');
  _assert(
    set.where((e) => identical(e, tag)).length == 1,
    'Should have exactly one identical element',
  );
  final removed = set.remove(tag);
  _assert(removed, 'Should remove successfully');
  _assert(set.isEmpty, 'Set should be empty after remove');
}

void testRenameHelperSetNotFound() {
  final tag = MutableTag('name');
  final set = <MutableTag>{};
  final result = renameInSet(set, tag, 'new');
  _assert(!result, 'Should fail when not found');
  _assert(tag.name == 'name', 'Name should not change');
}

void testRenameHelperSetConflict() {
  final tag1 = MutableTag('name1');
  final tag2 = MutableTag('name2');
  final set = {tag1, tag2};
  try {
    renameInSet(set, tag1, 'name2');
    throw AssertionError('Should throw on conflict');
  } on TagNameConflictError catch (e) {
    _assert(
      e.conflictingName == 'name2',
      'Error should contain conflicting name',
    );
  }
}

void testRenameHelperSetOriginalPreserved() {
  final tag1 = MutableTag('name1');
  final tag2 = MutableTag('name2');
  final set = {tag1, tag2};
  try {
    renameInSet(set, tag1, 'name2');
  } on TagNameConflictError {
    _assert(tag1.name == 'name1', 'Original name should not change');
    _assert(set.contains(tag1), 'Original should still be in set');
    _assert(set.length == 2, 'Set length should not change');
  }
}

void testRenameHelperMapSuccess() {
  final tag = MutableTag('key');
  final map = {tag: 'value'};
  final result = renameInMap(map, tag, 'newKey');
  _assert(result, 'Should succeed');
  _assert(tag.name == 'newKey', 'Key name should change');
  _assert(map[tag] == 'value', 'Should lookup by renamed key');
  final newTag = MutableTag('newKey');
  _assert(map[newTag] == 'value', 'Should lookup by new name');
  _assert(map.length == 1, 'Map length should remain 1');
  _assert(
    map.keys.where((e) => identical(e, tag)).length == 1,
    'Should have exactly one identical key',
  );
  final removedValue = map.remove(tag);
  _assert(removedValue == 'value', 'Should remove and return value');
  _assert(map.isEmpty, 'Map should be empty after remove');
}

void testRenameHelperMapNotFound() {
  final tag = MutableTag('key');
  final map = <MutableTag, String>{};
  final result = renameInMap(map, tag, 'newKey');
  _assert(!result, 'Should fail when not found');
  _assert(tag.name == 'key', 'Key name should not change');
}

void testRenameHelperMapConflict() {
  final tag1 = MutableTag('key1');
  final tag2 = MutableTag('key2');
  final map = {tag1: 'value1', tag2: 'value2'};
  try {
    renameInMap(map, tag1, 'key2');
    throw AssertionError('Should throw on conflict');
  } on TagNameConflictError catch (e) {
    _assert(
      e.conflictingName == 'key2',
      'Error should contain conflicting name',
    );
  }
}

void testRenameHelperSetSameName() {
  final tag = MutableTag('sameName');
  final set = {tag};
  final result = renameInSet(set, tag, 'sameName');
  _assert(result, 'Should succeed renaming to same name');
  _assert(tag.name == 'sameName', 'Name should stay same');
  _assert(set.contains(tag), 'Should still contain tag');
}

void testRenameHelperSetDifferentObject() {
  final tag1 = MutableTag('name');
  final set = {tag1};
  final tag2 = MutableTag('name');
  final result = renameInSet(set, tag2, 'newName');
  _assert(!result, 'Should fail with different object');
  _assert(tag1.name == 'name', 'Original name should not change');
  _assert(tag2.name == 'name', 'Different object name should not change');
  _assert(set.contains(tag1), 'Should still contain original');
}

void testRenameHelperMapSameName() {
  final tag = MutableTag('sameName');
  final map = {tag: 'value'};
  final result = renameInMap(map, tag, 'sameName');
  _assert(result, 'Should succeed renaming to same name');
  _assert(tag.name == 'sameName', 'Name should stay same');
  _assert(map[tag] == 'value', 'Should still lookup value');
}

void testRenameHelperMapDifferentObject() {
  final tag1 = MutableTag('key');
  final map = {tag1: 'value'};
  final tag2 = MutableTag('key');
  final result = renameInMap(map, tag2, 'newKey');
  _assert(!result, 'Should fail with different object');
  _assert(tag1.name == 'key', 'Original name should not change');
  _assert(tag2.name == 'key', 'Different object name should not change');
  _assert(map[tag1] == 'value', 'Should still contain original');
}

void testStableIdAdd() {
  final store = StableIdTagStore();
  final id = store.add('tag1');
  _assert(id > 0, 'ID should be positive');
  _assert(store.get(id)?.name == 'tag1', 'Should retrieve by ID');
}

void testStableIdRename() {
  final store = StableIdTagStore();
  final id = store.add('old');
  final result = store.rename(id, 'new');
  _assert(result, 'Should succeed');
  _assert(store.get(id)?.name == 'new', 'Should have new name');
}

void testStableIdRemove() {
  final store = StableIdTagStore();
  final id = store.add('tag');
  final result = store.remove(id);
  _assert(result, 'Should remove');
  _assert(store.get(id) == null, 'Should not find after removal');
}

void testStableIdFindByName() {
  final store = StableIdTagStore();
  final id = store.add('findMe');
  final foundId = store.findByName('findMe');
  _assert(foundId == id, 'Should find by name');
  final notFoundId = store.findByName('notExist');
  _assert(notFoundId == null, 'Should not find non-existent name');
}

void testStableIdNameConflict() {
  final store = StableIdTagStore();
  store.add('duplicate');
  try {
    store.add('duplicate');
    throw AssertionError('Should throw on duplicate name');
  } on StateError catch (e) {
    _assert(
      e.message.contains('already exists'),
      'Error should mention duplicate',
    );
  }
}

void testStableIdRenameToSameName() {
  final store = StableIdTagStore();
  final id = store.add('sameName');
  final result = store.rename(id, 'sameName');
  _assert(result, 'Should succeed renaming to same name');
  _assert(store.get(id)?.name == 'sameName', 'Name should stay same');
}

void testIdentitySetMutationStability() {
  final tag = MutableTag('original');
  final set = createIdentitySet();
  set.add(tag);
  _assert(set.contains(tag), 'Should contain before mutation');
  tag.name = 'changed';
  _assert(set.contains(tag), 'Should still contain after mutation');
  _assert(set.remove(tag), 'Should remove after mutation');
}

void testIdentitySetNoDuplicateDetection() {
  final tag1 = MutableTag('same');
  final tag2 = MutableTag('same');
  final set = createIdentitySet();
  set.add(tag1);
  set.add(tag2);
  _assert(set.length == 2, 'Should allow content duplicates');
  _assert(set.contains(tag1), 'Should contain first');
  _assert(set.contains(tag2), 'Should contain second');
}

void testIdentityMapMutationStability() {
  final tag = MutableTag('key');
  final map = createIdentityMap<String>();
  map[tag] = 'value';
  _assert(map[tag] == 'value', 'Should lookup before mutation');
  tag.name = 'changed';
  _assert(map[tag] == 'value', 'Should still lookup after mutation');
  _assert(map.containsKey(tag), 'Should contain key after mutation');
}

void testIdentityMapNoDuplicateDetection() {
  final tag1 = MutableTag('same');
  final tag2 = MutableTag('same');
  final map = createIdentityMap<int>();
  map[tag1] = 1;
  map[tag2] = 2;
  _assert(map.length == 2, 'Should allow content duplicate keys');
  _assert(map[tag1] == 1, 'Should lookup first');
  _assert(map[tag2] == 2, 'Should lookup second');
}

void testEmptySetOperations() {
  final tag = MutableTag('name');
  final set = <MutableTag>{};
  _assert(!set.contains(tag), 'Empty set should not contain');
  _assert(!set.remove(tag), 'Empty set should not remove');
}

void testEmptyMapOperations() {
  final tag = MutableTag('key');
  final map = <MutableTag, String>{};
  _assert(map[tag] == null, 'Empty map should return null');
  _assert(!map.containsKey(tag), 'Empty map should not contain key');
}
