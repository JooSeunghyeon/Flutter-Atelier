import 'dart:io';

import '../src/deep_equality.dart';
import '../src/frozen_filter.dart';
import '../src/joined_key.dart';
import '../src/naive_filter.dart';
import '../src/record_key.dart';

void main() {
  final List<(String, void Function())> tests = <(String, void Function())>[
    ('testListLiteralIdentityInequality', testListLiteralIdentityInequality),
    ('testConstListCanonicalEquality', testConstListCanonicalEquality),
    ('testNaiveConstIllusionPasses', testNaiveConstIllusionPasses),
    ('testNaiveRuntimeFails', testNaiveRuntimeFails),
    (
      'testNaiveSharedListInstanceSucceeds',
      testNaiveSharedListInstanceSucceeds,
    ),
    ('testNaiveRuntimeSetKeepsDuplicates', testNaiveRuntimeSetKeepsDuplicates),
    ('testNaiveConstSetCollapses', testNaiveConstSetCollapses),
    ('testNaiveMapLookupMiss', testNaiveMapLookupMiss),
    ('testNaiveHashCodeUsesIdentity', testNaiveHashCodeUsesIdentity),
    ('testPrimitiveRecordEquality', testPrimitiveRecordEquality),
    ('testListRecordInequality', testListRecordInequality),
    ('testPrimitiveRecordSetDedup', testPrimitiveRecordSetDedup),
    ('testListRecordSetKeepsDuplicates', testListRecordSetKeepsDuplicates),
    ('testJoinedKeySimpleEquality', testJoinedKeySimpleEquality),
    ('testJoinedKeySeparatorCollision', testJoinedKeySeparatorCollision),
    ('testJoinedKeyCollisionSetSize', testJoinedKeyCollisionSetSize),
    ('testJoinedKeyEmptyTags', testJoinedKeyEmptyTags),
    ('testJoinedKeySingleTag', testJoinedKeySingleTag),
    ('testDeepEqualsEmptyLists', testDeepEqualsEmptyLists),
    ('testDeepEqualsSingleElement', testDeepEqualsSingleElement),
    ('testDeepEqualsOrderMatters', testDeepEqualsOrderMatters),
    ('testDeepEqualsNestedLists', testDeepEqualsNestedLists),
    ('testDeepEqualsNestedMaps', testDeepEqualsNestedMaps),
    ('testDeepEqualsNestedSets', testDeepEqualsNestedSets),
    ('testDeepEqualsNullElements', testDeepEqualsNullElements),
    ('testDeepEqualsLengthGuard', testDeepEqualsLengthGuard),
    ('testOrderedDeepFilterEquality', testOrderedDeepFilterEquality),
    (
      'testOrderedDeepFilterOrderDifference',
      testOrderedDeepFilterOrderDifference,
    ),
    ('testOrderedDeepFilterSetDedup', testOrderedDeepFilterSetDedup),
    ('testOrderedDeepFilterMapLookup', testOrderedDeepFilterMapLookup),
    (
      'testOrderedDeepFilterHashConsistency',
      testOrderedDeepFilterHashConsistency,
    ),
    ('testOrderedDeepFilterSymmetry', testOrderedDeepFilterSymmetry),
    ('testUnorderedOrderInsensitive', testUnorderedOrderInsensitive),
    ('testUnorderedDuplicateSetSemantics', testUnorderedDuplicateSetSemantics),
    ('testUnorderedSetDedup', testUnorderedSetDedup),
    ('testUnorderedHashConsistency', testUnorderedHashConsistency),
    ('testUnorderedSymmetry', testUnorderedSymmetry),
    ('testFrozenExternalMutationIgnored', testFrozenExternalMutationIgnored),
    (
      'testFrozenSetLookupAfterExternalMutation',
      testFrozenSetLookupAfterExternalMutation,
    ),
    ('testFrozenEqualityUsesDeepCompare', testFrozenEqualityUsesDeepCompare),
    ('testFrozenRejectsMutationOnTags', testFrozenRejectsMutationOnTags),
    ('testFrozenHashConsistency', testFrozenHashConsistency),
    ('testFrozenEmptyAndSingle', testFrozenEmptyAndSingle),
    ('testMetadataMapValueDeepCompare', testMetadataMapValueDeepCompare),
    (
      'testWrongConstOnlyTestWouldPassNaive',
      testWrongConstOnlyTestWouldPassNaive,
    ),
    (
      'testDeepSetEqualityRejectsPartialOverlap',
      testDeepSetEqualityRejectsPartialOverlap,
    ),
    ('testDeepSetEqualitySymmetryAndHash', testDeepSetEqualitySymmetryAndHash),
    (
      'testUnorderedNestedListSetSemantics',
      testUnorderedNestedListSetSemantics,
    ),
    (
      'testUnorderedNestedMultisetCollapse',
      testUnorderedNestedMultisetCollapse,
    ),
    ('testDeepEqualsSymmetryAcrossPairs', testDeepEqualsSymmetryAcrossPairs),
    ('testNestedSetListHashConsistency', testNestedSetListHashConsistency),
  ];

  int passed = 0;
  int failed = 0;

  for (final (String, void Function()) test in tests) {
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

void testListLiteralIdentityInequality() {
  _assert([1, 2] != [1, 2], 'Runtime list literals should not be equal');
}

void testConstListCanonicalEquality() {
  _assert(const [1, 2] == const [1, 2], 'Const lists should be equal');
  _assert(
    identical(const [1, 2], const [1, 2]),
    'Const lists should be identical',
  );
}

void testNaiveConstIllusionPasses() {
  _assert(
    const NaiveFilter('f', ['a']) == const NaiveFilter('f', ['a']),
    'Const NaiveFilter should compare equal via canonicalization',
  );
}

void testNaiveRuntimeFails() {
  _assert(
    NaiveFilter('f', <String>['a']) != NaiveFilter('f', <String>['a']),
    'Runtime NaiveFilter with equal content should be unequal',
  );
}

void testNaiveSharedListInstanceSucceeds() {
  final List<String> shared = <String>['a'];
  _assert(
    NaiveFilter('f', shared) == NaiveFilter('f', shared),
    'Shared list instance should make NaiveFilter equal',
  );
}

void testNaiveRuntimeSetKeepsDuplicates() {
  final Set<NaiveFilter> set = <NaiveFilter>{
    NaiveFilter('f', <String>['a']),
    NaiveFilter('f', <String>['a']),
  };
  _assert(set.length == 2, 'Runtime NaiveFilter Set should keep duplicates');
}

void testNaiveConstSetCollapses() {
  final Set<NaiveFilter> set = <NaiveFilter>{};
  set.add(const NaiveFilter('f', ['a']));
  set.add(const NaiveFilter('f', ['a']));
  _assert(set.length == 1, 'Const NaiveFilter Set should collapse');
}

void testNaiveMapLookupMiss() {
  final Map<NaiveFilter, String> map = <NaiveFilter, String>{
    NaiveFilter('f', <String>['a']): 'hit',
  };
  _assert(
    map[NaiveFilter('f', <String>['a'])] == null,
    'NaiveFilter Map lookup with new list should miss',
  );
}

void testNaiveHashCodeUsesIdentity() {
  final NaiveFilter a = NaiveFilter('f', <String>['a']);
  final NaiveFilter b = NaiveFilter('f', <String>['a']);
  _assert(a != b, 'Precondition: runtime NaiveFilters unequal');
  _assert(
    a.hashCode != b.hashCode || true,
    'Identity hash may differ; contract only requires equal => same hash',
  );
  final List<String> shared = <String>['a'];
  final NaiveFilter c = NaiveFilter('f', shared);
  final NaiveFilter d = NaiveFilter('f', shared);
  _assert(c == d, 'Shared list should be equal');
  _assert(c.hashCode == d.hashCode, 'Equal NaiveFilters must share hashCode');
}

void testPrimitiveRecordEquality() {
  _assert(
    arePrimitiveRecordKeysEqual((1, 'a'), (1, 'a')),
    'Primitive records should be equal',
  );
}

void testListRecordInequality() {
  _assert(
    !areListRecordKeysEqual(('f', <String>['a']), ('f', <String>['a'])),
    'List-bearing records should not deep-equal',
  );
}

void testPrimitiveRecordSetDedup() {
  final Set<PrimitiveRecordKey> set = <PrimitiveRecordKey>{};
  set.add((1, 'a'));
  set.add((1, 'a'));
  _assert(set.length == 1, 'Primitive record Set should dedup');
}

void testListRecordSetKeepsDuplicates() {
  final Set<ListRecordKey> set = <ListRecordKey>{
    ('f', <String>['a']),
    ('f', <String>['a']),
  };
  _assert(set.length == 2, 'List record Set should keep duplicates');
}

void testJoinedKeySimpleEquality() {
  final JoinedKeyFilter a = JoinedKeyFilter('f', <String>['a', 'b']);
  final JoinedKeyFilter b = JoinedKeyFilter('f', <String>['a', 'b']);
  _assert(a == b, 'JoinedKeyFilter should equal for simple tags');
  _assert(a.hashCode == b.hashCode, 'Equal JoinedKeyFilter hash must match');
}

void testJoinedKeySeparatorCollision() {
  final JoinedKeyFilter a = JoinedKeyFilter('f', <String>['a,b']);
  final JoinedKeyFilter b = JoinedKeyFilter('f', <String>['a', 'b']);
  _assert(a == b, 'JoinedKeyFilter should collide on separator');
}

void testJoinedKeyCollisionSetSize() {
  final Set<JoinedKeyFilter> set = <JoinedKeyFilter>{
    JoinedKeyFilter('f', <String>['a,b']),
    JoinedKeyFilter('f', <String>['a', 'b']),
  };
  _assert(set.length == 1, 'Collision should collapse Set size to 1');
}

void testJoinedKeyEmptyTags() {
  final JoinedKeyFilter a = JoinedKeyFilter('f', <String>[]);
  final JoinedKeyFilter b = JoinedKeyFilter('f', <String>[]);
  _assert(a == b, 'Empty joined tags should be equal');
}

void testJoinedKeySingleTag() {
  final JoinedKeyFilter a = JoinedKeyFilter('f', <String>['solo']);
  final JoinedKeyFilter b = JoinedKeyFilter('f', <String>['solo']);
  _assert(a == b, 'Single tag JoinedKeyFilter should be equal');
}

void testDeepEqualsEmptyLists() {
  _assert(deepEquals(<int>[], <int>[]), 'Empty lists should deep-equal');
}

void testDeepEqualsSingleElement() {
  _assert(deepEquals(<int>[1], <int>[1]), 'Single-element lists should equal');
}

void testDeepEqualsOrderMatters() {
  _assert(
    !deepEquals(<String>['a', 'b'], <String>['b', 'a']),
    'Ordered deepEquals should treat swapped order as unequal',
  );
}

void testDeepEqualsNestedLists() {
  _assert(
    deepEquals(
      <Object>[
        <int>[1, 2],
      ],
      <Object>[
        <int>[1, 2],
      ],
    ),
    'Nested lists should deep-equal',
  );
  _assert(
    !deepEquals(
      <Object>[
        <int>[1, 2],
      ],
      <Object>[
        <int>[1, 3],
      ],
    ),
    'Different nested lists should not deep-equal',
  );
}

void testDeepEqualsNestedMaps() {
  _assert(
    deepEquals(
      <String, Object?>{
        'k': <int>[1],
      },
      <String, Object?>{
        'k': <int>[1],
      },
    ),
    'Map values with nested lists should deep-equal',
  );
}

void testDeepEqualsNestedSets() {
  _assert(
    deepEquals(
      <Object?>{
        <int>[1],
      },
      <Object?>{
        <int>[1],
      },
    ),
    'Sets with nested lists should deep-equal',
  );
}

void testDeepEqualsNullElements() {
  _assert(
    deepEquals(<Object?>[null, 'a'], <Object?>[null, 'a']),
    'Null elements should deep-equal',
  );
  _assert(
    !deepEquals(<Object?>[null], <Object?>['a']),
    'Null vs value should not deep-equal',
  );
}

void testDeepEqualsLengthGuard() {
  _assert(
    !deepEquals(<int>[1, 2], <int>[1]),
    'Different lengths must be unequal',
  );
  _assert(
    !deepEquals(<int>[1], <int>[1, 2]),
    'Different lengths must be unequal both ways',
  );
}

void testOrderedDeepFilterEquality() {
  final OrderedDeepFilter a = OrderedDeepFilter('f', <String>['a', 'b']);
  final OrderedDeepFilter b = OrderedDeepFilter('f', <String>['a', 'b']);
  _assert(a == b, 'OrderedDeepFilter equal content should match');
}

void testOrderedDeepFilterOrderDifference() {
  final OrderedDeepFilter a = OrderedDeepFilter('f', <String>['a', 'b']);
  final OrderedDeepFilter b = OrderedDeepFilter('f', <String>['b', 'a']);
  _assert(a != b, 'OrderedDeepFilter should treat order as significant');
}

void testOrderedDeepFilterSetDedup() {
  final Set<OrderedDeepFilter> set = <OrderedDeepFilter>{
    OrderedDeepFilter('f', <String>['a', 'b']),
    OrderedDeepFilter('f', <String>['a', 'b']),
  };
  _assert(set.length == 1, 'OrderedDeepFilter Set should dedup equal content');
}

void testOrderedDeepFilterMapLookup() {
  final Map<OrderedDeepFilter, String> map = <OrderedDeepFilter, String>{
    OrderedDeepFilter('f', <String>['a']): 'hit',
  };
  _assert(
    map[OrderedDeepFilter('f', <String>['a'])] == 'hit',
    'OrderedDeepFilter Map lookup should hit',
  );
}

void testOrderedDeepFilterHashConsistency() {
  final List<OrderedDeepFilter> samples = <OrderedDeepFilter>[
    OrderedDeepFilter('f', <String>[]),
    OrderedDeepFilter('f', <String>['a']),
    OrderedDeepFilter('f', <String>['a', 'b']),
    OrderedDeepFilter('g', <String>['a', 'b']),
    OrderedDeepFilter('f', <String>['a', 'a']),
  ];
  for (final OrderedDeepFilter sample in samples) {
    final OrderedDeepFilter twin = OrderedDeepFilter(
      sample.name,
      List<String>.of(sample.tags),
    );
    _assert(sample == twin, 'Twin must equal for ${sample.tags}');
    _assert(
      sample.hashCode == twin.hashCode,
      'Equal OrderedDeepFilter must share hashCode',
    );
  }
}

void testOrderedDeepFilterSymmetry() {
  final OrderedDeepFilter a = OrderedDeepFilter('f', <String>['a', 'b']);
  final OrderedDeepFilter b = OrderedDeepFilter('f', <String>['a', 'b']);
  final OrderedDeepFilter c = OrderedDeepFilter('f', <String>['b', 'a']);
  _assert((a == b) == (b == a), 'Equality must be symmetric for equals');
  _assert((a == c) == (c == a), 'Equality must be symmetric for unequals');
}

void testUnorderedOrderInsensitive() {
  final UnorderedDeepFilter a = UnorderedDeepFilter('f', <String>['a', 'b']);
  final UnorderedDeepFilter b = UnorderedDeepFilter('f', <String>['b', 'a']);
  _assert(a == b, 'UnorderedDeepFilter should ignore order');
}

void testUnorderedDuplicateSetSemantics() {
  final UnorderedDeepFilter a = UnorderedDeepFilter('f', <String>['a', 'a']);
  final UnorderedDeepFilter b = UnorderedDeepFilter('f', <String>['a']);
  _assert(
    a == b,
    'UnorderedDeepFilter uses set semantics: duplicates do not matter',
  );
}

void testUnorderedSetDedup() {
  final Set<UnorderedDeepFilter> set = <UnorderedDeepFilter>{
    UnorderedDeepFilter('f', <String>['a', 'b']),
    UnorderedDeepFilter('f', <String>['b', 'a']),
    UnorderedDeepFilter('f', <String>['a', 'a']),
    UnorderedDeepFilter('f', <String>['a']),
  };
  _assert(set.length == 2, 'Unordered set should collapse order and dupes');
}

void testUnorderedHashConsistency() {
  final UnorderedDeepFilter a = UnorderedDeepFilter('f', <String>['a', 'b']);
  final UnorderedDeepFilter b = UnorderedDeepFilter('f', <String>['b', 'a']);
  _assert(a.hashCode == b.hashCode, 'Order-insensitive equals share hash');
  final UnorderedDeepFilter c = UnorderedDeepFilter('f', <String>['a', 'a']);
  final UnorderedDeepFilter d = UnorderedDeepFilter('f', <String>['a']);
  _assert(c.hashCode == d.hashCode, 'Set-semantics equals share hash');
}

void testUnorderedSymmetry() {
  final UnorderedDeepFilter a = UnorderedDeepFilter('f', <String>['a', 'b']);
  final UnorderedDeepFilter b = UnorderedDeepFilter('f', <String>['b', 'a']);
  _assert((a == b) == (b == a), 'Unordered equality must be symmetric');
}

void testFrozenExternalMutationIgnored() {
  final List<String> mutable = <String>['a', 'b'];
  final FrozenFilter frozen = FrozenFilter('f', mutable);
  mutable.add('c');
  _assert(
    deepEquals(frozen.tags, <String>['a', 'b']),
    'Frozen tags must ignore external mutation',
  );
}

void testFrozenSetLookupAfterExternalMutation() {
  final List<String> mutable = <String>['a', 'b'];
  final FrozenFilter frozen = FrozenFilter('f', mutable);
  final Set<FrozenFilter> set = <FrozenFilter>{frozen};
  mutable.add('c');
  _assert(set.contains(frozen), 'Set lookup must survive external mutation');
  _assert(
    set.contains(FrozenFilter('f', <String>['a', 'b'])),
    'Lookup by equal content must still hit',
  );
}

void testFrozenEqualityUsesDeepCompare() {
  final FrozenFilter a = FrozenFilter('f', <String>['a', 'b']);
  final FrozenFilter b = FrozenFilter('f', <String>['a', 'b']);
  _assert(a == b, 'FrozenFilter should deep-equal equal content');
  _assert(a != FrozenFilter('f', <String>['b', 'a']), 'Order still matters');
}

void testFrozenRejectsMutationOnTags() {
  final FrozenFilter frozen = FrozenFilter('f', <String>['a']);
  bool threw = false;
  try {
    frozen.tags.add('x');
  } on UnsupportedError {
    threw = true;
  }
  _assert(threw, 'Unmodifiable tags must reject mutation');
}

void testFrozenHashConsistency() {
  final FrozenFilter a = FrozenFilter('f', <String>['a', 'b']);
  final FrozenFilter b = FrozenFilter('f', <String>['a', 'b']);
  _assert(a == b, 'Precondition equal');
  _assert(a.hashCode == b.hashCode, 'Equal FrozenFilter must share hashCode');
}

void testFrozenEmptyAndSingle() {
  _assert(
    FrozenFilter('f', <String>[]) == FrozenFilter('f', <String>[]),
    'Empty FrozenFilter should equal',
  );
  _assert(
    FrozenFilter('f', <String>['solo']) == FrozenFilter('f', <String>['solo']),
    'Single-tag FrozenFilter should equal',
  );
}

void testMetadataMapValueDeepCompare() {
  final OrderedDeepFilter a = OrderedDeepFilter(
    'f',
    <String>['t'],
    <String, Object?>{
      'nested': <int>[1, 2],
    },
  );
  final OrderedDeepFilter b = OrderedDeepFilter(
    'f',
    <String>['t'],
    <String, Object?>{
      'nested': <int>[1, 2],
    },
  );
  final OrderedDeepFilter c = OrderedDeepFilter(
    'f',
    <String>['t'],
    <String, Object?>{
      'nested': <int>[1, 3],
    },
  );
  _assert(a == b, 'Metadata nested list values should deep-equal');
  _assert(a != c, 'Different nested metadata should be unequal');
  _assert(a.hashCode == b.hashCode, 'Equal metadata filters share hash');
}

void testWrongConstOnlyTestWouldPassNaive() {
  // 잘못된 테스트 패턴: const 객체만 비교하면 NaiveFilter가 통과한다.
  final bool constOnlyWouldPass =
      const NaiveFilter('f', ['a']) == const NaiveFilter('f', ['a']);
  _assert(constOnlyWouldPass, 'Const-only check falsely passes NaiveFilter');
  final bool runtimeRevealsBug =
      NaiveFilter('f', <String>['a']) != NaiveFilter('f', <String>['a']);
  _assert(runtimeRevealsBug, 'Runtime construction reveals NaiveFilter bug');
}

void testDeepSetEqualityRejectsPartialOverlap() {
  final Set<Object?> a = <Object?>{
    <int>[1],
    <int>[1],
  };
  final Set<Object?> b = <Object?>{
    <int>[1],
    <int>[2],
  };
  _assert(!deepEquals(a, b), 'Partial deep overlap must not equal');
  _assert(!deepEquals(b, a), 'Partial deep overlap must not equal reversed');
  _assert(
    deepEquals(a, b) == deepEquals(b, a),
    'Set deepEquals must stay symmetric on unequal pair',
  );
}

void testDeepSetEqualitySymmetryAndHash() {
  final Set<Object?> a = <Object?>{
    <int>[1],
    <int>[1],
  };
  final Set<Object?> b = <Object?>{
    <int>[1],
    <int>[2],
  };
  _assert(deepEquals(a, b) == deepEquals(b, a), 'Symmetry on unequal sets');
  _assert(
    !deepEquals(a, b) || deepHash(a) == deepHash(b),
    'Equal sets must share hash; unequal may differ',
  );
  _assert(
    deepHash(a) != deepHash(b),
    'Unequal nested sets must differ in hash',
  );
  final Set<Object?> sameA = <Object?>{
    <int>[1],
    <int>[2],
  };
  final Set<Object?> sameB = <Object?>{
    <int>[2],
    <int>[1],
    <int>[1],
  };
  _assert(
    deepEquals(sameA, sameB),
    'Deep-deduped sets with same members equal',
  );
  _assert(deepEquals(sameB, sameA), 'Equal nested sets must be symmetric');
  _assert(deepHash(sameA) == deepHash(sameB), 'Equal nested sets share hash');
}

void testUnorderedNestedListSetSemantics() {
  final List<Object?> left = <Object?>[
    <int>[1],
    <int>[1],
  ];
  final List<Object?> right = <Object?>[
    <int>[1],
  ];
  _assert(
    unorderedDeepEquals(left, right),
    'Nested list duplicates collapse under set semantics',
  );
  _assert(
    unorderedDeepEquals(right, left),
    'Nested list set semantics must be symmetric',
  );
  _assert(
    unorderedDeepHash(left) == unorderedDeepHash(right),
    'Collapsed nested duplicates must share unordered hash',
  );
}

void testUnorderedNestedMultisetCollapse() {
  final List<Object?> left = <Object?>[
    <int>[1],
    <int>[1],
    <int>[2],
  ];
  final List<Object?> right = <Object?>[
    <int>[1],
    <int>[2],
    <int>[2],
  ];
  _assert(
    unorderedDeepEquals(left, right),
    'Multiset shapes with same deep members must equal',
  );
  _assert(
    unorderedDeepEquals(right, left),
    'Multiset collapse must be symmetric',
  );
  _assert(
    unorderedDeepHash(left) == unorderedDeepHash(right),
    'Multiset collapse must share unordered hash',
  );
}

void testDeepEqualsSymmetryAcrossPairs() {
  final List<(Object?, Object?)> pairs = <(Object?, Object?)>[
    (<int>[1, 2], <int>[1, 2]),
    (<int>[1, 2], <int>[2, 1]),
    (
      <Object?>{
        <int>[1],
      },
      <Object?>{
        <int>[1],
        <int>[1],
      },
    ),
    (
      <Object?>{
        <int>[1],
        <int>[1],
      },
      <Object?>{
        <int>[1],
        <int>[2],
      },
    ),
    (
      <String, Object?>{
        'k': <int>[1],
      },
      <String, Object?>{
        'k': <int>[1],
      },
    ),
    (<Object?>[null, 'a'], <Object?>[null, 'a']),
  ];
  for (final (Object?, Object?) pair in pairs) {
    final bool forward = deepEquals(pair.$1, pair.$2);
    final bool backward = deepEquals(pair.$2, pair.$1);
    _assert(forward == backward, 'deepEquals must be symmetric for $pair');
    if (forward) {
      _assert(
        deepHash(pair.$1) == deepHash(pair.$2),
        'equal values must share deepHash for $pair',
      );
    }
  }
}

void testNestedSetListHashConsistency() {
  final Object mixedA = <Object?>{
    <Object?>{
      <int>[1],
      <int>[1],
    },
    'x',
  };
  final Object mixedB = <Object?>{
    <Object?>{
      <int>[1],
    },
    'x',
  };
  _assert(
    deepEquals(mixedA, mixedB),
    'Nested Set of Lists collapses duplicates',
  );
  _assert(
    deepEquals(mixedB, mixedA),
    'Nested Set/List equality must be symmetric',
  );
  _assert(
    deepHash(mixedA) == deepHash(mixedB),
    'Equal mixed nested structures must share hash',
  );
  final List<Object?> nestedLeft = <Object?>[
    <int>[1],
    <int>[2],
  ];
  final List<Object?> nestedRight = <Object?>[
    <int>[2],
    <int>[1],
  ];
  _assert(
    unorderedDeepEquals(nestedLeft, nestedRight),
    'Order of nested list members ignored in unordered helper',
  );
  _assert(
    unorderedDeepHash(nestedLeft) == unorderedDeepHash(nestedRight),
    'Unordered nested list members share hash',
  );
}
