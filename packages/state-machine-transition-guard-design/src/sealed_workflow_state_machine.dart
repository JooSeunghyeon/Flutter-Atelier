import 'dart:collection';

/// Sealed [TransitionOutcome] workflow machine with dry-run and immutable audit.
///
/// Callers can exhaustively `switch` on five outcome variants. [canDispatch] and
/// [dryRun] simulate without mutating state, version, listeners, or audit log.
class SealedWorkflowStateMachine<S, E> {
  SealedWorkflowStateMachine({
    required S initialState,
    required Map<(S, E), WorkflowTransitionSpec<S, E>> transitions,
    this.maxQueueDepth = 64,
    this.onListenerError,
  }) : _state = initialState,
       _transitions = Map<(S, E), WorkflowTransitionSpec<S, E>>.unmodifiable(
         transitions,
       ),
       _auditLog = <WorkflowAuditEntry<S, E>>[] {
    if (maxQueueDepth < 0) {
      throw ArgumentError.value(maxQueueDepth, 'maxQueueDepth', 'must be >= 0');
    }
  }

  S _state;
  int _version = 0;
  bool _isProcessing = false;
  final int maxQueueDepth;
  final void Function(Object error, StackTrace stackTrace)? onListenerError;
  final Map<(S, E), WorkflowTransitionSpec<S, E>> _transitions;
  final ListQueue<E> _queue = ListQueue<E>();
  final List<void Function(S state)> _listeners = <void Function(S state)>[];
  final List<WorkflowAuditEntry<S, E>> _auditLog;

  S get state => _state;
  int get version => _version;
  bool get isProcessing => _isProcessing;
  int get pendingCount => _queue.length;
  int get listenerCount => _listeners.length;

  /// Immutable view; external mutation throws.
  List<WorkflowAuditEntry<S, E>> get auditLog =>
      List<WorkflowAuditEntry<S, E>>.unmodifiable(_auditLog);

  void addListener(void Function(S state) listener) {
    _listeners.add(listener);
  }

  bool removeListener(void Function(S state) listener) {
    return _listeners.remove(listener);
  }

  /// Returns whether [event] would apply from the current state (guard included).
  bool canDispatch(E event) {
    final TransitionOutcome<S, E> outcome = dryRun(event);
    return outcome is TransitionApplied<S, E>;
  }

  /// Pure simulation: no mutation of state, version, listeners, or audit log.
  TransitionOutcome<S, E> dryRun(E event) {
    final S from = _state;
    final WorkflowTransitionSpec<S, E>? spec = _transitions[(from, event)];
    if (spec == null) {
      return TransitionInvalid<S, E>(from: from, event: event);
    }
    if (spec.guard != null) {
      try {
        final bool allowed = spec.guard!(from, event);
        if (!allowed) {
          return TransitionGuardRejected<S, E>(
            from: from,
            event: event,
            to: spec.to,
          );
        }
      } catch (error, stackTrace) {
        return TransitionHookFailed<S, E>(
          from: from,
          event: event,
          to: spec.to,
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
    return TransitionApplied<S, E>(
      from: from,
      event: event,
      to: spec.to,
      version: _version + 1,
    );
  }

  /// Dispatches [event] and returns a sealed [TransitionOutcome].
  TransitionOutcome<S, E> dispatch(E event) {
    if (_isProcessing) {
      if (_queue.length >= maxQueueDepth) {
        return TransitionQueueOverflow<S, E>(
          from: _state,
          event: event,
          queueDepth: _queue.length,
        );
      }
      _queue.addLast(event);
      return TransitionApplied<S, E>(
        from: _state,
        event: event,
        to: _state,
        version: _version,
        wasEnqueued: true,
        queueDepth: _queue.length,
      );
    }
    _isProcessing = true;
    try {
      final TransitionOutcome<S, E> first = _applyTransition(event);
      while (_queue.isNotEmpty) {
        final E next = _queue.removeFirst();
        _applyTransition(next);
      }
      return first;
    } finally {
      _queue.clear();
      _isProcessing = false;
    }
  }

  TransitionOutcome<S, E> _applyTransition(E event) {
    final S from = _state;
    final WorkflowTransitionSpec<S, E>? spec = _transitions[(from, event)];
    if (spec == null) {
      return TransitionInvalid<S, E>(from: from, event: event);
    }
    if (spec.guard != null) {
      try {
        final bool allowed = spec.guard!(from, event);
        if (!allowed) {
          return TransitionGuardRejected<S, E>(
            from: from,
            event: event,
            to: spec.to,
          );
        }
      } catch (error, stackTrace) {
        return TransitionHookFailed<S, E>(
          from: from,
          event: event,
          to: spec.to,
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
    final S to = spec.to;
    if (spec.beforeCommit != null) {
      try {
        spec.beforeCommit!(from, event, to);
      } catch (error, stackTrace) {
        return TransitionHookFailed<S, E>(
          from: from,
          event: event,
          to: to,
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
    _state = to;
    _version++;
    _auditLog.add(
      WorkflowAuditEntry<S, E>(
        from: from,
        event: event,
        to: to,
        version: _version,
      ),
    );
    final List<void Function(S state)> snapshot =
        List<void Function(S state)>.of(_listeners);
    for (final void Function(S state) listener in snapshot) {
      try {
        listener(_state);
      } catch (error, stackTrace) {
        if (onListenerError != null) {
          onListenerError!(error, stackTrace);
        } else {
          rethrow;
        }
      }
    }
    return TransitionApplied<S, E>(
      from: from,
      event: event,
      to: to,
      version: _version,
    );
  }
}

class WorkflowTransitionSpec<S, E> {
  const WorkflowTransitionSpec({
    required this.to,
    this.guard,
    this.beforeCommit,
  });

  final S to;
  final bool Function(S from, E event)? guard;
  final void Function(S from, E event, S to)? beforeCommit;
}

sealed class TransitionOutcome<S, E> {
  const TransitionOutcome({
    required this.from,
    required this.event,
  });

  final S from;
  final E event;
}

final class TransitionApplied<S, E> extends TransitionOutcome<S, E> {
  const TransitionApplied({
    required super.from,
    required super.event,
    required this.to,
    required this.version,
    this.wasEnqueued = false,
    this.queueDepth,
  });

  final S to;
  final int version;
  final bool wasEnqueued;
  final int? queueDepth;
}

final class TransitionInvalid<S, E> extends TransitionOutcome<S, E> {
  const TransitionInvalid({
    required super.from,
    required super.event,
  });
}

final class TransitionGuardRejected<S, E> extends TransitionOutcome<S, E> {
  const TransitionGuardRejected({
    required super.from,
    required super.event,
    required this.to,
  });

  final S to;
}

final class TransitionHookFailed<S, E> extends TransitionOutcome<S, E> {
  const TransitionHookFailed({
    required super.from,
    required super.event,
    required this.to,
    required this.error,
    required this.stackTrace,
  });

  final S to;
  final Object error;
  final StackTrace stackTrace;
}

final class TransitionQueueOverflow<S, E> extends TransitionOutcome<S, E> {
  const TransitionQueueOverflow({
    required super.from,
    required super.event,
    required this.queueDepth,
  });

  final int queueDepth;
}

class WorkflowAuditEntry<S, E> {
  const WorkflowAuditEntry({
    required this.from,
    required this.event,
    required this.to,
    required this.version,
  });

  final S from;
  final E event;
  final S to;
  final int version;
}
