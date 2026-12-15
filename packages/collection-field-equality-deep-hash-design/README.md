# 컬렉션 필드 동등성·깊은 해시 설계 비교

`==`와 `hashCode`를 직접 구현한 값 클래스에 `List`/`Set`/`Map` 필드가 있으면, 필드 비교가 컬렉션 identity 비교라서 내용이 같은 두 객체가 달라지고 `Set` 중복 제거·`Map` 조회가 실패한다. `const`로 만든 객체끼리는 정규화로 같은 인스턴스가 되어 테스트가 우연히 통과한다. 이 패키지는 그 지점을 재현하고 문자열 키·깊은 동등성·방어 복사 설계를 비교한다.

## 실행 방법

```bash
# 테스트 실행
dart run test/collection_field_equality_test.dart

# 데모 실행
dart run src/collection_field_equality_demo.dart

# 성능 비교 (비결정적 출력)
dart run src/collection_field_equality_benchmark.dart
```

## 파일 구성

### src/

- `naive_filter.dart`: 재현 A. `tags == other.tags`와 `Object.hash(name, tags)`를 쓰는 identity 비교
- `record_key.dart`: 재현 B. 원시값 record와 `List` 필드를 담은 record의 `==`·`Set` 동작
- `joined_key.dart`: 설계 C. `tags.join(',')` 기반 문자열 키 (구분자 충돌 가능)
- `deep_equality.dart`: 설계 D. 순서 있는 깊은 비교·`Object.hashAll`, 순서 없는 집합 비교·`Object.hashAllUnordered`
- `frozen_filter.dart`: 설계 E. `List.unmodifiable` 방어 복사와 순서 있는 깊은 비교
- `collection_field_equality_demo.dart`: 각 현상·설계를 한국어 한 줄로 출력하는 데모
- `collection_field_equality_benchmark.dart`: C/D/E Set 중복 제거 시간·크기 측정

### test/

- `collection_field_equality_test.dart`: 재현과 설계의 성공/실패/경계 테스트 51개

## 재현 결과

### List identity와 const 착시

- 런타임 `[1, 2] == [1, 2]`는 false이고, `const [1, 2] == const [1, 2]`는 true이며 `identical`도 true다.
- `NaiveFilter`의 `const` 두 객체는 같고 `Set` 크기는 1이지만, 런타임으로 만든 같은 내용 두 객체는 다르고 `Set` 크기는 2다.
- 같은 `List` 인스턴스를 공유하면 런타임 `NaiveFilter`도 같아진다.

### record 키

- `(1, 'a') == (1, 'a')`는 true이고 `Set` 중복 제거가 된다.
- `(name, List<String>)` record는 `List` identity 때문에 내용이 같아도 false이고 `Set` 크기는 2다.

### joined_key 충돌

- `['a', 'b']`끼리의 단순 join 비교는 성공한다.
- `['a,b']`와 `['a', 'b']`는 둘 다 `"a,b"`가 되어 서로 다른 필터가 하나로 합쳐진다.

### 깊은 동등성

- 순서 있는 버전은 `['a', 'b']`와 `['b', 'a']`를 다르게 본다.
- 순서 없는 버전은 태그 집합으로 보고 순서를 무시한다.
- 중복 원소는 집합 의미로 처리한다. `['a', 'a']`와 `['a']`는 같다. 중첩 `List`도 `deepEquals` 기준으로 중복을 제거하므로 `[[1], [1]]`과 `[[1]]`이 같다. 태그는 보통 고유 라벨이므로 다중집합보다 집합이 자연스럽다고 보았다.
- 집합 비교는 양쪽을 깊은 중복 제거한 뒤 대표 원소 개수가 같고 양방향 포함일 때만 같다. 한 방향만 보면 `{[1],[1]}`과 `{[1],[2]}`처럼 비대칭이 난다.

### FrozenFilter

- 생성 시 방어 복사하므로 외부 `List`를 바꿔도 필드·`Set` 조회가 유지된다.
- 삽입 후 키 필드 변경으로 조회가 깨지는 문제는 [hash-key-mutation-lookup-miss-design](../hash-key-mutation-lookup-miss-design/README.md)에서 다룬다.

## 설계 비교

| 설계 | 정확성 | 순서 의미 | 충돌 | 외부 변경 영향 | 비용 |
|------|--------|-----------|------|----------------|------|
| A. NaiveFilter | 실패 (identity) | List identity | 없음 | 원본 List 공유 시 영향 | 최저 |
| B. record + List | 실패 (identity) | List identity | 없음 | 원본 List 공유 시 영향 | 최저 |
| C. JoinedKeyFilter | 겉보기 성공, 구분자 충돌 | join 문자열 순서 | `a,b` 충돌 | 원본 List 공유 시 영향 | 낮음 (문자열 생성) |
| D. OrderedDeepFilter | 내용 기준 성공 | 순서 유지 | 없음 | 원본 List 공유 시 영향 | 원소 순회 |
| D. UnorderedDeepFilter | 집합 기준 성공 | 순서 무시 | 없음 | 원본 List 공유 시 영향 | deepEquals 중복 제거 + 해시 |
| E. FrozenFilter | 내용 기준 성공 | 순서 유지 | 없음 | 방어 복사로 차단 | 복사 + 깊은 비교 |

## 데모 출력 예시

```
=== 재현 A: NaiveFilter identity 비교 ===

const 비교: true
런타임 비교: false
같은 리스트 인스턴스 공유: true
런타임 Set 크기: 2
const Set 크기: 1

=== 재현 B: record 키 ===

원시 record 동등: true
리스트 record 동등: false
원시 record Set 크기: 1
리스트 record Set 크기: 2

=== 설계 C: joined_key 문자열 키 ===

단순 태그 동등: true
충돌 동등 (["a,b"] vs ["a","b"]): true
충돌 Set 크기: 1

=== 설계 D: 깊은 동등성 (순서 있음/없음) ===

순서 있음 같은 내용: true
순서 있음 순서만 다름: false
순서 없음 순서만 다름: true
순서 없음 중복 vs 단일(집합 의미): true
순서 있음 Set 크기: 1
순서 없음 Set 크기: 1

=== 설계 E: FrozenFilter 방어 복사 ===

삽입 후 contains: true
외부 리스트 변경 후 tags: [a, b]
외부 변경 후 contains: true
다른 인스턴스 조회: true
```

## 벤치마크 (대략)

측정 환경: Linux x86_64, Dart SDK 3.13.7 (stable) VM. 샘플 1만 개(같은 이름, 서로 다른 `List` 인스턴스, 5종 고정 패턴), 워밍업 후 중앙값.

- C JoinedKeyFilter: 대략 5ms, Set 크기 4 (`['a,b']`와 `['a','b']` 충돌 포함)
- D OrderedDeepFilter: 대략 0.8ms, Set 크기 5
- D UnorderedDeepFilter: 대략 1.7ms, Set 크기 3 (순서·중복 정규화)
- E FrozenFilter: 대략 1.4ms, Set 크기 5

수치는 실행마다 달라질 수 있으므로 대략 값만 적는다. 웹(dart2js) 결과는 다루지 않는다.

## 헷갈리는 점

### const 착시

`const` 객체만 비교하는 테스트는 `NaiveFilter`를 통과시킨다. 런타임으로 새 `List`를 만들어 비교해야 identity 비교 버그가 드러난다.

### record는 깊은 비교가 아니다

record의 `==`는 필드별 `==`다. 필드가 `List`면 다시 identity 비교가 된다. 원시값만 담은 record는 잘 동작한다.

### hashAllUnordered는 비교가 아니라 해시만

`Object.hashAllUnordered`는 해시값을 만들 뿐 동등성 함수가 아니다. 순서 없는 동등성은 `deepEquals` 기준 중복 제거와 양방향 포함 검사가 필요하다. `toSet()`은 원소 `==`만 쓰므로 내용이 같은 다른 `List` 인스턴스를 합치지 못한다.

### Map 키는 deepEquals가 아니다

`deepEquals`가 Map을 비교할 때 키는 `containsKey`/`==`로 찾는다. 키가 `List`면 내용이 같아도 다른 인스턴스는 다른 키다. 값만 깊게 비교한다. `deepHash`가 키에도 `deepHash`를 쓰는 것은 해시 안정성을 위한 것이며, 조회 계약과는 별개다.

### Map/Set 리터럴도 identity

`{1, 2} == {1, 2}`와 `{'a': 1} == {'a': 1}`도 false다. `Map<List<int>, String>`에서 `m[[1]]`은 null이다.

## 확인한 Dart 버전

- Dart SDK version: 3.13.7 (stable): 테스트 51개 모두 통과, 데모·벤치마크 실행
