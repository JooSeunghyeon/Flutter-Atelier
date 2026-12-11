# Isolate 메시지 복사 전송 경계 설계 비교

Isolate.run과 Isolate.spawn으로 다른 isolate에 일을 맡길 때, 캡처한 가변 데이터와 최상위 변수가 호출자와 어떻게 분리되는지, 어떤 객체가 전송에 실패하는지, TransferableTypedData의 소유권 이전과 오류 전달이 어떻게 동작하는지 확인한다.

## 실행 방법

```bash
# 테스트 실행
dart run test/isolate_message_copy_test.dart

# 데모 실행
dart run src/isolate_message_copy_demo.dart
```

## 파일 구성

### src/

- `capture_copy_scenario.dart`: 캡처한 가변 List/사용자 클래스/Uint8List의 복사 동작
- `top_level_state_scenario.dart`: 최상위 변수가 isolate마다 따로 초기화되는 현상
- `object_graph_scenario.dart`: 객체 그래프 복사 시 내부 공유 참조 유지
- `unsendable_capture_scenario.dart`: ReceivePort 같은 전송 불가 객체의 ArgumentError
- `sendport_channel_scenario.dart`: SendPort 기반 요청/응답 채널 설계
- `transferable_ownership_scenario.dart`: TransferableTypedData 소유권 이전과 일반 복사 대비
- `error_propagation_scenario.dart`: isolate 안 예외가 호출자에게 전달되는 방식과 값으로 감싸는 설계
- `isolate_message_copy_demo.dart`: 각 현상과 설계를 보여주는 데모

### test/

- `isolate_message_copy_test.dart`: 재현과 설계의 성공/실패/경계 테스트 35개

## 재현 결과

### 재현 A: 캡처 복사

isolate 클로저가 캡처한 가변 데이터를 변경해도 호출자 원본은 그대로 남고, 반환된 객체는 별도 복사본이다.

```
=== 재현 A: 캡처 복사 ===
가변 List: 원본 [1, 2, 3], 반환 [1, 2, 3, 4], identical=false
사용자 클래스 Box: 원본 items [1, 2], 반환 items [1, 2, 3], identical=false
Uint8List: 원본 [9, 9], 반환 [1, 9], identical=false
const 문자열: 원본 "hello", 반환 "hello", identical=true
```

- 가변 List `[1, 2, 3]`을 캡처해 isolate 안에서 `.add(4)`를 하면 원본은 `[1, 2, 3]`, 반환은 `[1, 2, 3, 4]`이고 `identical=false`이다.
- 사용자 클래스 `Box`의 `items` 필드도 같은 방식으로 복사된다.
- `Uint8List.fromList([9, 9])`를 캡처해 `[0]=1`로 바꾸면 원본은 `[9, 9]`, 반환은 `[1, 9]`이다.
- `const` 문자열 `'hello'`는 왕복 뒤에도 `identical=true`이다.

### 재현 B: 최상위 변수 분리

최상위 변수는 isolate마다 따로 초기화된다. main에서 10으로 대입해도 isolate는 초기값 0부터 시작한다.

```
=== 재현 B: 최상위 변수 분리 ===
Isolate.run: isolate 쪽 1, main 쪽 10
Isolate.spawn: isolate 쪽 1, main 쪽 10
```

- `Isolate.run` 클로저와 `Isolate.spawn` 최상위 진입점 모두에서 같은 결과가 나온다.
- main에서 `topLevelCounter = 10`으로 설정한 뒤 isolate에서 `topLevelCounter += 1`을 하면 isolate는 1(0+1), main은 10이다.

### 재현 C: 객체 그래프 복사

객체 그래프를 복사하면 복사본 내부의 공유 참조(alias)는 유지되지만, 원본과는 분리된다.

```
=== 재현 C: 객체 그래프 복사 ===
복사본 내부 공유: identical(copied[0], copied[1])=true, identical(copied[0], original)=false
중첩 그래프: 복사본 내부 identical(copiedA, copiedAFromB)=true, 원본과 identical=false
```

- `inner=[1]; outer=[inner, inner]`를 보내면 `identical(copied[0], copied[1])=true`이지만 `identical(copied[0], inner)=false`이다.
- 중첩된 그래프 `a=[1,2]; b=[a]; c=[a,b]`도 복사본 안에서는 같은 `a` 참조를 공유하지만 원본 `a`와는 다르다.

### 실패 D: 전송 불가 ReceivePort

`ReceivePort`를 직접 캡처하거나 중첩 필드/리스트 안에 넣어도 전송이 실패한다.

```
=== 실패 D: 전송 불가 ReceivePort ===
직접 캡처: ArgumentError 발생, 메시지 시작 "Invalid argument(s): Illegal argument in isolate message: ob..."
중첩 필드: ArgumentError 발생, 메시지 시작 "Invalid argument(s): Illegal argument in isolate message: ob..."
```

- 오류 메시지는 "Illegal argument in isolate message: object is unsendable - Library:'dart:isolate' Class: _ReceivePortImpl"을 포함한다.
- 직접 캡처, 중첩 클래스 필드, 리스트 안에 넣기 모두 같은 오류를 낸다.

## 설계 비교

| 설계 | 데이터 분리 | 전송 가능 객체 | 소유권 | 오류 전달 | 한계 |
|------|------------|----------------|--------|-----------|------|
| A. 캡처 복사 | ✓ 원본 불변 | List, Map, 사용자 클래스, TypedData | 복사 (소유권 없음) | 예외 그대로 전달 | ReceivePort 같은 일부 객체 불가 |
| B. 최상위 변수 | ✓ isolate별 초기화 | 모든 최상위 변수 | 각자 소유 | - | 공유 상태 불가 |
| C. 객체 그래프 | ✓ 복사본 내부 공유 유지 | 중첩 List, Map | 복사 (소유권 없음) | - | 순환 참조 가능하나 테스트 안 함 |
| E. SendPort 채널 | ✓ 메시지 기반 분리 | SendPort만 전달 | 각자 소유 | 메시지로 전달 | 양방향 통신 위해 양쪽 포트 필요 |
| F. TransferableTypedData | ✓ 소유권 이전 | TypedData만 | 받는 쪽으로 이전 | - | 보낸 쪽 재사용 불가 |
| G. 값으로 감싸기 | ✓ Result 타입으로 감싸기 | Success/Failure | 복사 | 값으로 전달 | 모든 오류를 타입으로 표현 필요 |

## 설계 상세

### 설계 E: SendPort 채널

main이 `ReceivePort`를 만들고 그 `sendPort`만 캡처하거나 인자로 넘겨 isolate가 결과를 보낸다.

```
=== 설계 E: SendPort 채널 ===
Isolate.run + SendPort: 결과 30
Isolate.spawn + SendPort: 결과 40
요청/응답 패턴: 결과 300
```

구현 방식:

1. **Isolate.run + SendPort**: `ReceivePort`를 만들고 `sendPort`를 캡처. isolate가 계산 뒤 `sendPort.send(result)`하고 main은 `receivePort.first`로 받는다.
2. **Isolate.spawn + SendPort**: 최상위 함수에 `SendPort` 인자를 넘긴다. `Isolate.spawn(_worker, receivePort.sendPort)`.
3. **요청/응답**: `SendPort`를 필드로 가진 요청 객체를 보낸다. worker가 응답을 그 포트로 보낸다.

포트는 사용 후 `close`해야 누수가 없다. 테스트는 `receivePort.first.timeout(Duration(seconds: 5))`으로 멈춤을 방지한다.

### 설계 F: TransferableTypedData 소유권 이전

`TransferableTypedData.fromList([data])`로 TypedData를 전송하면 받는 쪽이 `materialize()`로 소유권을 가져간다. 보낸 쪽은 재사용할 수 없다.

```
=== 설계 F: TransferableTypedData 소유권 이전 ===
받는 쪽 materialize: 성공 [1, 2, 3, 4]
보낸 쪽 첫 번째 materialize: 실패 (ArgumentError)
일반 복사 대비: 보낸 쪽 원본 [1, 2, 3, 4], identical=false
```

- 받는 쪽이 `materialize().asUint8List()`로 데이터를 얻는다.
- 보낸 쪽이 다시 `materialize()`하면 `ArgumentError: Attempt to materialize object that was transferred already.`가 난다.
- 일반 복사(`Uint8List`를 그대로 보냄)는 보낸 쪽 원본이 그대로 남지만 `identical=false`이다. 큰 데이터는 `TransferableTypedData`로 복사 비용을 줄인다.

### 오류 G: 예외 전달

isolate 안에서 던진 예외는 호출자 catch에서 원래 타입으로 받는다. 스택에는 `_RemoteRunner` 프레임이 포함된다.

```
=== 오류 G: 예외 전달 ===
StateError: 타입 StateError, RemoteRunner=true
ArgumentError: 타입 ArgumentError, RemoteRunner=true
String: 타입 String, RemoteRunner=true
값으로 감싸기 성공: Success(42)
값으로 감싸기 실패: Failure("intentional failure")
```

- `StateError`, `ArgumentError`, `String`, `Exception` 모두 타입이 보존된다.
- 스택 트레이스에 `_RemoteRunner`가 포함되어 원격 호출임을 알 수 있다.
- 예외를 그대로 던지는 대신 `sealed class Result<T>` (Success/Failure)로 감싸면 모든 오류를 값으로 받을 수 있다. 하지만 모든 오류 경우를 타입으로 표현해야 한다.

## 헷갈리는 점

### 1. 클로저 캡처 범위와 unsendable

한 함수 안의 여러 클로저는 같은 컨텍스트를 공유할 수 있다. 쓰지 않는 `ReceivePort`가 같은 컨텍스트에 있으면 `TransferableTypedData` 전송 클로저까지 unsendable 오류가 날 수 있다. 각 시나리오를 별도 함수/파일로 분리하면 이를 피할 수 있다.

### 2. const 값 identical 유지

`const` 문자열처럼 컴파일 타임 상수는 isolate 왕복 뒤에도 `identical=true`이다. 일반 가변 객체는 모두 복사된다.

### 3. 최상위 변수 초기화 시점

최상위 변수는 각 isolate가 시작할 때 선언문의 초기화 식을 다시 평가한다. main에서 대입한 값은 다른 isolate에 영향을 주지 않는다.

### 4. SendPort vs ReceivePort

`SendPort`는 전송 가능하지만 `ReceivePort`는 불가능하다. 채널을 만들려면 main이 `ReceivePort`를 만들고 그 `sendPort`만 보낸다.

### 5. TransferableTypedData 용도

큰 TypedData를 복사 없이 보낼 때 쓴다. 작은 데이터는 일반 복사가 더 단순하다. 소유권이 이전되므로 보낸 쪽은 재사용할 수 없다.

### 6. 예외 타입 보존

Dart의 예외는 직렬화 가능하면 타입이 보존된다. 하지만 사용자 정의 예외는 직렬화 가능하지 않을 수 있다. `Result` 타입으로 감싸면 모든 오류를 값으로 다룰 수 있다.

## 테스트 커버리지

35개 테스트가 다음을 검증한다:

- 캡처 복사: 원본 불변, 반환 객체 분리, List/Box/Uint8List/const 문자열 (7개)
- 최상위 변수: Isolate.run/spawn 각각 isolate 값과 main 값 (4개)
- 객체 그래프: 복사본 내부 공유, 원본 분리, 중첩 그래프 (4개)
- 전송 불가: 직접/중첩/리스트 안 ReceivePort (3개)
- SendPort 채널: Isolate.run/spawn/요청응답 패턴 (3개)
- TransferableTypedData: 받는 쪽 성공, 보낸 쪽 실패, 일반 복사 대비, 큰 데이터 (5개)
- 오류 전달: StateError/ArgumentError/String/Exception 타입 보존, RemoteRunner, 값으로 감싸기 (6개)
- 경계: 빈 리스트, 중첩 객체, timeout 처리 (테스트에 포함)

## 확인한 Dart 버전

- Dart SDK 3.13.7 (stable) (Thu Oct 22 14:28:57 2026 -0700) on "linux_x64"

이 패키지의 모든 동작은 위 버전에서 직접 실행하여 확인했다.
