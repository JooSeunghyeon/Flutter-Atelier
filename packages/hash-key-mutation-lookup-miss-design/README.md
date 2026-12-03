# Hash 키 변경 조회 실패 설계 비교

hashCode와 `==`를 올바르게 구현한 가변 클래스를 `Set`이나 `Map`의 키로 사용한 뒤, hashCode에 쓰이는 필드를 변경하면 조회가 실패한다. 이 패키지는 그 현상을 재현하고 4가지 설계로 해결하는 방법을 비교한다.

## 실행 방법

```bash
# 테스트 실행
dart run test/hash_key_mutation_test.dart

# 데모 실행
dart run src/hash_key_mutation_demo.dart
```

## 파일 구성

### src/

- `mutable_tag.dart`: hashCode를 name 필드로 구현한 가변 클래스
- `immutable_tag.dart`: final 필드만 가진 불변 키 설계
- `rename_helper.dart`: Set/Map에서 제거 후 변경하고 재삽입하는 헬퍼 함수
- `stable_id_tag.dart`: 불변 ID를 키로 쓰고 가변 데이터를 값에 두는 설계
- `identity_set.dart`: identical 기반 Set/Map 생성 헬퍼
- `hash_key_mutation_demo.dart`: 각 현상과 설계를 보여주는 데모

### test/

- `hash_key_mutation_test.dart`: 재현과 4가지 설계의 성공/실패/경계 테스트 30개

## 재현 결과

### Set 키 변경

가변 클래스의 name 필드를 변경하면:

- `set.contains(같은 객체)` → false (해시 버킷이 달라져 찾을 수 없음)
- `set.remove(같은 객체)` → false (제거도 실패)
- `set.any((e) => identical(e, tag))` → true (순회로는 여전히 보임)
- 같은 name의 새 객체를 add하면 길이가 2가 됨 (중복 허용)
- `toSet()`으로 재생성해도 `contains`는 여전히 false (toSet은 재해시하지 않음)
- 수동으로 순회하며 새 Set에 추가해야 재해시되어 조회 회복

### Map 키 변경

- `map[key]` → null
- `map.containsKey(key)` → false
- `map.keys` 순회에는 여전히 남음
- name을 원래 값으로 되돌리면 다시 찾힌다 (되돌림 경계)

## 설계 비교

| 설계 | 조회 회복 | 중복 허용 | 변경 비용 | 한계 |
|------|-----------|-----------|-----------|------|
| A. 불변 키 | 항상 성공 | 불가 | 없음 (변경 불가) | 필드 변경 자체가 불가능하고 새 객체 생성 필요. Set/Map에서 수동 교체 필요 |
| B. 제거 후 변경 재삽입 | 성공 | 충돌 시 예외 | 헬퍼 호출 | 모든 변경마다 헬퍼를 거쳐야 하고, 충돌 검사 비용 O(1). 실수로 직접 변경하면 조회 실패 |
| C. 안정 ID 키 | 항상 성공 | 충돌 시 예외 | rename 호출 | 이름 중복 검사는 순회 O(n) 또는 별도 인덱스 필요. ID는 사람이 읽기 어려움 |
| D. Identity 기반 | 항상 성공 | 허용 (같은 내용도 다른 객체면 별개) | 없음 | 내용이 같은 다른 객체를 찾을 수 없음. 중복 검출 불가 |

## 데모 출력 예시

```
=== 가변 클래스 Set 키 변경 재현 ===

초기: set.contains(tag) = true
초기: set.length = 1

이름 변경 후:
  set.contains(같은 객체) = false
  set.contains(MutableTag("changed")) = false
  set.remove(같은 객체) = false
  set.length = 1
  set.any((e) => identical(e, tag)) = true

중복 추가:
  set.length = 2

재해시 회복:
  toSet() 후 contains = false

=== 가변 클래스 Map 키 변경 재현 ===

초기: map[tag] = value
초기: map.containsKey(tag) = true

이름 변경 후:
  map[tag] = null
  map.containsKey(tag) = false
  map.keys.any((e) => identical(e, tag)) = true

원래 이름으로 되돌림:
  map[tag] = value
  map.containsKey(tag) = true

=== 설계 A: 불변 키 ===

초기: set.contains(tag1) = true

rename 후:
  tag1.name = old
  tag2.name = new
  set.contains(tag1) = true
  set.contains(tag2) = false

수동 교체 후:
  set.contains(tag1) = false
  set.contains(tag2) = true

=== 설계 B: 제거 후 변경 재삽입 헬퍼 ===

초기: set.contains(tag) = true
초기: tag.name = old

renameInSet 호출 후:
  성공 = true
  tag.name = new
  set.contains(tag) = true
  set.contains(MutableTag("new")) = true

충돌 시도:
  예외 발생: TagNameConflictError: name "another" already exists
  tag.name = new
  set.length = 2

=== 설계 C: 안정 ID 키 ===

추가: id = 1, name = tag1
추가: id = 2, name = tag2

이름 변경:
  store.get(1)?.name = renamedTag

ID로 조회 (변경 후):
  store.get(1) = TagData(renamedTag)

이름으로 검색:
  findByName("renamedTag") = 1
  findByName("tag1") = null

중복 이름 추가 시도:
  예외 발생: Bad state: Name "renamedTag" already exists

=== 설계 D: Identity 기반 ===

초기: set.contains(tag) = true

이름 변경 후:
  set.contains(같은 객체) = true
  set.remove(같은 객체) = true

내용이 같은 다른 객체:
  set2.length = 2
  set2.contains(tag1) = true
  set2.contains(tag2) = true
  set2.contains(MutableTag("same")) = false
```

## 헷갈리는 점

### toSet()은 재해시하지 않는다

`set.toSet()`은 단순히 새 Set 인스턴스를 만들지만, 각 원소를 현재 해시값으로 그대로 저장한다. 이미 변경된 원소는 여전히 잘못된 버킷에 있으므로 조회가 실패한다. 재해시하려면 순회하며 수동으로 새 Set에 추가해야 한다.

### 순회로는 여전히 보인다

해시 버킷이 달라져 `contains`와 `remove`는 실패하지만, `any`나 `for` 순회로는 여전히 원소를 찾을 수 있다. 이는 순회가 모든 버킷을 검사하기 때문이다.

### 원래 값으로 되돌리면 다시 찾힌다

name을 원래 값으로 되돌리면 hashCode도 원래 값으로 돌아가므로, 올바른 버킷에서 다시 찾을 수 있다. 하지만 이는 우연에 의존하는 것이므로 권장하지 않는다.

### Identity Set은 중복을 막지 않는다

`LinkedHashSet(equals: identical, hashCode: identityHashCode)`은 같은 객체인지만 비교하므로, 내용이 같아도 다른 객체면 모두 추가된다. 중복 검출이 필요하면 적합하지 않다.

## 확인한 Dart 버전

Dart SDK version: 3.5.4 (stable)
