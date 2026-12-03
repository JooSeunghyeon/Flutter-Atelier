import 'mutable_tag.dart';
import 'immutable_tag.dart';
import 'rename_helper.dart';
import 'stable_id_tag.dart';
import 'identity_set.dart';
import 'counting_tag.dart';

void main() {
  print('=== 가변 클래스 Set 키 변경 재현 ===\n');
  demonstrateMutableSetIssue();

  print('\n=== Set 복사 방식과 hashCode 호출 ===\n');
  demonstrateSetCopyHashCodeCalls();

  print('\n=== 가변 클래스 Map 키 변경 재현 ===\n');
  demonstrateMutableMapIssue();

  print('\n=== 설계 A: 불변 키 ===\n');
  demonstrateImmutableTag();

  print('\n=== 설계 B: 제거 후 변경 재삽입 헬퍼 ===\n');
  demonstrateRenameHelper();

  print('\n=== 설계 C: 안정 ID 키 ===\n');
  demonstrateStableIdTag();

  print('\n=== 설계 D: Identity 기반 ===\n');
  demonstrateIdentitySet();
}

void demonstrateMutableSetIssue() {
  final tag = MutableTag('original');
  final set = {tag};

  print('초기: set.contains(tag) = ${set.contains(tag)}');
  print('초기: set.length = ${set.length}');

  tag.name = 'changed';
  print('\n이름 변경 후:');
  print('  set.contains(같은 객체) = ${set.contains(tag)}');
  print(
    '  set.contains(MutableTag("changed")) = ${set.contains(MutableTag('changed'))}',
  );
  print('  set.remove(같은 객체) = ${set.remove(tag)}');
  print('  set.length = ${set.length}');
  print(
    '  set.any((e) => identical(e, tag)) = ${set.any((e) => identical(e, tag))}',
  );

  set.clear();
  final tag2 = MutableTag('original');
  set.add(tag2);
  tag2.name = 'changed';
  final tag3 = MutableTag('changed');
  set.add(tag3);
  print('\n중복 추가:');
  print('  set.length = ${set.length}');

  final tag4 = MutableTag('test');
  final set2 = {tag4};
  tag4.name = 'modified';
  final newSet = set2.toSet();
  print('\n재해시 회복:');
  print('  toSet() 후 contains = ${newSet.contains(tag4)}');
}

void demonstrateSetCopyHashCodeCalls() {
  final tag = CountingTag('original');
  final set = <CountingTag>{tag};
  print('초기 추가 후 hashCode 호출 횟수: ${tag.hashCodeCallCount}');
  tag.name = 'changed';
  print('\n이름 변경 후 (복사 단계):');
  var callsBefore = tag.hashCodeCallCount;
  final toSetCopy = set.toSet();
  print('  toSet(): 복사 중 hashCode 호출 ${tag.hashCodeCallCount - callsBefore}회');
  callsBefore = tag.hashCodeCallCount;
  final setOfCopy = Set<CountingTag>.of(set);
  print('  Set.of(): 복사 중 hashCode 호출 ${tag.hashCodeCallCount - callsBefore}회');
  callsBefore = tag.hashCodeCallCount;
  final spreadCopy = <CountingTag>{...set};
  print('  {...set}: 복사 중 hashCode 호출 ${tag.hashCodeCallCount - callsBefore}회');
  callsBefore = tag.hashCodeCallCount;
  final addAllCopy = <CountingTag>{}..addAll(set);
  print('  addAll: 복사 중 hashCode 호출 ${tag.hashCodeCallCount - callsBefore}회');
  callsBefore = tag.hashCodeCallCount;
  final rebuiltSet = <CountingTag>{};
  for (final e in set) {
    rebuiltSet.add(e);
  }
  print('  for-add: 복사 중 hashCode 호출 ${tag.hashCodeCallCount - callsBefore}회');
  print('\ncontains 조회:');
  print('  toSet: ${toSetCopy.contains(tag)}');
  print('  Set.of: ${setOfCopy.contains(tag)}');
  print('  spread: ${spreadCopy.contains(tag)}');
  print('  addAll: ${addAllCopy.contains(tag)}');
  print('  for-add: ${rebuiltSet.contains(tag)}');
}

void demonstrateMutableMapIssue() {
  final tag = MutableTag('key');
  final map = {tag: 'value'};

  print('초기: map[tag] = ${map[tag]}');
  print('초기: map.containsKey(tag) = ${map.containsKey(tag)}');

  tag.name = 'changed';
  print('\n이름 변경 후:');
  print('  map[tag] = ${map[tag]}');
  print('  map.containsKey(tag) = ${map.containsKey(tag)}');
  print(
    '  map.keys.any((e) => identical(e, tag)) = ${map.keys.any((e) => identical(e, tag))}',
  );

  tag.name = 'key';
  print('\n원래 이름으로 되돌림:');
  print('  map[tag] = ${map[tag]}');
  print('  map.containsKey(tag) = ${map.containsKey(tag)}');
}

void demonstrateImmutableTag() {
  final tag1 = ImmutableTag('old');
  final set = {tag1};

  print('초기: set.contains(tag1) = ${set.contains(tag1)}');

  final tag2 = tag1.rename('new');
  print('\nrename 후:');
  print('  tag1.name = ${tag1.name}');
  print('  tag2.name = ${tag2.name}');
  print('  set.contains(tag1) = ${set.contains(tag1)}');
  print('  set.contains(tag2) = ${set.contains(tag2)}');

  set.remove(tag1);
  set.add(tag2);
  print('\n수동 교체 후:');
  print('  set.contains(tag1) = ${set.contains(tag1)}');
  print('  set.contains(tag2) = ${set.contains(tag2)}');
}

void demonstrateRenameHelper() {
  final tag = MutableTag('old');
  final set = {tag};

  print('초기: set.contains(tag) = ${set.contains(tag)}');
  print('초기: tag.name = ${tag.name}');

  final success = renameInSet(set, tag, 'new');
  print('\nrenameInSet 호출 후:');
  print('  성공 = $success');
  print('  tag.name = ${tag.name}');
  print('  set.contains(tag) = ${set.contains(tag)}');
  print(
    '  set.contains(MutableTag("new")) = ${set.contains(MutableTag('new'))}',
  );

  final tag2 = MutableTag('another');
  set.add(tag2);
  print('\n충돌 시도:');
  try {
    renameInSet(set, tag, 'another');
    print('  예외 없음 (예상 밖)');
  } on TagNameConflictError catch (e) {
    print('  예외 발생: $e');
    print('  tag.name = ${tag.name}');
    print('  set.length = ${set.length}');
  }
}

void demonstrateStableIdTag() {
  final store = StableIdTagStore();

  final id1 = store.add('tag1');
  print('추가: id = $id1, name = ${store.get(id1)?.name}');

  final id2 = store.add('tag2');
  print('추가: id = $id2, name = ${store.get(id2)?.name}');

  print('\n이름 변경:');
  store.rename(id1, 'renamedTag');
  print('  store.get($id1)?.name = ${store.get(id1)?.name}');

  print('\nID로 조회 (변경 후):');
  print('  store.get($id1) = ${store.get(id1)}');

  print('\n이름으로 검색:');
  print('  findByName("renamedTag") = ${store.findByName('renamedTag')}');
  print('  findByName("tag1") = ${store.findByName('tag1')}');

  print('\n중복 이름 추가 시도:');
  try {
    store.add('renamedTag');
    print('  예외 없음 (예상 밖)');
  } on StateError catch (e) {
    print('  예외 발생: $e');
  }
}

void demonstrateIdentitySet() {
  final tag = MutableTag('original');
  final set = createIdentitySet();
  set.add(tag);

  print('초기: set.contains(tag) = ${set.contains(tag)}');

  tag.name = 'changed';
  print('\n이름 변경 후:');
  print('  set.contains(같은 객체) = ${set.contains(tag)}');
  print('  set.remove(같은 객체) = ${set.remove(tag)}');

  final tag1 = MutableTag('same');
  final tag2 = MutableTag('same');
  final set2 = createIdentitySet();
  set2.add(tag1);
  set2.add(tag2);

  print('\n내용이 같은 다른 객체:');
  print('  set2.length = ${set2.length}');
  print('  set2.contains(tag1) = ${set2.contains(tag1)}');
  print('  set2.contains(tag2) = ${set2.contains(tag2)}');
  print(
    '  set2.contains(MutableTag("same")) = ${set2.contains(MutableTag('same'))}',
  );
}
