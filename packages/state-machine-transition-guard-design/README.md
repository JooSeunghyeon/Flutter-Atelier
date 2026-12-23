# 상태 머신 전이·가드·재진입 설계 비교

주문/결제/업로드 같은 워크플로에서 `enum` + `switch`로 전이를 직접 돌리면, 무효 전이가 조용히 무시되고, 훅 예외 시 상태가 이미 바뀐 채 남으며(부분 커밋), 리스너 안의 `dispatch`가 바깥 전이의 남은 알림·감사 로그보다 먼저 끝나 관찰 순서가 뒤집힌다. 이 패키지는 그 지점을 재현하고, 선언적 전이 테이블·가드, 원자적 `beforeCommit` + FIFO 재진입 큐, sealed `TransitionOutcome` + `dryRun` 설계를 비교한다.

## 실행 방법

```bash
# 테스트 실행
dart run test/state_machine_test.dart

# 데모 실행
dart run src/state_machine_demo.dart

# 성능 비교 (환경 의존 시간)
dart run src/state_machine_benchmark.dart
```

## 파일 구성

### src/

- `naive_switch_state_machine.dart`: 재현 A. mutable enum/switch + onExit/onEnter, 무효 무시·부분 커밋·재진입 순서 역전
- `guarded_table_state_machine.dart`: 설계 B. `(from, event) -> (to, guard?)` 테이블, 불법/가드 거절 구분, 재진입 `StateError`
- `queued_atomic_state_machine.dart`: 설계 C. 원자 `beforeCommit` + FIFO 재진입 큐 + 리스너 스냅샷·에러 격리 + `maxQueueDepth`
- `sealed_workflow_state_machine.dart`: 설계 D. sealed `TransitionOutcome` 5종, `canDispatch`/`dryRun`, 불변 audit
- `state_machine_demo.dart`: A/B/C/D 관찰 결과를 한국어 한 줄로 출력
- `state_machine_benchmark.dart`: 약 100,000 전이 throughput 비교 (환경 의존)

### test/

- `state_machine_test.dart`: 재현과 설계의 성공/실패/경계 테스트 45개

## 재현 결과

### Naive switch (A)

- 테이블에 없는 `(from, event)`는 `null`로 해석되어 상태·version·audit이 그대로다 (조용한 무시).
- `onEnter`/`onExit`가 던지기 전에 `state`와 `version`을 먼저 바꾸므로, 훅 실패 후에도 상태는 이미 전이된 값이다. audit/리스너는 도달하지 않아 불일치가 남는다.
- 리스너가 `dispatch`를 다시 호출하면 안쪽 전이가 즉시 끝까지 실행된다. 바깥 전이의 남은 리스너와 audit보다 안쪽 상태가 먼저 보인다.

### Guarded table (B)

- 테이블 미스와 `guard == false`를 각각 illegal / guardRejected로 구분한다.
- 가드는 상태 변경 전에 평가된다. 가드가 던지면 상태·version·audit은 변하지 않는다.
- 전이 중 재진입 `dispatch`는 `StateError`로 거절한다. 따라오는 이벤트를 리스너에서 바로 넣을 수 없다.
- `onCommit`이 상태 변경 뒤에 있으면, 훅 실패 시 상태는 이미 바뀐 채다 (부분 커밋 정책은 호출자가 따로 정해야 한다).

### Queued atomic (C)

- `beforeCommit`이 던지면 state/version/audit이 전혀 바뀌지 않는다 (원자 롤백).
- 전이 중 `dispatch`는 FIFO 큐에 들어가, 바깥 커밋·audit·스냅샷 리스너 알림이 끝난 뒤에만 순서대로 비워진다.
- 알림 중 리스너 추가/제거는 스냅샷 덕분에 `ConcurrentModificationError`가 나지 않는다.
- `onListenerError`가 있으면 리스너 예외를 격리하고 나머지를 계속 호출한다.
- `maxQueueDepth`를 넘기면 overflow 결과를 돌려주고 안전하게 멈춘다.

### Sealed workflow (D)

- `TransitionApplied` / `TransitionInvalid` / `TransitionGuardRejected` / `TransitionHookFailed` / `TransitionQueueOverflow`를 sealed로 두어 `switch`가 망라적이다.
- `canDispatch`와 `dryRun`은 상태·version·리스너·audit을 건드리지 않는다. `dryRun`은 `beforeCommit`도 호출하지 않는다.
- `auditLog`는 `List.unmodifiable`이라 외부 `add`가 `UnsupportedError`를 낸다.

## 설계 비교

| 설계 | 무효 전이 | 훅 실패 | 재진입 dispatch | 관찰 순서 | 호출자 결과 타입 |
|------|-----------|---------|-----------------|-----------|------------------|
| A. NaiveSwitch | 조용히 무시 | 부분 커밋 | 즉시 실행(역전) | 안쪽이 먼저 | void / 예외 |
| B. GuardedTable | illegal 명시 | onCommit 후는 부분 커밋 | StateError | 재진입 불가 | 결과 객체 |
| C. QueuedAtomic | illegal 명시 | beforeCommit 원자 롤백 | FIFO 큐 | 바깥→큐 순 | 결과 객체 |
| D. SealedWorkflow | TransitionInvalid | TransitionHookFailed + 롤백 | FIFO / overflow | 바깥→큐 순 | sealed outcome |

## 데모 출력 예시

```
=== 재현 A: Naive switch state machine ===

무효 전이 무시 후 상태 유지: true, audit=0
훅 예외 후 부분 커밋: state=OrderState.uploading, version=1, audit=0, error=true
재진입 순서 역전 관찰: [OrderState.uploading, OrderState.completed] / audit=[OrderState.completed, OrderState.uploading]

=== 설계 B: Guarded transition table ===

불법 전이: true, 가드 거절: true, 상태 유지=true
재진입 dispatch는 StateError: true

=== 설계 C: Queued atomic state machine ===

FIFO 큐 순서 보존: [OrderState.uploading, OrderState.completed] / audit=[OrderState.uploading, OrderState.completed]
원자 롤백: kind=AtomicResultKind.hookFailed, state=OrderState.paid, version=0, audit=0

=== 설계 D: Sealed workflow outcomes ===

dryRun 무부수효과: canPay=true, preview=TransitionApplied<...>, state=OrderState.pendingPayment, version=0, audit=0
sealed exhaustive 매칭: applied->OrderState.paid, audit immutable=true
```

## 벤치마크 (대략)

측정 환경: Linux x86_64, Dart SDK 3.14.5 (stable) VM. 전이 100,000회, 짧은 워밍업 후 wall-clock.

- A Naive (no listener): 대략 0.11 us/op
- A Naive (with listener): 대략 0.14 us/op
- B Guarded table: 대략 0.17 us/op
- C Queued atomic (no reentry): 대략 0.43 us/op
- C Queued atomic (1 reentrant FIFO drain / outer): 대략 0.68 us/op
- D Sealed workflow: 대략 0.33 us/op

수치는 환경 의존이므로 대략 값만 적는다. 웹(dart2js) 결과는 다루지 않는다.

## 헷갈리는 점

### 부분 커밋 vs 원자 롤백

상태를 먼저 바꾸고 훅을 부르면 훅 실패 시 “실패했는데 상태는 성공”이 된다. `beforeCommit`을 커밋 전에 두고 예외 시 아무 것도 쓰지 않으면 롤백이 된다.

### 재진입 순서

즉시 재진입은 스택처럼 안쪽이 먼저 끝난다. 큐(trampoline)는 바깥 알림이 끝난 뒤 FIFO로 이어서, 관찰·audit 순서가 안정적이다.

### dryRun과 beforeCommit

`dryRun`이 `beforeCommit`까지 실행하면 순수 시뮬레이션이 깨진다. 가드/테이블만 보고, 실제 부수 효과 훅은 `dispatch`에서만 돈다.

## 확인한 Dart 버전

- Dart SDK version: 3.14.5 (stable): 테스트 45개 모두 통과, 데모·벤치마크 실행
