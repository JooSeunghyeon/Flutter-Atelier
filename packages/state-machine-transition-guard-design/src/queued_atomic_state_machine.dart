import 'dart:collection';

/// Transition table + atomic beforeCommit + FIFO reentrant event queue.
///
/// If [beforeCommit] throws, state/version/audit stay unchanged. Reentrant
/// [dispatch] calls are enqueued and drained in FIFO order after the outer
/// transition finishes commit, audit, and snapshotted listener notification.
class QueuedAtomicStateMachine<S, E> {
  QueuedAtomicStateMachine({
    required S initialState,
    required Map<(S, E), AtomicTransitionSpec<S, E>> transitions,
    this.maxQueueDepth = 64,
    this.onListenerError,
  }) : _state = initialState,
       _transitions = Map<(S, E), AtomicTransitionSpec<S, E>>.unmodifiable(
         transitions,
       ) {
    if (maxQueueDepth < 0) {
      throw ArgumentError.value(maxQueueDepth, 'maxQueueDepth', 'must be >= 0');
    }
  }

  S _state;
  int _version = 0;
  bool _isProcessing = false;
  final int maxQueueDepth;
  final void Function(Object error, StackTrace stackTrace)? onListenerError;
  final Map<(S, E), AtomicTransitionSpec<S, E>> _transitions;
  final ListQueue<E> _queue = ListQueue<E>();
  final List<void Function(S state)> _listeners = <void Function(S state)>[];
  final List<AtomicAuditEntry<S, E>> _auditLog = <AtomicAuditEntry<S, E>>[];

  S get state => _state;
  int get version => _version;
  bool get isProcessing => _isProcessing;
  int get pendingCount => _queue.length;
  List<AtomicAuditEntry<S, E>> get auditLog => _auditLog;
  int get listenerCount => _listeners.length;

  void addListener(void Function(S state) listener) {
    _listeners.add(listener);
  }

  bool removeListener(void Function(S state) listener) {
    return _listeners.remove(listener);
  }

  /// Dispatches [event], enqueueing when a transition is already in progress.
  AtomicDispatchResult<S, E> dispatch(E event) {
    if (_isProcessing) {
      if (_queue.length >= maxQueueDepth) {
        return AtomicDispatchResult<S, E>.queueOverflow(
          from: _state,
          event: event,
          queueDepth: _queue.length,
        );
      }
      _queue.addLast(event);
      return AtomicDispatchResult<S, E>.enqueued(
        from: _state,
        event: event,
        queueDepth: _queue.length,
      );
    }
    _isProcessing = true;
    try {
      AtomicDispatchResult<S, E> first = _applyTransition(event);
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

  AtomicDispatchResult<S, E> _applyTransition(E event) {
    final S from = _state;
    final AtomicTransitionSpec<S, E>? spec = _transitions[(from, event)];
    if (spec == null) {
      return AtomicDispatchResult<S, E>.illegal(from: from, event: event);
    }
    if (spec.guard != null) {
      final bool allowed = spec.guard!(from, event);
      if (!allowed) {
        return AtomicDispatchResult<S, E>.guardRejected(
          from: from,
          event: event,
          to: spec.to,
        );
      }
    }
    final S to = spec.to;
    if (spec.beforeCommit != null) {
      try {
        spec.beforeCommit!(from, event, to);
      } catch (error, stackTrace) {
        return AtomicDispatchResult<S, E>.hookFailed(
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
      AtomicAuditEntry<S, E>(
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
    return AtomicDispatchResult<S, E>.applied(
      from: from,
      event: event,
      to: to,
      version: _version,
    );
  }
}

class AtomicTransitionSpec<S, E> {
  const AtomicTransitionSpec({
    required this.to,
    this.guard,
    this.beforeCommit,
  });

  final S to;
  final bool Function(S from, E event)? guard;
  final void Function(S from, E event, S to)? beforeCommit;
}

enum AtomicResultKind {
  applied,
  enqueued,
  illegal,
  guardRejected,
  hookFailed,
  queueOverflow,
}

class AtomicDispatchResult<S, E> {
  const AtomicDispatchResult._({
    required this.kind,
    required this.from,
    required this.event,
    this.to,
    this.version,
    this.queueDepth,
    this.error,
    this.stackTrace,
  });

  factory AtomicDispatchResult.applied({
    required S from,
    required E event,
    required S to,
    required int version,
  }) {
    return AtomicDispatchResult<S, E>._(
      kind: AtomicResultKind.applied,
      from: from,
      event: event,
      to: to,
      version: version,
    );
  }

  factory AtomicDispatchResult.enqueued({
    required S from,
    required E event,
    required int queueDepth,
  }) {
    return AtomicDispatchResult<S, E>._(
      kind: AtomicResultKind.enqueued,
      from: from,
      event: event,
      queueDepth: queueDepth,
    );
  }

  factory AtomicDispatchResult.illegal({
    required S from,
    required E event,
  }) {
    return AtomicDispatchResult<S, E>._(
      kind: AtomicResultKind.illegal,
      from: from,
      event: event,
    );
  }

  factory AtomicDispatchResult.guardRejected({
    required S from,
    required E event,
    required S to,
  }) {
    return AtomicDispatchResult<S, E>._(
      kind: AtomicResultKind.guardRejected,
      from: from,
      event: event,
      to: to,
    );
  }

  factory AtomicDispatchResult.hookFailed({
    required S from,
    required E event,
    required S to,
    required Object error,
    required StackTrace stackTrace,
  }) {
    return AtomicDispatchResult<S, E>._(
      kind: AtomicResultKind.hookFailed,
      from: from,
      event: event,
      to: to,
      error: error,
      stackTrace: stackTrace,
    );
  }

  factory AtomicDispatchResult.queueOverflow({
    required S from,
    required E event,
    required int queueDepth,
  }) {
    return AtomicDispatchResult<S, E>._(
      kind: AtomicResultKind.queueOverflow,
      from: from,
      event: event,
      queueDepth: queueDepth,
    );
  }

  final AtomicResultKind kind;
  final S from;
  final E event;
  final S? to;
  final int? version;
  final int? queueDepth;
  final Object? error;
  final StackTrace? stackTrace;

  bool get isApplied => kind == AtomicResultKind.applied;
}

class AtomicAuditEntry<S, E> {
  const AtomicAuditEntry({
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
