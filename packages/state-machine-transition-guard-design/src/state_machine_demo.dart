import 'guarded_table_state_machine.dart';
import 'naive_switch_state_machine.dart';
import 'queued_atomic_state_machine.dart';
import 'sealed_workflow_state_machine.dart';

enum OrderState {
  draft,
  pendingPayment,
  paid,
  uploading,
  completed,
  cancelled,
  failed,
}

enum OrderEvent {
  submit,
  pay,
  startUpload,
  finishUpload,
  cancel,
  fail,
  refresh,
}

void main() {
  print('=== 재현 A: Naive switch state machine ===\n');
  demonstrateNaive();

  print('\n=== 설계 B: Guarded transition table ===\n');
  demonstrateGuarded();

  print('\n=== 설계 C: Queued atomic state machine ===\n');
  demonstrateQueuedAtomic();

  print('\n=== 설계 D: Sealed workflow outcomes ===\n');
  demonstrateSealed();
}

void demonstrateNaive() {
  final NaiveSwitchStateMachine<OrderState, OrderEvent> machine =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        resolve: _naiveResolve,
        onEnter: (OrderState from, OrderEvent event, OrderState to) {
          if (to == OrderState.failed) {
            throw StateError('enter-failed');
          }
        },
      );
  machine.dispatch(OrderEvent.fail);
  print(
    '무효 전이 무시 후 상태 유지: ${machine.state == OrderState.draft}, '
    'audit=${machine.auditLog.length}',
  );
  Object? hookError;
  final NaiveSwitchStateMachine<OrderState, OrderEvent> partial =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        resolve: _naiveResolve,
        onEnter: (OrderState from, OrderEvent event, OrderState to) {
          throw StateError('hook-boom');
        },
      );
  try {
    partial.dispatch(OrderEvent.startUpload);
  } catch (error) {
    hookError = error;
  }
  print(
    '훅 예외 후 부분 커밋: state=${partial.state}, version=${partial.version}, '
    'audit=${partial.auditLog.length}, error=${hookError is StateError}',
  );
  final List<OrderState> observed = <OrderState>[];
  final NaiveSwitchStateMachine<OrderState, OrderEvent> reentrant =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        resolve: _naiveResolve,
      );
  reentrant.addListener((OrderState state) {
    observed.add(state);
    if (state == OrderState.uploading) {
      reentrant.dispatch(OrderEvent.finishUpload);
    }
  });
  reentrant.dispatch(OrderEvent.startUpload);
  print(
    '재진입 순서 역전 관찰: $observed / '
    'audit=${reentrant.auditLog.map((NaiveAuditEntry<OrderState, OrderEvent> e) => e.to).toList()}',
  );
}

void demonstrateGuarded() {
  final GuardedTableStateMachine<OrderState, OrderEvent> machine =
      _buildGuarded(balanceOk: false);
  final GuardedDispatchResult<OrderState, OrderEvent> illegal =
      machine.dispatch(OrderEvent.finishUpload);
  final GuardedDispatchResult<OrderState, OrderEvent> rejected =
      machine.dispatch(OrderEvent.pay);
  print(
    '불법 전이: ${illegal.rejectKind == GuardedRejectKind.illegal}, '
    '가드 거절: ${rejected.rejectKind == GuardedRejectKind.guardRejected}, '
    '상태 유지=${machine.state == OrderState.pendingPayment}',
  );
  Object? reentrantError;
  final GuardedTableStateMachine<OrderState, OrderEvent> ok =
      _buildGuarded(balanceOk: true);
  ok.addListener((OrderState _) {
    try {
      ok.dispatch(OrderEvent.cancel);
    } catch (error) {
      reentrantError = error;
    }
  });
  ok.dispatch(OrderEvent.pay);
  print('재진입 dispatch는 StateError: ${reentrantError is StateError}');
}

void demonstrateQueuedAtomic() {
  final List<OrderState> observed = <OrderState>[];
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      _buildQueued();
  machine.addListener((OrderState state) {
    observed.add(state);
    if (state == OrderState.uploading) {
      machine.dispatch(OrderEvent.finishUpload);
    }
  });
  machine.dispatch(OrderEvent.startUpload);
  print(
    'FIFO 큐 순서 보존: $observed / '
    'audit=${machine.auditLog.map((AtomicAuditEntry<OrderState, OrderEvent> e) => e.to).toList()}',
  );
  final QueuedAtomicStateMachine<OrderState, OrderEvent> atomic =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        transitions: <(OrderState, OrderEvent), AtomicTransitionSpec<OrderState, OrderEvent>>{
          (OrderState.paid, OrderEvent.startUpload): AtomicTransitionSpec<OrderState, OrderEvent>(
            to: OrderState.uploading,
            beforeCommit: (OrderState from, OrderEvent event, OrderState to) {
              throw StateError('before-commit-fail');
            },
          ),
        },
      );
  final AtomicDispatchResult<OrderState, OrderEvent> failed =
      atomic.dispatch(OrderEvent.startUpload);
  print(
    '원자 롤백: kind=${failed.kind}, state=${atomic.state}, '
    'version=${atomic.version}, audit=${atomic.auditLog.length}',
  );
}

void demonstrateSealed() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      _buildSealed(balanceOk: true);
  final bool canPay = machine.canDispatch(OrderEvent.pay);
  final TransitionOutcome<OrderState, OrderEvent> preview =
      machine.dryRun(OrderEvent.pay);
  print(
    'dryRun 무부수효과: canPay=$canPay, preview=${preview.runtimeType}, '
    'state=${machine.state}, version=${machine.version}, audit=${machine.auditLog.length}',
  );
  final TransitionOutcome<OrderState, OrderEvent> applied =
      machine.dispatch(OrderEvent.pay);
  final String label = switch (applied) {
    TransitionApplied<OrderState, OrderEvent>(:final OrderState to) =>
      'applied->$to',
    TransitionInvalid<OrderState, OrderEvent>() => 'invalid',
    TransitionGuardRejected<OrderState, OrderEvent>() => 'guardRejected',
    TransitionHookFailed<OrderState, OrderEvent>() => 'hookFailed',
    TransitionQueueOverflow<OrderState, OrderEvent>() => 'queueOverflow',
  };
  print('sealed exhaustive 매칭: $label, audit immutable=${_isAuditImmutable(machine)}');
}

bool _isAuditImmutable(SealedWorkflowStateMachine<OrderState, OrderEvent> machine) {
  try {
    machine.auditLog.add(
      const WorkflowAuditEntry<OrderState, OrderEvent>(
        from: OrderState.draft,
        event: OrderEvent.submit,
        to: OrderState.pendingPayment,
        version: 1,
      ),
    );
    return false;
  } on UnsupportedError {
    return true;
  }
}

OrderState? _naiveResolve(OrderState from, OrderEvent event) {
  switch ((from, event)) {
    case (OrderState.draft, OrderEvent.submit):
      return OrderState.pendingPayment;
    case (OrderState.pendingPayment, OrderEvent.pay):
      return OrderState.paid;
    case (OrderState.paid, OrderEvent.startUpload):
      return OrderState.uploading;
    case (OrderState.uploading, OrderEvent.finishUpload):
      return OrderState.completed;
    case (OrderState.draft, OrderEvent.fail):
      return null;
    case (_, OrderEvent.cancel):
      return OrderState.cancelled;
    default:
      return null;
  }
}

GuardedTableStateMachine<OrderState, OrderEvent> _buildGuarded({
  required bool balanceOk,
}) {
  return GuardedTableStateMachine<OrderState, OrderEvent>(
    initialState: OrderState.pendingPayment,
    transitions: <(OrderState, OrderEvent), TransitionSpec<OrderState, OrderEvent>>{
      (OrderState.pendingPayment, OrderEvent.pay): TransitionSpec<OrderState, OrderEvent>(
        to: OrderState.paid,
        guard: (OrderState from, OrderEvent event) => balanceOk,
      ),
      (OrderState.paid, OrderEvent.cancel): const TransitionSpec<OrderState, OrderEvent>(
        to: OrderState.cancelled,
      ),
    },
  );
}

QueuedAtomicStateMachine<OrderState, OrderEvent> _buildQueued() {
  return QueuedAtomicStateMachine<OrderState, OrderEvent>(
    initialState: OrderState.paid,
    transitions: <(OrderState, OrderEvent), AtomicTransitionSpec<OrderState, OrderEvent>>{
      (OrderState.paid, OrderEvent.startUpload): const AtomicTransitionSpec<OrderState, OrderEvent>(
        to: OrderState.uploading,
      ),
      (OrderState.uploading, OrderEvent.finishUpload):
          const AtomicTransitionSpec<OrderState, OrderEvent>(
            to: OrderState.completed,
          ),
    },
  );
}

SealedWorkflowStateMachine<OrderState, OrderEvent> _buildSealed({
  required bool balanceOk,
}) {
  return SealedWorkflowStateMachine<OrderState, OrderEvent>(
    initialState: OrderState.pendingPayment,
    transitions: <(OrderState, OrderEvent), WorkflowTransitionSpec<OrderState, OrderEvent>>{
      (OrderState.pendingPayment, OrderEvent.pay): WorkflowTransitionSpec<OrderState, OrderEvent>(
        to: OrderState.paid,
        guard: (OrderState from, OrderEvent event) => balanceOk,
      ),
      (OrderState.paid, OrderEvent.startUpload):
          const WorkflowTransitionSpec<OrderState, OrderEvent>(
            to: OrderState.uploading,
          ),
    },
  );
}
