# Extension Type ID 검증 우회 설계 비교

`extension type UserId(int value)`처럼 강한 정적 타입으로 ID·이메일을 감싸도, 런타임에는 representation(`int`/`String`)으로 지워진다. 그래서 `as`/`is`, 컬렉션 캐스트, `jsonDecode` 결과가 검증·타입 구분을 조용히 우회한다. 이 패키지는 검증 없는 extension type, 검증 factory만 둔 extension type, 실제 `final class` 래퍼의 세 설계를 실행과 테스트로 비교한다.

## 실행 방법

```bash
cd packages/extension-type-id-validation-bypass-design
dart --version
dart pub get
dart analyze
dart test

# 데모 실행
dart run example/extension_type_id_demo.dart

# 성능 비교 (환경 의존 시간)
dart run example/extension_type_id_benchmark.dart

# 정적 타입 불일치 fixture (패키지 분석에서는 exclude)
dart analyze tool/static_mismatch_fixture.dart
```

## 파일 구성

### lib/

- `naive_extension_type_ids.dart`: 재현 A. 공개 representation 생성자, 검증 없음
- `validated_extension_type_ids.dart`: 설계 B. private rep + `parse`/`fromJson` 검증
- `class_wrapper_ids.dart`: 설계 C. `final class` + 검증 factory + `==`/`hashCode`
- `id_validation_error.dart`: `IdValidationErrorCode` + `IdValidationException`
- `id_benchmark.dart`: B vs C Map build/lookup N=200000 마이크로벤치

### example/

- `extension_type_id_demo.dart`: A/B/C 관찰 결과를 한국어 한 줄로 출력
- `extension_type_id_benchmark.dart`: 벤치마크 수치 출력

### test/

- `extension_type_id_test.dart`: 우회·보장·경계·라운드트립 테스트 28개

### tool/

- `static_mismatch_fixture.dart`: `OrderId`를 `UserId` 파라미터에 넘기는 컴파일 오류 fixture

## 재현 결과

### Naive extension types (A)

- `NaiveEmail('not-an-email')`은 생성자 검증이 없어 그대로 수락된다.
- `(42 as NaiveUserId)`, `(orderId as Object) as NaiveUserId`가 런타임에 성공한다.
- `NaiveOrderId(7) is NaiveUserId`, `7 is NaiveUserId`는 모두 `true`다 (representation `int`로 소거).
- `Map<NaiveUserId, String>`을 `Map<Object?, Object?>`로 보면 `OrderId(7)`·`7` 키로 조회된다. `map[7 as NaiveUserId]`도 히트한다.
- `List<int>`를 `List<NaiveUserId>`로 캐스트하면 복사·검증 없이 `-1`/`0`도 통과한다.
- `jsonDecode('-5') as NaiveUserId`, `jsonDecode('0') as NaiveUserId`가 성공한다.
- 정적 검사기는 `acceptNaiveUserId(NaiveOrderId(1))`를 `argument_type_not_assignable`로 거절한다 (`tool/static_mismatch_fixture.dart`에서 확인).

### Validated extension types (B)

- `ValidatedUserId.parse(0)` / `parse(-1)`은 `IdValidationException(nonPositiveId)`를 던진다.
- `ValidatedEmail`은 빈 문자열·공백만·`not-an-email`을 거절하고, `a@b.co`는 trim 후 수락한다.
- `fromJson('42')` / `fromJson(42.0)`은 `wrongJsonType`이다.
- 그래도 `(-1 as ValidatedUserId)`, `-1 is ValidatedUserId`, `List<int> as List<ValidatedUserId>`, `jsonDecode` 캐스트, `Map`의 OrderId/int 교차 조회는 검증을 우회한다. 검증은 생성 경로만 커버한다.

### Class wrappers (C)

- `7 is ClassUserId`는 `false`, `7 as ClassUserId`는 `TypeError`.
- 같은 int라도 `ClassUserId`와 `ClassOrderId`는 `==`가 `false`이고 Map 교차 조회는 `null`.
- `List<int> as List<ClassUserId>`는 즉시 `TypeError`. `List.cast`는 요소 접근 시 `TypeError`.
- `parse`/`fromJson` 검증·라운드트립은 B와 동일한 규칙을 쓴다.

## 설계 비교

| 설계 | 생성 검증 | `as`/`is` 우회 | 교차 타입 Map | `List<int>` 캐스트 | 런타임 타입 구분 |
|------|-----------|----------------|---------------|--------------------|------------------|
| A. NaiveExtensionTypeIds | 없음 | 가능 | 히트 | 성공(무검증) | 소거됨 |
| B. ValidatedExtensionTypeIds | factory만 | 가능 | 히트 | 성공(무검증) | 소거됨 |
| C. ClassWrapperIds | factory | TypeError / false | 미스 | TypeError | 유지 |

## 데모 출력 예시

```
=== 재현 A: NaiveExtensionTypeIds ===

Email('not-an-email') 수락: value=not-an-email
(42 as UserId).value=42
(order as Object) as UserId: value=7
OrderId(7) is UserId: true
7 is UserId: true
erased[OrderId(7)]: alice
map[7 as UserId]: alice
List<int> as List<UserId> first/last: -1/7
jsonDecode('-5') as UserId: -5

=== 설계 B: ValidatedExtensionTypeIds ===

parse(0) 거절: nonPositiveId
(-1 as ValidatedUserId) 우회 value=-1
-1 is ValidatedUserId: true
ValidatedOrderId(1) is ValidatedUserId: true
map[OrderId(1)] 교차 조회: alice

=== 설계 C: ClassWrapperIds ===

7 is ClassUserId: false
7 as ClassUserId 예외: _TypeError
UserId==OrderId 같은 int: false
erased map[OrderId]: null
List<int> as List<ClassUserId> 예외: _TypeError
```

## 벤치마크 (대략)

측정 환경: Linux x86_64, Dart SDK 3.14.5 (stable) VM. N=200,000 build/lookup, 짧은 워밍업 후 wall-clock.

- B Validated extension build: 대략 0.009 us/op
- B Validated extension lookup: 대략 0.025 us/op
- C Class wrapper build: 대략 0.006 us/op
- C Class wrapper lookup: 대략 0.072 us/op

수치는 환경 의존이므로 대략 값만 적는다. 테스트는 시간을 assert하지 않는다.

## 헷갈리는 점

### 정적 안전 ≠ 런타임 안전

extension type은 컴파일 타임에 `OrderId`를 `UserId` 자리에 못 넣게 막지만, 런타임 `as`/`is`/JSON/컬렉션 경계에서는 `int`로만 보인다.

### 검증 factory의 범위

`parse`/`fromJson`만 막으면 “좋은 경로”만 안전하다. 캐스트·저수준 역직렬화·타입 소거된 컬렉션은 여전히 나쁜 값을 만든다.

### 클래스 래퍼 비용

lookup은 객체 래퍼가 더 무거운 편이다. 도메인 경계에서 타입 혼동·검증 우회가 사고면 C가 맞다.

## 확인한 Dart 버전

- Dart SDK version: 3.14.5 (stable): 테스트 28개 모두 통과, analyze 0 issue, 데모·벤치마크 실행
