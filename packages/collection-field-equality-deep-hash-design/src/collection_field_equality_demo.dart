import 'deep_equality.dart';
import 'frozen_filter.dart';
import 'joined_key.dart';
import 'naive_filter.dart';
import 'record_key.dart';

void main() {
  print('=== 재현 A: NaiveFilter identity 비교 ===\n');
  demonstrateNaiveFilter();

  print('\n=== 재현 B: record 키 ===\n');
  demonstrateRecordKey();

  print('\n=== 설계 C: joined_key 문자열 키 ===\n');
  demonstrateJoinedKey();

  print('\n=== 설계 D: 깊은 동등성 (순서 있음/없음) ===\n');
  demonstrateDeepEquality();

  print('\n=== 설계 E: FrozenFilter 방어 복사 ===\n');
  demonstrateFrozenFilter();
}

void demonstrateNaiveFilter() {
  print(
    'const 비교: ${const NaiveFilter('f', ['a']) == const NaiveFilter('f', ['a'])}',
  );
  print('런타임 비교: ${NaiveFilter('f', ['a']) == NaiveFilter('f', ['a'])}');
  final List<String> shared = <String>['a'];
  print(
    '같은 리스트 인스턴스 공유: ${NaiveFilter('f', shared) == NaiveFilter('f', shared)}',
  );
  print(
    '런타임 Set 크기: ${<NaiveFilter>{
      NaiveFilter('f', <String>['a']),
      NaiveFilter('f', <String>['a']),
    }.length}',
  );
  final Set<NaiveFilter> constSet = <NaiveFilter>{};
  constSet.add(const NaiveFilter('f', <String>['a']));
  constSet.add(const NaiveFilter('f', <String>['a']));
  print('const Set 크기: ${constSet.length}');
}

void demonstrateRecordKey() {
  print('원시 record 동등: ${arePrimitiveRecordKeysEqual((1, 'a'), (1, 'a'))}');
  print(
    '리스트 record 동등: ${areListRecordKeysEqual(('f', <String>['a']), ('f', <String>['a']))}',
  );
  final Set<PrimitiveRecordKey> primitiveSet = <PrimitiveRecordKey>{};
  primitiveSet.add((1, 'a'));
  primitiveSet.add((1, 'a'));
  print('원시 record Set 크기: ${primitiveSet.length}');
  print(
    '리스트 record Set 크기: ${<ListRecordKey>{
      ('f', <String>['a']),
      ('f', <String>['a']),
    }.length}',
  );
}

void demonstrateJoinedKey() {
  final JoinedKeyFilter simpleA = JoinedKeyFilter('f', <String>['a', 'b']);
  final JoinedKeyFilter simpleB = JoinedKeyFilter('f', <String>['a', 'b']);
  print('단순 태그 동등: ${simpleA == simpleB}');
  final JoinedKeyFilter collideA = JoinedKeyFilter('f', <String>['a,b']);
  final JoinedKeyFilter collideB = JoinedKeyFilter('f', <String>['a', 'b']);
  print('충돌 동등 (["a,b"] vs ["a","b"]): ${collideA == collideB}');
  print('충돌 Set 크기: ${<JoinedKeyFilter>{collideA, collideB}.length}');
}

void demonstrateDeepEquality() {
  final OrderedDeepFilter orderedA = OrderedDeepFilter('f', <String>['a', 'b']);
  final OrderedDeepFilter orderedB = OrderedDeepFilter('f', <String>['a', 'b']);
  final OrderedDeepFilter orderedSwapped = OrderedDeepFilter('f', <String>[
    'b',
    'a',
  ]);
  print('순서 있음 같은 내용: ${orderedA == orderedB}');
  print('순서 있음 순서만 다름: ${orderedA == orderedSwapped}');
  final UnorderedDeepFilter unorderedA = UnorderedDeepFilter('f', <String>[
    'a',
    'b',
  ]);
  final UnorderedDeepFilter unorderedB = UnorderedDeepFilter('f', <String>[
    'b',
    'a',
  ]);
  final UnorderedDeepFilter unorderedDup = UnorderedDeepFilter('f', <String>[
    'a',
    'a',
  ]);
  final UnorderedDeepFilter unorderedSingle = UnorderedDeepFilter('f', <String>[
    'a',
  ]);
  print('순서 없음 순서만 다름: ${unorderedA == unorderedB}');
  print('순서 없음 중복 vs 단일(집합 의미): ${unorderedDup == unorderedSingle}');
  print('순서 있음 Set 크기: ${<OrderedDeepFilter>{orderedA, orderedB}.length}');
  print(
    '순서 없음 Set 크기: ${<UnorderedDeepFilter>{unorderedA, unorderedB}.length}',
  );
}

void demonstrateFrozenFilter() {
  final List<String> mutableTags = <String>['a', 'b'];
  final FrozenFilter frozen = FrozenFilter('f', mutableTags);
  final Set<FrozenFilter> set = <FrozenFilter>{frozen};
  print('삽입 후 contains: ${set.contains(frozen)}');
  mutableTags.add('c');
  print('외부 리스트 변경 후 tags: ${frozen.tags}');
  print('외부 변경 후 contains: ${set.contains(frozen)}');
  print('다른 인스턴스 조회: ${set.contains(FrozenFilter('f', <String>['a', 'b']))}');
}
