/// Declarative transition-table state machine with explicit rejection kinds.
///
/// Distinguishes illegal transitions from guard rejection, validates the guard
/// before mutating state, and rejects reentrant [dispatch] with [StateError].
class GuardedTableStateMachine<S, E> {
  GuardedTableStateMachine({
    required S initialState,
    required Map<(S, E), TransitionSpec<S, E>> transitions,
  }) : _state = initialState,
       _transitions = Map<(S, E), TransitionSpec<S, E>>.unmodifiable(
         transitions,
       );

  S _state;
  int _version = 0;
  bool _isDispatching = false;
  final Map<(S, E), TransitionSpec<S, E>> _transitions;
  final List<void Function(S state)> _listeners = <void Function(S state)>[];
  final List<GuardedAuditEntry<S, E>> _auditLog = <GuardedAuditEntry<S, E>>[];

  S get state => _state;
  int get version => _version;
  bool get isDispatching => _isDispatching;
  List<GuardedAuditEntry<S, E>> get auditLog => _auditLog;
  int get listenerCount => _listeners.length;

  void addListener(void Function(S state) listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function(S state) listener) {
    _listeners.remove(listener);
  }

  /// Applies [event] or returns an explicit rejection without mutating state.
  GuardedDispatchResult<S, E> dispatch(E event) {
    if (_isDispatching) {
      throw StateError('Reentrant dispatch is rejected by GuardedTableStateMachine');
    }
    _isDispatching = true;
    try {
      final TransitionSpec<S, E>? spec = _transitions[(_state, event)];
      if (spec == null) {
        return GuardedDispatchResult<S, E>.illegal(
          from: _state,
          event: event,
        );
      }
      if (spec.guard != null) {
        final bool allowed = spec.guard!(_state, event);
        if (!allowed) {
          return GuardedDispatchResult<S, E>.guardRejected(
            from: _state,
            event: event,
            to: spec.to,
          );
        }
      }
      final S from = _state;
      final S to = spec.to;
      _state = to;
      _version++;
      if (spec.onCommit != null) {
        spec.onCommit!(from, event, to);
      }
      _auditLog.add(
        GuardedAuditEntry<S, E>(
          from: from,
          event: event,
          to: to,
          version: _version,
        ),
      );
      for (int i = 0; i < _listeners.length; i++) {
        _listeners[i](_state);
      }
      return GuardedDispatchResult<S, E>.applied(
        from: from,
        event: event,
        to: to,
        version: _version,
      );
    } finally {
      _isDispatching = false;
    }
  }
}

class TransitionSpec<S, E> {
  const TransitionSpec({
    required this.to,
    this.guard,
    this.onCommit,
  });

  final S to;
  final bool Function(S from, E event)? guard;
  final void Function(S from, E event, S to)? onCommit;
}

enum GuardedRejectKind { illegal, guardRejected }

class GuardedDispatchResult<S, E> {
  const GuardedDispatchResult._({
    required this.isApplied,
    required this.from,
    required this.event,
    this.to,
    this.version,
    this.rejectKind,
  });

  factory GuardedDispatchResult.applied({
    required S from,
    required E event,
    required S to,
    required int version,
  }) {
    return GuardedDispatchResult<S, E>._(
      isApplied: true,
      from: from,
      event: event,
      to: to,
      version: version,
    );
  }

  factory GuardedDispatchResult.illegal({
    required S from,
    required E event,
  }) {
    return GuardedDispatchResult<S, E>._(
      isApplied: false,
      from: from,
      event: event,
      rejectKind: GuardedRejectKind.illegal,
    );
  }

  factory GuardedDispatchResult.guardRejected({
    required S from,
    required E event,
    required S to,
  }) {
    return GuardedDispatchResult<S, E>._(
      isApplied: false,
      from: from,
      event: event,
      to: to,
      rejectKind: GuardedRejectKind.guardRejected,
    );
  }

  final bool isApplied;
  final S from;
  final E event;
  final S? to;
  final int? version;
  final GuardedRejectKind? rejectKind;
}

class GuardedAuditEntry<S, E> {
  const GuardedAuditEntry({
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
