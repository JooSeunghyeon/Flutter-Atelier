/// Naive mutable enum/switch state machine with direct exit/enter hooks.
///
/// Reproduces three failure modes:
/// (a) invalid transitions are silently ignored
/// (b) state mutates before hooks, so a hook throw leaves a partial commit
/// (c) reentrant [dispatch] runs immediately and inverts observer/audit order
class NaiveSwitchStateMachine<S, E> {
  NaiveSwitchStateMachine({
    required S initialState,
    required this.resolve,
    this.onExit,
    this.onEnter,
  }) : _state = initialState;

  S _state;
  int _version = 0;
  final List<void Function(S state)> _listeners = <void Function(S state)>[];
  final List<NaiveAuditEntry<S, E>> _auditLog = <NaiveAuditEntry<S, E>>[];

  /// Returns the next state, or `null` when the event is not handled.
  final S? Function(S from, E event) resolve;
  final void Function(S from, E event, S to)? onExit;
  final void Function(S from, E event, S to)? onEnter;

  S get state => _state;
  int get version => _version;
  List<NaiveAuditEntry<S, E>> get auditLog => _auditLog;
  int get listenerCount => _listeners.length;

  void addListener(void Function(S state) listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function(S state) listener) {
    _listeners.remove(listener);
  }

  /// Applies [event] with naive semantics (silent ignore, partial commit, reentry).
  void dispatch(E event) {
    final S from = _state;
    final S? to = resolve(from, event);
    if (to == null) {
      return;
    }
    _state = to;
    _version++;
    if (onExit != null) {
      onExit!(from, event, to);
    }
    if (onEnter != null) {
      onEnter!(from, event, to);
    }
    for (int i = 0; i < _listeners.length; i++) {
      _listeners[i](_state);
    }
    _auditLog.add(
      NaiveAuditEntry<S, E>(from: from, event: event, to: to, version: _version),
    );
  }
}

class NaiveAuditEntry<S, E> {
  const NaiveAuditEntry({
    required this.from,
    required this.event,
    required this.to,
    required this.version,
  });

  final S from;
  final E event;
  final S to;
  final int version;

  @override
  String toString() => 'NaiveAuditEntry($from -$event-> $to v$version)';
}
