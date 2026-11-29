# async* 취소 시 정리, cancel 대기, onCancel 설계 비교

Dart `async*` 스트림을 소비자가 중간에 멈출 때 생성기 본문이 어디서 멈추고 `finally` 정리가 언제 실행되는지, `cancel()`이 돌려준 Future가 정리 완료를 기다리는지를 테스트로 고정한다. 그리고 자원 정리 설계 4가지를 비교한다.

## 검증하는 질문

1. **break/cancel 시 finally 실행**: `await for`의 `break`나 `StreamSubscription.cancel()` 호출 시 `async*` 본문의 `finally` 블록이 실행되는가?
2. **yield 다음 줄 미실행**: break나 cancel 시 yield 표현식 다음 줄은 실행되지 않는가?
3. **cancel Future가 정리 완료 대기**: `cancel()`이 반환한 Future는 finally 블록 안의 비동기 작업이 완료될 때까지 기다리는가?
4. **finally 예외 전파**: finally 블록에서 예외가 발생하면 `await for` 밖이나 cancel Future로 전파되는가?
5. **first/take 동작**: `first`나 `take(n)`은 필요한 만큼만 평가하고 finally를 실행하는가?
6. **await 중 취소**: 본문이 `await` 중일 때 cancel하면 어떻게 되는가?
7. **yield* 중첩 정리 순서**: yield*로 중첩된 스트림의 finally는 inner가 먼저, outer가 나중에 실행되는가?
8. **cancel 두 번**: cancel()을 두 번 호출하면 같은 Future를 반환하고 정리는 1회만 실행되는가?
9. **설계 비교**: try/finally, onCancel async, onCancel fire-and-forget, 루프 뒤 정리의 차이는 무엇인가?

## 실행 방법

### 데모 실행

```bash
dart run src/cancel_cleanup_demo.dart
```

모든 검증이 통과하면 `ALL_CHECKS_PASSED`를 출력하고 exit code 0으로 종료한다.

### 테스트 실행

```bash
dart run test/cancel_cleanup_test.dart
```

33개 테스트를 실행한다.

### 정적 분석

```bash
dart analyze
```

### 코드 포맷

```bash
dart format --set-exit-if-changed .
```

## 실행 결과

### Dart 버전

```
Dart SDK version: 3.14.0 (stable) (Wed Nov 4 16:28:39 2026 -0800) on "linux_x64"
```

### dart analyze

```
Analyzing async-generator-cancel-cleanup...
No issues found!
```

### dart format --set-exit-if-changed .

```
Formatted 4 files (0 changed) in 0.01 seconds.
```

### dart run src/cancel_cleanup_demo.dart (일부)

```
=== async* 취소 시 정리(finally, cancel 대기, onCancel) 동작 확인 ===

1. break 시 finally 실행과 다음 줄 미실행
✓ yield 0 받음
✓ break 시 yield 다음 줄 미실행
✓ finally 실행됨
✓ finally 안 await 완료
✓ finally 완료 후 루프 뒤 코드 실행
  로그: start, before-yield 0, got 0, finally-begin, finally-end, after-loop

2. cancel()이 반환한 Future가 finally 완료를 기다림
✓ yield 0 받음
✓ cancel() 호출
✓ cancel()은 즉시 Future 반환
✓ cancel Future는 finally 완료 후 완료
  로그: start, before-yield 0, got 0, cancel-call, cancel-returned, finally-begin, finally-end, cancel-done

3. finally에서 예외 시 await for 밖에서 잡힘
✓ finally 예외가 await for 밖에서 잡힘
  로그: start, yield 0, got 0, finally-begin, caught: Bad state: cleanup failed

(중략)

=== 설계 비교 ===

A. try/finally 설계: break 시 정리 실행
✓ A: break 시 close 1회
✓ A: finally 실행

B. onCancel async 설계: cancel 시 정리 완료 대기
✓ B: cancel 시 close 1회
✓ B: onCancel 실행
✓ B: onCancel 완료

C. onCancel fire-and-forget 설계: 정리 대기 누락
✓ C: onCancel 호출
✓ C: cancel Future가 정리 완료를 기다리지 않음
✓ C: 나중에 close 완료 (대기 누락)

D. 루프 뒤 정리 설계: break 시 정리 미실행 (누수)
✓ D: break 시 close 미실행 (누수)
✓ D: 정리 코드 미실행

E. 설계 C의 close 실패가 Zone으로 전파되는지 검증
✓ C: close 실패 시 Zone에 에러 1개
✓ C: Zone 에러는 StateError

=== 설계 비교 요약 ===

| 설계 | break/cancel 시 정리 | 정리 완료 대기 | 정리 예외 전파 |
|------|-------------------|--------------|--------------|
| A(try/finally) | 실행 | 대기함 | await for/cancel Future로 |
| B(onCancel async) | 실행 | 대기함 | cancel Future로 |
| C(onCancel fire-forget) | 실행 | 대기 안 함 | Zone 에러로 |
| D(루프 뒤) | 미실행 (누수) | - | - |

=== 검증 결과 ===
전체 검사: 44개
통과: 44개

ALL_CHECKS_PASSED
```

### dart run test/cancel_cleanup_test.dart

```
=== async* 취소 시 정리 동작 테스트 ===

기본 동작 테스트

✓ break 시 finally 실행
✓ break 시 yield 다음 줄 미실행
✓ finally 완료 후 루프 뒤 코드 실행
✓ cancel Future가 finally 완료를 기다림
✓ cancel()은 즉시 Future 반환
✓ first는 정리 완료 후 값 반환
✓ take는 필요한 만큼만 평가
✓ 완주 시 finally 1회만

예외 처리 테스트

✓ finally 예외는 await for 밖에서 잡힘
✓ cancel 중 finally 예외는 cancel Future로
✓ 본문 예외 시 finally 실행
✓ 소비자 예외 시 생성기 finally 실행

경계 조건 테스트

✓ listen 전 본문 미실행
✓ 빈 스트림 정리
✓ 원소 1개 스트림 완주
✓ 두 번 listen 시 StateError
✓ await 중 취소 시 await 완료 후 종료
✓ yield* 중첩 정리 순서
✓ cancel 두 번 호출 시 동일 Future
✓ cancel 두 번 호출 시 정리 1회
✓ take(0) 동작 확인

설계 A(try/finally) 테스트

✓ A: break 시 정리 실행
✓ A: 완주 시 정리 실행
✓ A: first 시 정리 실행

설계 B(onCancel async) 테스트

✓ B: cancel 시 정리 완료 대기
✓ B: 완주 시에도 onCancel 호출
✓ B: cancel 후 add 중단

설계 C(onCancel fire-and-forget) 테스트

✓ C: cancel 시 정리 대기 누락
✓ C: onCancel 에러는 Zone으로
✓ C: cancel 후 add 중단

설계 D(루프 뒤 정리) 테스트

✓ D: break 시 정리 미실행 (누수)
✓ D: 완주 시 정리 실행
✓ B: onCancel async는 에러 전파

=== 테스트 결과 ===
전체: 33개
통과: 33개
실패: 0개

모든 테스트 통과!
```

## 핵심 코드 발췌

### 설계 A: try/finally

```dart
Stream<int> designA_tryFinally(FakeResource resource, int count) async* {
  resource.open();
  try {
    for (int i = 0; i < count; i++) {
      yield i;
    }
  } finally {
    await resource.close();
  }
}
```

가장 권장되는 패턴이다. break나 cancel 시 finally가 실행되고, cancel Future는 finally 완료를 기다린다. finally 예외는 await for 밖이나 cancel Future로 전파된다.

### 설계 B: onCancel async

```dart
Stream<int> designB_onCancelAsync(FakeResource resource, int count) {
  bool cancelled = false;
  final StreamController<int> controller = StreamController<int>(
    onCancel: () async {
      cancelled = true;
      await resource.close();
    },
  );
  
  resource.open();
  
  Future<void>.microtask(() async {
    try {
      for (int i = 0; i < count; i++) {
        controller.add(i);
        await Future<void>.delayed(Duration.zero);
      }
    } finally {
      await controller.close();
      if (!cancelled) {
        await resource.close();
      }
    }
  });
  
  return controller.stream;
}
```

StreamController의 onCancel이 Future를 반환하면 cancel()의 Future가 그것을 기다린다. onCancel은 완주 시에도 호출되므로(close 후 구독 정리 시) onCancel 하나에서 정리를 처리할 수 있다. 취소 후에는 hasListener를 확인하여 add를 중단해야 한다.

### 설계 C: onCancel fire-and-forget

```dart
Stream<int> designC_onCancelFireAndForget(FakeResource resource, int count) {
  late final StreamController<int> controller;
  controller = StreamController<int>(
    onListen: () {
      resource.open();
      Future<void>.microtask(() async {
        try {
          for (int i = 0; i < count; i++) {
            if (!controller.hasListener) {
              break;
            }
            controller.add(i);
            await Future<void>.delayed(Duration.zero);
          }
        } catch (e) {
          controller.addError(e);
        } finally {
          await controller.close();
        }
      });
    },
    onCancel: () {
      resource.close().then((_) {
        // 정리 완료
      });
    },
  );

  return controller.stream;
}
```

onCancel이 Future를 반환하지 않고 비동기 작업만 시작하면, cancel()의 Future는 즉시 완료되고 정리는 나중에 끝난다. 정리 대기 누락으로 인해 순서 보장이 어렵다. 정리 중 예외는 처리되지 않은 비동기 에러로 Zone에 전달되고, cancel Future는 정상 완료된다.

### 설계 D: 루프 뒤 정리

```dart
Stream<int> designD_cleanupAfterLoop(FakeResource resource, int count) async* {
  resource.open();
  for (int i = 0; i < count; i++) {
    yield i;
  }
  await resource.close();
}
```

break/first/take 시 정리 코드가 실행되지 않아 자원 누수가 발생한다. 완주 시에만 정리가 실행된다.

## 설계 비교

| 설계 | break/cancel 시 정리 | 정리 완료 대기 | 정리 예외 전파 | 완주 시 정리 | cancel 후 add | 주의점 |
|------|-------------------|--------------|--------------|----------|-----------|--------|
| A(try/finally) | 실행 | 대기함 | await for/cancel Future로 | 실행 | - | 권장 패턴 |
| B(onCancel async) | 실행 | 대기함 | cancel Future로 | 실행 (onCancel 호출) | 중단 (hasListener 확인) | onCancel은 완주 시에도 호출 |
| C(onCancel fire-forget) | 실행 | 대기 안 함 | Zone 에러로 | 실행 (onCancel 호출) | 중단 (hasListener 확인) | 정리 대기 누락, 에러 처리 불가 |
| D(루프 뒤) | 미실행 (누수) | - | - | 실행 | - | 절대 금지 |

## 헷갈리는 점

- **취소는 다음 yield에서 반영된다**: cancel()을 호출해도 본문은 즉시 멈추지 않고 다음 yield 표현식에서 종료된다. yield 다음 줄은 실행되지 않는다.

- **await 중 취소는 await 완료 후 종료된다**: 본문이 `await Future.delayed(...)` 중일 때 cancel()을 호출하면 await는 완료되고, 다음 yield에서 종료된다. await 다음 코드는 실행된다.

- **cancel()은 즉시 Future 반환**: cancel()은 호출 즉시 Future를 반환하지만, 그 Future는 finally 블록이 완료될 때까지 완료되지 않는다.

- **finally 예외는 소비자로 전파된다**: await for 안에서 break 시 finally 예외는 await for 밖에서 잡힌다. listen에서 cancel() 시 finally 예외는 cancel Future의 에러로 전파된다.

- **cancel 두 번은 같은 Future**: 같은 StreamSubscription에서 cancel()을 두 번 호출하면 identical한 Future를 반환하고, 정리는 1회만 실행된다.

- **first는 정리 완료 후 값 반환**: `await stream.first`는 첫 값을 받은 뒤 구독을 취소하고, finally가 완료된 뒤 값을 반환한다.

- **take(2)는 필요한 만큼만 평가**: take(n)은 n개를 받은 뒤 구독을 취소하므로, n+1번째 yield는 실행되지 않는다. finally는 실행된다.

- **take(0)도 본문 실행**: take(0)은 결과가 비어 있지만 본문은 실행되고 finally도 실행된다.

- **yield* 중첩 정리 순서**: outer가 `yield* inner()`로 inner를 위임하면, inner의 finally가 먼저, outer의 finally가 나중에 실행된다.

- **listen 전에는 본문 미실행**: `async*` 스트림은 listen(또는 await for)하기 전까지 본문을 실행하지 않는다.

- **같은 스트림 두 번 listen**: `async*` 스트림은 single-subscription이므로 두 번 listen하면 StateError가 발생한다.

- **onCancel은 완주 시에도 호출된다**: StreamController의 onCancel은 cancel() 호출 시뿐만 아니라 완주 시(close 후 구독 정리 시)에도 호출된다. 따라서 onCancel 하나에서 정리를 처리할 수 있다.

- **onCancel이 Future를 반환하지 않으면 대기하지 않는다**: onCancel에서 `resource.close().then(...)` 형태로 작성하면 cancel()의 Future는 정리 완료를 기다리지 않는다. `async { await resource.close(); }` 형태로 작성해야 대기한다.

- **onCancel fire-and-forget의 에러는 Zone으로**: onCancel에서 Future를 반환하지 않고 에러가 발생하면, cancel Future는 정상 완료되고 에러는 처리되지 않은 비동기 에러로 현재 Zone에 전달된다. runZonedGuarded로 잡을 수 있지만 cancel()을 호출한 쪽에서는 알 수 없다.

- **cancel 후에도 add는 계속된다**: StreamController의 생산자 루프는 cancel 후에도 계속 실행된다. hasListener를 확인하여 취소 시 루프를 멈춰야 불필요한 작업을 피할 수 있다.

## 한계

- **Isolate 사이 취소는 다루지 않는다**: 이 예제는 단일 Isolate 환경에서 테스트되었다. Isolate 사이의 스트림 취소나 SendPort/ReceivePort 통신은 범위 밖이다.

- **실제 시간 지연은 최소화한다**: 테스트는 `Future.delayed`를 사용하지만 최소한의 지연(10~30ms)만 사용한다. 실제 네트워크 호출이나 파일 I/O는 테스트하지 않는다.

- **Dart SDK 구현에 의존한다**: take(0)의 동작은 Dart SDK 구현 세부사항이므로, Dart 버전에 따라 다를 수 있다. 이 예제는 Dart 3.14.0에서 확인되었다.

- **다루지 않는 것**: cancelOnError, onDone 콜백 순서, broadcast 버퍼, StreamBuilder/Flutter 위젯, 외부 패키지는 범위 밖이다. 순수 Dart만 사용한다.

- **FakeResource는 테스트용이다**: 실제 파일이나 네트워크 자원이 아니라 open/close 횟수를 셈하는 가짜 자원이다. 실제 자원 정리 패턴은 이를 참고하되 실제 환경에 맞게 조정해야 한다.
