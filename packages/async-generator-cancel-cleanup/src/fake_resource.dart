class FakeResource {
  final String name;
  final int closeDelayMs;
  final bool shouldFailOnClose;

  int openCount = 0;
  int closeCount = 0;
  final List<String> log = [];

  FakeResource({
    required this.name,
    this.closeDelayMs = 0,
    this.shouldFailOnClose = false,
  });

  void open() {
    openCount++;
    log.add('$name: open');
  }

  Future<void> close() async {
    log.add('$name: close-begin');
    if (closeDelayMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: closeDelayMs));
    }
    if (shouldFailOnClose) {
      log.add('$name: close-failed');
      throw StateError('cleanup failed');
    }
    closeCount++;
    log.add('$name: close-end');
  }

  void reset() {
    openCount = 0;
    closeCount = 0;
    log.clear();
  }
}
