import 'dart:io';

import '../src/guarded_table_state_machine.dart';
import '../src/naive_switch_state_machine.dart';
import '../src/queued_atomic_state_machine.dart';
import '../src/sealed_workflow_state_machine.dart';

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
  final List<(String, void Function())> tests = <(String, void Function())>[
    ('testNaiveSilentInvalidTransition', testNaiveSilentInvalidTransition),
    ('testNaiveValidTransitionMutatesState', testNaiveValidTransitionMutatesState),
    ('testNaivePartialCommitOnHookThrow', testNaivePartialCommitOnHookThrow),
    ('testNaivePartialCommitSkipsAuditAndLaterListeners', testNaivePartialCommitSkipsAuditAndLaterListeners),
    ('testNaiveReentrantOrderInversionInObservers', testNaiveReentrantOrderInversionInObservers),
    ('testNaiveReentrantAuditRecordsInnerBeforeOuter', testNaiveReentrantAuditRecordsInnerBeforeOuter),
    ('testNaiveCancelFromMultipleStates', testNaiveCancelFromMultipleStates),
    ('testGuardedValidTransition', testGuardedValidTransition),
    ('testGuardedIllegalTransitionRejection', testGuardedIllegalTransitionRejection),
    ('testGuardedGuardFalseRejection', testGuardedGuardFalseRejection),
    ('testGuardedGuardThrowPropagatesWithoutMutation', testGuardedGuardThrowPropagatesWithoutMutation),
    ('testGuardedReentrantDispatchThrowsStateError', testGuardedReentrantDispatchThrowsStateError),
    ('testGuardedPostCommitHookThrowLeavesMutatedState', testGuardedPostCommitHookThrowLeavesMutatedState),
    ('testGuardedIllegalDoesNotTouchVersionOrAudit', testGuardedIllegalDoesNotTouchVersionOrAudit),
    ('testGuardedDistinguishIllegalAndGuardRejected', testGuardedDistinguishIllegalAndGuardRejected),
    ('testQueuedAtomicValidTransition', testQueuedAtomicValidTransition),
    ('testQueuedAtomicRollbackOnBeforeCommitThrow', testQueuedAtomicRollbackOnBeforeCommitThrow),
    ('testQueuedAtomicFifoTwoDeep', testQueuedAtomicFifoTwoDeep),
    ('testQueuedAtomicFifoThreeDeep', testQueuedAtomicFifoThreeDeep),
    ('testQueuedAtomicListenerSnapshotAddDuringNotify', testQueuedAtomicListenerSnapshotAddDuringNotify),
    ('testQueuedAtomicListenerSnapshotRemoveDuringNotify', testQueuedAtomicListenerSnapshotRemoveDuringNotify),
    ('testQueuedAtomicListenerErrorIsolation', testQueuedAtomicListenerErrorIsolation),
    ('testQueuedAtomicListenerErrorRethrowsWithoutHandler', testQueuedAtomicListenerErrorRethrowsWithoutHandler),
    ('testQueuedAtomicMaxQueueDepthOverflow', testQueuedAtomicMaxQueueDepthOverflow),
    ('testQueuedAtomicSelfTransition', testQueuedAtomicSelfTransition),
    ('testQueuedAtomicIllegalNoMutation', testQueuedAtomicIllegalNoMutation),
    ('testQueuedAtomicGuardRejectedNoMutation', testQueuedAtomicGuardRejectedNoMutation),
    ('testQueuedAtomicNegativeMaxQueueDepthThrows', testQueuedAtomicNegativeMaxQueueDepthThrows),
    ('testQueuedAtomicEnqueuedResultDuringReentry', testQueuedAtomicEnqueuedResultDuringReentry),
    ('testSealedAppliedOutcome', testSealedAppliedOutcome),
    ('testSealedInvalidOutcome', testSealedInvalidOutcome),
    ('testSealedGuardRejectedOutcome', testSealedGuardRejectedOutcome),
    ('testSealedHookFailedOutcome', testSealedHookFailedOutcome),
    ('testSealedQueueOverflowOutcome', testSealedQueueOverflowOutcome),
    ('testSealedExhaustiveSwitchAllFiveVariants', testSealedExhaustiveSwitchAllFiveVariants),
    ('testSealedCanDispatchTrueAndFalse', testSealedCanDispatchTrueAndFalse),
    ('testSealedDryRunZeroSideEffects', testSealedDryRunZeroSideEffects),
    ('testSealedDryRunDoesNotRunBeforeCommit', testSealedDryRunDoesNotRunBeforeCommit),
    ('testSealedImmutableAuditLog', testSealedImmutableAuditLog),
    ('testSealedFifoQueueOrder', testSealedFifoQueueOrder),
    ('testSealedGuardThrowBecomesHookFailedOnDryRun', testSealedGuardThrowBecomesHookFailedOnDryRun),
    ('testSealedCanDispatchIgnoresQueueState', testSealedCanDispatchIgnoresQueueState),
    ('testNaiveListenerSeesMutatedState', testNaiveListenerSeesMutatedState),
    ('testGuardedTableAllowsSelfTransition', testGuardedTableAllowsSelfTransition),
    ('testQueuedAtomicVersionIncrementsPerApplied', testQueuedAtomicVersionIncrementsPerApplied),
  ];

  int passed = 0;
  int failed = 0;
  for (final (String, void Function()) test in tests) {
    try {
      test.$2();
      passed++;
      print('✓ ${test.$1}');
    } catch (error, stackTrace) {
      failed++;
      print('✗ ${test.$1}: $error');
      print('  $stackTrace');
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
    case (_, OrderEvent.cancel):
      return OrderState.cancelled;
    case (OrderState.paid, OrderEvent.refresh):
      return OrderState.paid;
    default:
      return null;
  }
}

Map<(OrderState, OrderEvent), TransitionSpec<OrderState, OrderEvent>> _guardedTable({
  bool Function(OrderState from, OrderEvent event)? payGuard,
  void Function(OrderState from, OrderEvent event, OrderState to)? onCommit,
}) {
  return <(OrderState, OrderEvent), TransitionSpec<OrderState, OrderEvent>>{
    (OrderState.draft, OrderEvent.submit): const TransitionSpec<OrderState, OrderEvent>(
      to: OrderState.pendingPayment,
    ),
    (OrderState.pendingPayment, OrderEvent.pay): TransitionSpec<OrderState, OrderEvent>(
      to: OrderState.paid,
      guard: payGuard,
      onCommit: onCommit,
    ),
    (OrderState.paid, OrderEvent.startUpload): const TransitionSpec<OrderState, OrderEvent>(
      to: OrderState.uploading,
    ),
    (OrderState.uploading, OrderEvent.finishUpload):
        const TransitionSpec<OrderState, OrderEvent>(
          to: OrderState.completed,
        ),
    (OrderState.paid, OrderEvent.cancel): const TransitionSpec<OrderState, OrderEvent>(
      to: OrderState.cancelled,
    ),
    (OrderState.paid, OrderEvent.refresh): const TransitionSpec<OrderState, OrderEvent>(
      to: OrderState.paid,
    ),
  };
}

Map<(OrderState, OrderEvent), AtomicTransitionSpec<OrderState, OrderEvent>> _atomicTable({
  bool Function(OrderState from, OrderEvent event)? payGuard,
  void Function(OrderState from, OrderEvent event, OrderState to)? beforeCommit,
}) {
  return <(OrderState, OrderEvent), AtomicTransitionSpec<OrderState, OrderEvent>>{
    (OrderState.draft, OrderEvent.submit): const AtomicTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.pendingPayment,
    ),
    (OrderState.pendingPayment, OrderEvent.pay): AtomicTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.paid,
      guard: payGuard,
      beforeCommit: beforeCommit,
    ),
    (OrderState.paid, OrderEvent.startUpload): const AtomicTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.uploading,
    ),
    (OrderState.uploading, OrderEvent.finishUpload):
        const AtomicTransitionSpec<OrderState, OrderEvent>(
          to: OrderState.completed,
        ),
    (OrderState.completed, OrderEvent.refresh): const AtomicTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.completed,
    ),
    (OrderState.paid, OrderEvent.refresh): const AtomicTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.paid,
    ),
    (OrderState.uploading, OrderEvent.fail): const AtomicTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.failed,
    ),
    (OrderState.failed, OrderEvent.cancel): const AtomicTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.cancelled,
    ),
  };
}

Map<(OrderState, OrderEvent), WorkflowTransitionSpec<OrderState, OrderEvent>> _sealedTable({
  bool Function(OrderState from, OrderEvent event)? payGuard,
  void Function(OrderState from, OrderEvent event, OrderState to)? beforeCommit,
}) {
  return <(OrderState, OrderEvent), WorkflowTransitionSpec<OrderState, OrderEvent>>{
    (OrderState.draft, OrderEvent.submit): const WorkflowTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.pendingPayment,
    ),
    (OrderState.pendingPayment, OrderEvent.pay): WorkflowTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.paid,
      guard: payGuard,
      beforeCommit: beforeCommit,
    ),
    (OrderState.paid, OrderEvent.startUpload): const WorkflowTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.uploading,
    ),
    (OrderState.uploading, OrderEvent.finishUpload):
        const WorkflowTransitionSpec<OrderState, OrderEvent>(
          to: OrderState.completed,
        ),
    (OrderState.uploading, OrderEvent.fail): const WorkflowTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.failed,
    ),
    (OrderState.failed, OrderEvent.cancel): const WorkflowTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.cancelled,
    ),
    (OrderState.paid, OrderEvent.refresh): const WorkflowTransitionSpec<OrderState, OrderEvent>(
      to: OrderState.paid,
    ),
  };
}

void testNaiveSilentInvalidTransition() {
  final NaiveSwitchStateMachine<OrderState, OrderEvent> machine =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        resolve: _naiveResolve,
      );
  machine.dispatch(OrderEvent.finishUpload);
  _assert(machine.state == OrderState.draft, 'invalid should be ignored');
  _assert(machine.version == 0, 'version stays 0');
  _assert(machine.auditLog.isEmpty, 'no audit on silent ignore');
}

void testNaiveValidTransitionMutatesState() {
  final NaiveSwitchStateMachine<OrderState, OrderEvent> machine =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        resolve: _naiveResolve,
      );
  machine.dispatch(OrderEvent.submit);
  _assert(machine.state == OrderState.pendingPayment, 'submit moves to pending');
  _assert(machine.version == 1, 'version increments');
  _assert(machine.auditLog.length == 1, 'audit recorded');
}

void testNaivePartialCommitOnHookThrow() {
  final NaiveSwitchStateMachine<OrderState, OrderEvent> machine =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        resolve: _naiveResolve,
        onEnter: (OrderState from, OrderEvent event, OrderState to) {
          throw StateError('enter-failed');
        },
      );
  Object? error;
  try {
    machine.dispatch(OrderEvent.startUpload);
  } catch (caught) {
    error = caught;
  }
  _assert(error is StateError, 'hook throw surfaces');
  _assert(machine.state == OrderState.uploading, 'state already mutated');
  _assert(machine.version == 1, 'version already incremented');
  _assert(machine.auditLog.isEmpty, 'audit skipped after hook throw');
}

void testNaivePartialCommitSkipsAuditAndLaterListeners() {
  int listenerCalls = 0;
  final NaiveSwitchStateMachine<OrderState, OrderEvent> machine =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        resolve: _naiveResolve,
        onExit: (OrderState from, OrderEvent event, OrderState to) {
          throw StateError('exit-failed');
        },
      );
  machine.addListener((OrderState _) {
    listenerCalls++;
  });
  try {
    machine.dispatch(OrderEvent.startUpload);
  } catch (_) {}
  _assert(listenerCalls == 0, 'listeners not reached after hook throw');
  _assert(machine.auditLog.isEmpty, 'audit not written');
}

void testNaiveReentrantOrderInversionInObservers() {
  final List<OrderState> observed = <OrderState>[];
  final NaiveSwitchStateMachine<OrderState, OrderEvent> machine =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        resolve: _naiveResolve,
      );
  machine.addListener((OrderState state) {
    observed.add(state);
    if (state == OrderState.uploading) {
      machine.dispatch(OrderEvent.finishUpload);
    }
  });
  machine.addListener((OrderState state) {
    observed.add(state);
  });
  machine.dispatch(OrderEvent.startUpload);
  _assert(
    observed.length >= 3,
    'outer remaining + inner notifications expected',
  );
  _assert(observed[0] == OrderState.uploading, 'first observer sees uploading');
  _assert(observed[1] == OrderState.completed, 'inner completed before outer remaining');
  _assert(observed[2] == OrderState.completed, 'outer remaining sees completed');
  _assert(machine.state == OrderState.completed, 'final state completed');
}

void testNaiveReentrantAuditRecordsInnerBeforeOuter() {
  final NaiveSwitchStateMachine<OrderState, OrderEvent> machine =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        resolve: _naiveResolve,
      );
  machine.addListener((OrderState state) {
    if (state == OrderState.uploading) {
      machine.dispatch(OrderEvent.finishUpload);
    }
  });
  machine.dispatch(OrderEvent.startUpload);
  _assert(machine.auditLog.length == 2, 'two audits');
  _assert(machine.auditLog[0].to == OrderState.completed, 'inner audit first');
  _assert(machine.auditLog[1].to == OrderState.uploading, 'outer audit second');
}

void testNaiveCancelFromMultipleStates() {
  final NaiveSwitchStateMachine<OrderState, OrderEvent> machine =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        resolve: _naiveResolve,
      );
  machine.dispatch(OrderEvent.cancel);
  _assert(machine.state == OrderState.cancelled, 'cancel works');
}

void testGuardedValidTransition() {
  final GuardedTableStateMachine<OrderState, OrderEvent> machine =
      GuardedTableStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _guardedTable(),
      );
  final GuardedDispatchResult<OrderState, OrderEvent> result =
      machine.dispatch(OrderEvent.submit);
  _assert(result.isApplied, 'applied');
  _assert(machine.state == OrderState.pendingPayment, 'state updated');
  _assert(machine.version == 1, 'version 1');
}

void testGuardedIllegalTransitionRejection() {
  final GuardedTableStateMachine<OrderState, OrderEvent> machine =
      GuardedTableStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _guardedTable(),
      );
  final GuardedDispatchResult<OrderState, OrderEvent> result =
      machine.dispatch(OrderEvent.pay);
  _assert(!result.isApplied, 'not applied');
  _assert(result.rejectKind == GuardedRejectKind.illegal, 'illegal');
  _assert(machine.state == OrderState.draft, 'unchanged');
}

void testGuardedGuardFalseRejection() {
  final GuardedTableStateMachine<OrderState, OrderEvent> machine =
      GuardedTableStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        transitions: _guardedTable(
          payGuard: (OrderState from, OrderEvent event) => false,
        ),
      );
  final GuardedDispatchResult<OrderState, OrderEvent> result =
      machine.dispatch(OrderEvent.pay);
  _assert(result.rejectKind == GuardedRejectKind.guardRejected, 'guard rejected');
  _assert(machine.state == OrderState.pendingPayment, 'unchanged');
  _assert(machine.auditLog.isEmpty, 'no audit');
}

void testGuardedGuardThrowPropagatesWithoutMutation() {
  final GuardedTableStateMachine<OrderState, OrderEvent> machine =
      GuardedTableStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        transitions: _guardedTable(
          payGuard: (OrderState from, OrderEvent event) {
            throw FormatException('guard-boom');
          },
        ),
      );
  Object? error;
  try {
    machine.dispatch(OrderEvent.pay);
  } catch (caught) {
    error = caught;
  }
  _assert(error is FormatException, 'guard throw propagates');
  _assert(machine.state == OrderState.pendingPayment, 'no mutation');
  _assert(machine.version == 0, 'version unchanged');
  _assert(!machine.isDispatching, 'flag cleared in finally');
}

void testGuardedReentrantDispatchThrowsStateError() {
  final GuardedTableStateMachine<OrderState, OrderEvent> machine =
      GuardedTableStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _guardedTable(),
      );
  Object? error;
  machine.addListener((OrderState _) {
    try {
      machine.dispatch(OrderEvent.pay);
    } catch (caught) {
      error = caught;
    }
  });
  machine.dispatch(OrderEvent.submit);
  _assert(error is StateError, 'reentrant rejected');
  _assert(machine.state == OrderState.pendingPayment, 'outer applied once');
}

void testGuardedPostCommitHookThrowLeavesMutatedState() {
  final GuardedTableStateMachine<OrderState, OrderEvent> machine =
      GuardedTableStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        transitions: _guardedTable(
          onCommit: (OrderState from, OrderEvent event, OrderState to) {
            throw StateError('post-commit');
          },
        ),
      );
  Object? error;
  try {
    machine.dispatch(OrderEvent.pay);
  } catch (caught) {
    error = caught;
  }
  _assert(error is StateError, 'post-commit throw');
  _assert(machine.state == OrderState.paid, 'already mutated (trade-off)');
  _assert(machine.auditLog.isEmpty, 'audit after onCommit not reached');
}

void testGuardedIllegalDoesNotTouchVersionOrAudit() {
  final GuardedTableStateMachine<OrderState, OrderEvent> machine =
      GuardedTableStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _guardedTable(),
      );
  machine.dispatch(OrderEvent.finishUpload);
  _assert(machine.version == 0, 'version 0');
  _assert(machine.auditLog.isEmpty, 'audit empty');
}

void testGuardedDistinguishIllegalAndGuardRejected() {
  final GuardedTableStateMachine<OrderState, OrderEvent> machine =
      GuardedTableStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        transitions: _guardedTable(
          payGuard: (OrderState from, OrderEvent event) => false,
        ),
      );
  final GuardedDispatchResult<OrderState, OrderEvent> illegal =
      machine.dispatch(OrderEvent.startUpload);
  final GuardedDispatchResult<OrderState, OrderEvent> rejected =
      machine.dispatch(OrderEvent.pay);
  _assert(illegal.rejectKind == GuardedRejectKind.illegal, 'illegal kind');
  _assert(rejected.rejectKind == GuardedRejectKind.guardRejected, 'guard kind');
  _assert(illegal.rejectKind != rejected.rejectKind, 'kinds differ');
}

void testQueuedAtomicValidTransition() {
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _atomicTable(),
      );
  final AtomicDispatchResult<OrderState, OrderEvent> result =
      machine.dispatch(OrderEvent.submit);
  _assert(result.isApplied, 'applied');
  _assert(machine.state == OrderState.pendingPayment, 'pending');
}

void testQueuedAtomicRollbackOnBeforeCommitThrow() {
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        transitions: _atomicTable(
          beforeCommit: (OrderState from, OrderEvent event, OrderState to) {
            throw StateError('before-commit');
          },
        ),
      );
  final AtomicDispatchResult<OrderState, OrderEvent> result =
      machine.dispatch(OrderEvent.pay);
  _assert(result.kind == AtomicResultKind.hookFailed, 'hook failed');
  _assert(machine.state == OrderState.pendingPayment, 'state unchanged');
  _assert(machine.version == 0, 'version unchanged');
  _assert(machine.auditLog.isEmpty, 'audit unchanged');
}

void testQueuedAtomicFifoTwoDeep() {
  final List<OrderState> observed = <OrderState>[];
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        transitions: _atomicTable(),
      );
  machine.addListener((OrderState state) {
    observed.add(state);
    if (state == OrderState.uploading) {
      machine.dispatch(OrderEvent.finishUpload);
    }
  });
  machine.dispatch(OrderEvent.startUpload);
  _assert(observed.length == 2, 'two notifications');
  _assert(observed[0] == OrderState.uploading, 'outer first');
  _assert(observed[1] == OrderState.completed, 'queued second');
  _assert(machine.auditLog[0].to == OrderState.uploading, 'audit outer first');
  _assert(machine.auditLog[1].to == OrderState.completed, 'audit inner second');
}

void testQueuedAtomicFifoThreeDeep() {
  final List<OrderState> observed = <OrderState>[];
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        transitions: _atomicTable(),
      );
  machine.addListener((OrderState state) {
    observed.add(state);
    if (state == OrderState.uploading) {
      machine.dispatch(OrderEvent.fail);
    } else if (state == OrderState.failed) {
      machine.dispatch(OrderEvent.cancel);
    }
  });
  machine.dispatch(OrderEvent.startUpload);
  _assert(
    observed.toString() ==
        <OrderState>[
          OrderState.uploading,
          OrderState.failed,
          OrderState.cancelled,
        ].toString(),
    'strict FIFO 3-deep: $observed',
  );
  _assert(machine.state == OrderState.cancelled, 'final cancelled');
  _assert(machine.auditLog.length == 3, 'three audits');
}

void testQueuedAtomicListenerSnapshotAddDuringNotify() {
  final List<String> log = <String>[];
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _atomicTable(),
      );
  late void Function(OrderState state) lateListener;
  lateListener = (OrderState state) {
    log.add('late');
  };
  machine.addListener((OrderState state) {
    log.add('first');
    machine.addListener(lateListener);
  });
  machine.dispatch(OrderEvent.submit);
  _assert(log.toString() == <String>['first'].toString(), 'late not called same round');
  machine.dispatch(OrderEvent.pay);
  _assert(log.contains('late'), 'late called next round');
}

void testQueuedAtomicListenerSnapshotRemoveDuringNotify() {
  final List<String> log = <String>[];
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _atomicTable(),
      );
  late void Function(OrderState state) second;
  second = (OrderState state) {
    log.add('second');
  };
  machine.addListener((OrderState state) {
    log.add('first');
    machine.removeListener(second);
  });
  machine.addListener(second);
  machine.dispatch(OrderEvent.submit);
  _assert(
    log.toString() == <String>['first', 'second'].toString(),
    'snapshot still invokes removed listener once: $log',
  );
  machine.dispatch(OrderEvent.pay);
  _assert(log.where((String e) => e == 'second').length == 1, 'removed after');
}

void testQueuedAtomicListenerErrorIsolation() {
  final List<Object> errors = <Object>[];
  final List<String> log = <String>[];
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _atomicTable(),
        onListenerError: (Object error, StackTrace stackTrace) {
          errors.add(error);
        },
      );
  machine.addListener((OrderState _) {
    log.add('a');
    throw StateError('listener-a');
  });
  machine.addListener((OrderState _) {
    log.add('b');
  });
  final AtomicDispatchResult<OrderState, OrderEvent> result =
      machine.dispatch(OrderEvent.submit);
  _assert(result.isApplied, 'still applied');
  _assert(log.toString() == <String>['a', 'b'].toString(), 'both ran: $log');
  _assert(errors.length == 1, 'one isolated error');
}

void testQueuedAtomicListenerErrorRethrowsWithoutHandler() {
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _atomicTable(),
      );
  machine.addListener((OrderState _) {
    throw StateError('boom');
  });
  Object? error;
  try {
    machine.dispatch(OrderEvent.submit);
  } catch (caught) {
    error = caught;
  }
  _assert(error is StateError, 'rethrows without isolation');
  _assert(machine.state == OrderState.pendingPayment, 'state already committed');
}

void testQueuedAtomicMaxQueueDepthOverflow() {
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        maxQueueDepth: 1,
        transitions: _atomicTable(),
      );
  AtomicDispatchResult<OrderState, OrderEvent>? overflow;
  machine.addListener((OrderState state) {
    if (state == OrderState.uploading) {
      machine.dispatch(OrderEvent.finishUpload);
      overflow = machine.dispatch(OrderEvent.refresh);
    }
  });
  machine.dispatch(OrderEvent.startUpload);
  _assert(overflow != null, 'overflow captured');
  _assert(overflow!.kind == AtomicResultKind.queueOverflow, 'overflow kind');
  _assert(machine.state == OrderState.completed, 'first queued applied');
}

void testQueuedAtomicSelfTransition() {
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        transitions: _atomicTable(),
      );
  final AtomicDispatchResult<OrderState, OrderEvent> result =
      machine.dispatch(OrderEvent.refresh);
  _assert(result.isApplied, 'self transition applied');
  _assert(machine.state == OrderState.paid, 'same state');
  _assert(machine.version == 1, 'version still increments');
  _assert(machine.auditLog.length == 1, 'audit recorded');
}

void testQueuedAtomicIllegalNoMutation() {
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _atomicTable(),
      );
  final AtomicDispatchResult<OrderState, OrderEvent> result =
      machine.dispatch(OrderEvent.finishUpload);
  _assert(result.kind == AtomicResultKind.illegal, 'illegal');
  _assert(machine.version == 0, 'no version bump');
}

void testQueuedAtomicGuardRejectedNoMutation() {
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        transitions: _atomicTable(
          payGuard: (OrderState from, OrderEvent event) => false,
        ),
      );
  final AtomicDispatchResult<OrderState, OrderEvent> result =
      machine.dispatch(OrderEvent.pay);
  _assert(result.kind == AtomicResultKind.guardRejected, 'guard rejected');
  _assert(machine.state == OrderState.pendingPayment, 'unchanged');
}

void testQueuedAtomicNegativeMaxQueueDepthThrows() {
  Object? error;
  try {
    QueuedAtomicStateMachine<OrderState, OrderEvent>(
      initialState: OrderState.draft,
      maxQueueDepth: -1,
      transitions: _atomicTable(),
    );
  } catch (caught) {
    error = caught;
  }
  _assert(error is ArgumentError, 'negative depth rejected');
}

void testQueuedAtomicEnqueuedResultDuringReentry() {
  AtomicDispatchResult<OrderState, OrderEvent>? enqueued;
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        transitions: _atomicTable(),
      );
  machine.addListener((OrderState state) {
    if (state == OrderState.uploading) {
      enqueued = machine.dispatch(OrderEvent.finishUpload);
    }
  });
  machine.dispatch(OrderEvent.startUpload);
  _assert(enqueued != null, 'enqueued captured');
  _assert(enqueued!.kind == AtomicResultKind.enqueued, 'enqueued kind');
  _assert(machine.state == OrderState.completed, 'drained to completed');
}

void testSealedAppliedOutcome() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _sealedTable(),
      );
  final TransitionOutcome<OrderState, OrderEvent> outcome =
      machine.dispatch(OrderEvent.submit);
  _assert(outcome is TransitionApplied<OrderState, OrderEvent>, 'applied');
  _assert(machine.state == OrderState.pendingPayment, 'pending');
}

void testSealedInvalidOutcome() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _sealedTable(),
      );
  final TransitionOutcome<OrderState, OrderEvent> outcome =
      machine.dispatch(OrderEvent.pay);
  _assert(outcome is TransitionInvalid<OrderState, OrderEvent>, 'invalid');
}

void testSealedGuardRejectedOutcome() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        transitions: _sealedTable(
          payGuard: (OrderState from, OrderEvent event) => false,
        ),
      );
  final TransitionOutcome<OrderState, OrderEvent> outcome =
      machine.dispatch(OrderEvent.pay);
  _assert(
    outcome is TransitionGuardRejected<OrderState, OrderEvent>,
    'guard rejected',
  );
}

void testSealedHookFailedOutcome() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        transitions: _sealedTable(
          beforeCommit: (OrderState from, OrderEvent event, OrderState to) {
            throw StateError('hook');
          },
        ),
      );
  final TransitionOutcome<OrderState, OrderEvent> outcome =
      machine.dispatch(OrderEvent.pay);
  _assert(outcome is TransitionHookFailed<OrderState, OrderEvent>, 'hook failed');
  _assert(machine.state == OrderState.pendingPayment, 'rolled back');
  _assert(machine.auditLog.isEmpty, 'no audit');
}

void testSealedQueueOverflowOutcome() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        maxQueueDepth: 0,
        transitions: _sealedTable(),
      );
  TransitionOutcome<OrderState, OrderEvent>? overflow;
  machine.addListener((OrderState state) {
    if (state == OrderState.uploading) {
      overflow = machine.dispatch(OrderEvent.finishUpload);
    }
  });
  machine.dispatch(OrderEvent.startUpload);
  _assert(
    overflow is TransitionQueueOverflow<OrderState, OrderEvent>,
    'queue overflow',
  );
  _assert(machine.state == OrderState.uploading, 'queued event dropped');
}

void testSealedExhaustiveSwitchAllFiveVariants() {
  final List<String> labels = <String>[];
  final List<TransitionOutcome<OrderState, OrderEvent>> outcomes =
      <TransitionOutcome<OrderState, OrderEvent>>[
        const TransitionApplied<OrderState, OrderEvent>(
          from: OrderState.draft,
          event: OrderEvent.submit,
          to: OrderState.pendingPayment,
          version: 1,
        ),
        const TransitionInvalid<OrderState, OrderEvent>(
          from: OrderState.draft,
          event: OrderEvent.pay,
        ),
        const TransitionGuardRejected<OrderState, OrderEvent>(
          from: OrderState.pendingPayment,
          event: OrderEvent.pay,
          to: OrderState.paid,
        ),
        TransitionHookFailed<OrderState, OrderEvent>(
          from: OrderState.pendingPayment,
          event: OrderEvent.pay,
          to: OrderState.paid,
          error: StateError('x'),
          stackTrace: StackTrace.empty,
        ),
        const TransitionQueueOverflow<OrderState, OrderEvent>(
          from: OrderState.paid,
          event: OrderEvent.startUpload,
          queueDepth: 0,
        ),
      ];
  for (final TransitionOutcome<OrderState, OrderEvent> outcome in outcomes) {
    final String label = switch (outcome) {
      TransitionApplied<OrderState, OrderEvent>() => 'applied',
      TransitionInvalid<OrderState, OrderEvent>() => 'invalid',
      TransitionGuardRejected<OrderState, OrderEvent>() => 'guardRejected',
      TransitionHookFailed<OrderState, OrderEvent>() => 'hookFailed',
      TransitionQueueOverflow<OrderState, OrderEvent>() => 'queueOverflow',
    };
    labels.add(label);
  }
  _assert(labels.length == 5, 'five variants');
  _assert(
    labels.toString() ==
        <String>[
          'applied',
          'invalid',
          'guardRejected',
          'hookFailed',
          'queueOverflow',
        ].toString(),
    'labels=$labels',
  );
}

void testSealedCanDispatchTrueAndFalse() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _sealedTable(),
      );
  _assert(machine.canDispatch(OrderEvent.submit), 'submit allowed');
  _assert(!machine.canDispatch(OrderEvent.pay), 'pay illegal from draft');
}

void testSealedDryRunZeroSideEffects() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _sealedTable(),
      );
  int listenerCalls = 0;
  machine.addListener((OrderState _) {
    listenerCalls++;
  });
  final TransitionOutcome<OrderState, OrderEvent> preview =
      machine.dryRun(OrderEvent.submit);
  _assert(preview is TransitionApplied<OrderState, OrderEvent>, 'dry applied');
  _assert(machine.state == OrderState.draft, 'state unchanged');
  _assert(machine.version == 0, 'version unchanged');
  _assert(machine.auditLog.isEmpty, 'audit unchanged');
  _assert(listenerCalls == 0, 'listeners not called');
}

void testSealedDryRunDoesNotRunBeforeCommit() {
  int hookCalls = 0;
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        transitions: _sealedTable(
          beforeCommit: (OrderState from, OrderEvent event, OrderState to) {
            hookCalls++;
          },
        ),
      );
  machine.dryRun(OrderEvent.pay);
  _assert(hookCalls == 0, 'beforeCommit not invoked by dryRun');
}

void testSealedImmutableAuditLog() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _sealedTable(),
      );
  machine.dispatch(OrderEvent.submit);
  Object? error;
  try {
    machine.auditLog.add(
      const WorkflowAuditEntry<OrderState, OrderEvent>(
        from: OrderState.draft,
        event: OrderEvent.submit,
        to: OrderState.pendingPayment,
        version: 99,
      ),
    );
  } catch (caught) {
    error = caught;
  }
  _assert(error is UnsupportedError, 'unmodifiable');
  _assert(machine.auditLog.length == 1, 'length unchanged');
}

void testSealedFifoQueueOrder() {
  final List<OrderState> observed = <OrderState>[];
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        transitions: _sealedTable(),
      );
  machine.addListener((OrderState state) {
    observed.add(state);
    if (state == OrderState.uploading) {
      machine.dispatch(OrderEvent.finishUpload);
    }
  });
  machine.dispatch(OrderEvent.startUpload);
  _assert(
    observed.toString() ==
        <OrderState>[OrderState.uploading, OrderState.completed].toString(),
    'FIFO order: $observed',
  );
}

void testSealedGuardThrowBecomesHookFailedOnDryRun() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.pendingPayment,
        transitions: _sealedTable(
          payGuard: (OrderState from, OrderEvent event) {
            throw FormatException('guard');
          },
        ),
      );
  final TransitionOutcome<OrderState, OrderEvent> outcome =
      machine.dryRun(OrderEvent.pay);
  _assert(outcome is TransitionHookFailed<OrderState, OrderEvent>, 'mapped');
  _assert(machine.state == OrderState.pendingPayment, 'unchanged');
}

void testSealedCanDispatchIgnoresQueueState() {
  final SealedWorkflowStateMachine<OrderState, OrderEvent> machine =
      SealedWorkflowStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        transitions: _sealedTable(),
      );
  _assert(machine.canDispatch(OrderEvent.startUpload), 'can start');
  _assert(!machine.canDispatch(OrderEvent.finishUpload), 'cannot finish yet');
}

void testNaiveListenerSeesMutatedState() {
  OrderState? seen;
  final NaiveSwitchStateMachine<OrderState, OrderEvent> machine =
      NaiveSwitchStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        resolve: _naiveResolve,
      );
  machine.addListener((OrderState state) {
    seen = state;
  });
  machine.dispatch(OrderEvent.submit);
  _assert(seen == OrderState.pendingPayment, 'listener sees new state');
}

void testGuardedTableAllowsSelfTransition() {
  final GuardedTableStateMachine<OrderState, OrderEvent> machine =
      GuardedTableStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.paid,
        transitions: _guardedTable(),
      );
  final GuardedDispatchResult<OrderState, OrderEvent> result =
      machine.dispatch(OrderEvent.refresh);
  _assert(result.isApplied, 'self ok');
  _assert(machine.version == 1, 'version bumped');
}

void testQueuedAtomicVersionIncrementsPerApplied() {
  final QueuedAtomicStateMachine<OrderState, OrderEvent> machine =
      QueuedAtomicStateMachine<OrderState, OrderEvent>(
        initialState: OrderState.draft,
        transitions: _atomicTable(),
      );
  machine.dispatch(OrderEvent.submit);
  machine.dispatch(OrderEvent.pay);
  _assert(machine.version == 2, 'two increments');
  _assert(machine.auditLog.length == 2, 'two audits');
}
