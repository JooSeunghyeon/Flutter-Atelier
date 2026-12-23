import 'guarded_table_state_machine.dart';
import 'naive_switch_state_machine.dart';
import 'queued_atomic_state_machine.dart';
import 'sealed_workflow_state_machine.dart';

enum BenchState { a, b }

enum BenchEvent { tick, tock }

/// Environment-dependent timing benchmark. Numbers vary by machine/SDK.
void main() {
  const int iterations = 100000;
  print('=== State machine benchmark (환경 의존 시간, 대략값) ===');
  print('iterations=$iterations, Dart VM wall-clock microseconds\n');

  _warmup();

  final Duration naiveNoAudit = _benchNaive(iterations: iterations, attachListener: false);
  final Duration naiveWithListener = _benchNaive(iterations: iterations, attachListener: true);
  final Duration guarded = _benchGuarded(iterations: iterations);
  final Duration queuedPlain = _benchQueued(
    iterations: iterations,
    withReentrant: false,
  );
  final Duration queuedReentrant = _benchQueued(
    iterations: iterations,
    withReentrant: true,
  );
  final Duration sealedPlain = _benchSealed(iterations: iterations);

  print('A Naive (no listener): ${_format(naiveNoAudit, iterations)}');
  print('A Naive (with listener+audit path): ${_format(naiveWithListener, iterations)}');
  print('B Guarded table: ${_format(guarded, iterations)}');
  print('C Queued atomic (no reentry): ${_format(queuedPlain, iterations)}');
  print(
    'C Queued atomic (1 reentrant FIFO drain / outer): ${_format(queuedReentrant, iterations)}',
  );
  print('D Sealed workflow: ${_format(sealedPlain, iterations)}');
  print('\n수치는 실행 환경에 따라 달라지므로 상대 비교용으로만 본다.');
}

void _warmup() {
  _benchNaive(iterations: 1000, attachListener: false);
  _benchGuarded(iterations: 1000);
  _benchQueued(iterations: 1000, withReentrant: false);
  _benchSealed(iterations: 1000);
}

String _format(Duration elapsed, int iterations) {
  final double perOpUs = elapsed.inMicroseconds / iterations;
  return '${elapsed.inMicroseconds} us total, ~${perOpUs.toStringAsFixed(3)} us/op';
}

Duration _benchNaive({required int iterations, required bool attachListener}) {
  final NaiveSwitchStateMachine<BenchState, BenchEvent> machine =
      NaiveSwitchStateMachine<BenchState, BenchEvent>(
        initialState: BenchState.a,
        resolve: (BenchState from, BenchEvent event) {
          if (from == BenchState.a && event == BenchEvent.tick) {
            return BenchState.b;
          }
          if (from == BenchState.b && event == BenchEvent.tock) {
            return BenchState.a;
          }
          return null;
        },
      );
  if (attachListener) {
    machine.addListener((BenchState _) {});
  }
  final Stopwatch watch = Stopwatch()..start();
  for (int i = 0; i < iterations; i++) {
    machine.dispatch(i.isEven ? BenchEvent.tick : BenchEvent.tock);
  }
  watch.stop();
  return watch.elapsed;
}

Duration _benchGuarded({required int iterations}) {
  final GuardedTableStateMachine<BenchState, BenchEvent> machine =
      GuardedTableStateMachine<BenchState, BenchEvent>(
        initialState: BenchState.a,
        transitions: <(BenchState, BenchEvent), TransitionSpec<BenchState, BenchEvent>>{
          (BenchState.a, BenchEvent.tick): const TransitionSpec<BenchState, BenchEvent>(
            to: BenchState.b,
          ),
          (BenchState.b, BenchEvent.tock): const TransitionSpec<BenchState, BenchEvent>(
            to: BenchState.a,
          ),
        },
      );
  final Stopwatch watch = Stopwatch()..start();
  for (int i = 0; i < iterations; i++) {
    machine.dispatch(i.isEven ? BenchEvent.tick : BenchEvent.tock);
  }
  watch.stop();
  return watch.elapsed;
}

Duration _benchQueued({required int iterations, required bool withReentrant}) {
  final QueuedAtomicStateMachine<BenchState, BenchEvent> machine =
      QueuedAtomicStateMachine<BenchState, BenchEvent>(
        initialState: BenchState.a,
        maxQueueDepth: 8,
        transitions: <(BenchState, BenchEvent), AtomicTransitionSpec<BenchState, BenchEvent>>{
          (BenchState.a, BenchEvent.tick): const AtomicTransitionSpec<BenchState, BenchEvent>(
            to: BenchState.b,
          ),
          (BenchState.b, BenchEvent.tock): const AtomicTransitionSpec<BenchState, BenchEvent>(
            to: BenchState.a,
          ),
        },
      );
  if (withReentrant) {
    machine.addListener((BenchState state) {
      if (state == BenchState.b) {
        machine.dispatch(BenchEvent.tock);
      }
    });
  }
  final Stopwatch watch = Stopwatch()..start();
  if (withReentrant) {
    for (int i = 0; i < iterations; i++) {
      machine.dispatch(BenchEvent.tick);
    }
  } else {
    for (int i = 0; i < iterations; i++) {
      machine.dispatch(i.isEven ? BenchEvent.tick : BenchEvent.tock);
    }
  }
  watch.stop();
  return watch.elapsed;
}

Duration _benchSealed({required int iterations}) {
  final SealedWorkflowStateMachine<BenchState, BenchEvent> machine =
      SealedWorkflowStateMachine<BenchState, BenchEvent>(
        initialState: BenchState.a,
        transitions: <(BenchState, BenchEvent), WorkflowTransitionSpec<BenchState, BenchEvent>>{
          (BenchState.a, BenchEvent.tick):
              const WorkflowTransitionSpec<BenchState, BenchEvent>(
                to: BenchState.b,
              ),
          (BenchState.b, BenchEvent.tock):
              const WorkflowTransitionSpec<BenchState, BenchEvent>(
                to: BenchState.a,
              ),
        },
      );
  final Stopwatch watch = Stopwatch()..start();
  for (int i = 0; i < iterations; i++) {
    machine.dispatch(i.isEven ? BenchEvent.tick : BenchEvent.tock);
  }
  watch.stop();
  return watch.elapsed;
}
