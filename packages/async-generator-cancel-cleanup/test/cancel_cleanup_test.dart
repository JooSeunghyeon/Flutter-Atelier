import 'dart:async';
import 'dart:io';

import '../src/fake_resource.dart';
import '../src/cancel_cleanup_streams.dart';

Future<void> main() async {
  final List<String> allTests = [];
  final List<String> failedTests = [];

  Future<void> test(String name, FutureOr<void> Function() body) async {
    allTests.add(name);
    try {
      await body();
      print('✓ $name');
    } catch (e, stack) {
      failedTests.add('$name: $e');
      print('✗ $name');
      print('  오류: $e');
      print('  스택: ${stack.toString().split('\n').take(3).join('\n  ')}');
    }
  }

  void expect(bool condition, String message) {
    if (!condition) {
      throw Exception(message);
    }
  }

  print('=== async* 취소 시 정리 동작 테스트 ===\n');

  print('기본 동작 테스트\n');

  await test('break 시 finally 실행', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        for (int i = 0; i < 3; i++) {
          yield i;
        }
      } finally {
        log.add('finally');
      }
    }

    await for (final int v in generator()) {
      if (v == 1) break;
    }

    expect(log.contains('finally'), 'finally 실행됨');
  });

  await test('break 시 yield 다음 줄 미실행', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        for (int i = 0; i < 3; i++) {
          log.add('before-yield $i');
          yield i;
          log.add('after-yield $i');
        }
      } finally {
        log.add('finally');
      }
    }

    await for (final int v in generator()) {
      if (v == 0) break;
    }

    expect(!log.contains('after-yield 0'), 'break 시 yield 다음 줄 미실행');
    expect(log.contains('finally'), 'finally는 실행됨');
  });

  await test('finally 완료 후 루프 뒤 코드 실행', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        yield 0;
      } finally {
        log.add('finally-begin');
        await Future<void>.delayed(Duration(milliseconds: 10));
        log.add('finally-end');
      }
    }

    await for (final int v in generator()) {
      if (v == 0) break;
    }
    log.add('after-loop');

    expect(log.contains('finally-end'), 'finally-end 존재');
    expect(log.contains('after-loop'), 'after-loop 존재');
    expect(
      log.indexOf('finally-end') < log.indexOf('after-loop'),
      'finally 완료 후 루프 뒤 코드',
    );
  });

  await test('cancel Future가 finally 완료를 기다림', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        yield 0;
      } finally {
        log.add('finally-begin');
        await Future<void>.delayed(Duration(milliseconds: 10));
        log.add('finally-end');
      }
    }

    late final StreamSubscription<int> sub;
    sub = generator().listen((int v) {
      sub.cancel().then((_) {
        log.add('cancel-done');
      });
    });

    await Future<void>.delayed(Duration(milliseconds: 30));

    expect(log.contains('finally-end'), 'finally-end 존재');
    expect(log.contains('cancel-done'), 'cancel-done 존재');
    expect(
      log.indexOf('finally-end') < log.indexOf('cancel-done'),
      'cancel Future는 finally 완료 후 완료',
    );
  });

  await test('cancel()은 즉시 Future 반환', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        yield 0;
      } finally {
        log.add('finally-begin');
        await Future<void>.delayed(Duration(milliseconds: 10));
        log.add('finally-end');
      }
    }

    late final StreamSubscription<int> sub;
    sub = generator().listen((int v) {
      log.add('cancel-call');
      sub.cancel();
      log.add('cancel-returned');
    });

    await Future<void>.delayed(Duration(milliseconds: 30));

    expect(log.contains('cancel-returned'), 'cancel-returned 존재');
    expect(log.contains('finally-begin'), 'finally-begin 존재');
    expect(
      log.indexOf('cancel-returned') < log.indexOf('finally-begin'),
      'cancel()은 즉시 반환',
    );
  });

  await test('first는 정리 완료 후 값 반환', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        for (int i = 0; i < 3; i++) {
          yield i;
        }
      } finally {
        log.add('finally-begin');
        await Future<void>.delayed(Duration(milliseconds: 10));
        log.add('finally-end');
      }
    }

    log.add('before-first');
    final int first = await generator().first;
    log.add('first=$first');

    expect(log.contains('finally-end'), 'finally-end 존재');
    expect(log.contains('first=0'), 'first=0 존재');
    expect(
      log.indexOf('finally-end') < log.indexOf('first=$first'),
      'first는 정리 완료 후 반환',
    );
  });

  await test('take는 필요한 만큼만 평가', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        for (int i = 0; i < 5; i++) {
          log.add('yield $i');
          yield i;
        }
      } finally {
        log.add('finally');
      }
    }

    final List<int> result = await generator().take(2).toList();

    expect(result.length == 2, 'take(2) 결과 2개');
    expect(log.contains('yield 1'), 'yield 1 실행');
    expect(!log.contains('yield 2'), 'yield 2 미실행');
    expect(log.contains('finally'), 'finally 실행');
  });

  await test('완주 시 finally 1회만', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        for (int i = 0; i < 3; i++) {
          yield i;
        }
      } finally {
        log.add('finally');
      }
    }

    await for (final int _ in generator()) {
      // 완주
    }

    final int finallyCount = log.where((String s) => s == 'finally').length;
    expect(finallyCount == 1, 'finally는 1회만 (실제: $finallyCount회)');
  });

  print('\n예외 처리 테스트\n');

  await test('finally 예외는 await for 밖에서 잡힘', () async {
    bool caught = false;
    Stream<int> generator() async* {
      try {
        yield 0;
      } finally {
        throw StateError('cleanup failed');
      }
    }

    try {
      await for (final int v in generator()) {
        if (v == 0) break;
      }
    } catch (e) {
      caught = e is StateError;
    }

    expect(caught, 'finally 예외가 await for 밖에서 잡힘');
  });

  await test('cancel 중 finally 예외는 cancel Future로', () async {
    bool cancelFailed = false;
    Stream<int> generator() async* {
      try {
        yield 0;
      } finally {
        throw StateError('cleanup failed');
      }
    }

    late final StreamSubscription<int> sub;
    sub = generator().listen((int _) {
      sub.cancel().catchError((Object e) {
        cancelFailed = e is StateError;
      });
    });

    await Future<void>.delayed(Duration(milliseconds: 20));

    expect(cancelFailed, 'finally 예외가 cancel Future로 전달');
  });

  await test('본문 예외 시 finally 실행', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        yield 1;
        throw FormatException('body error');
      } finally {
        log.add('finally');
      }
    }

    bool caught = false;
    try {
      await for (final int _ in generator()) {
        // empty
      }
    } catch (e) {
      caught = e is FormatException;
    }

    expect(log.contains('finally'), '본문 예외 시 finally 실행');
    expect(caught, '예외 전파');
  });

  await test('소비자 예외 시 생성기 finally 실행', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        for (int i = 0; i < 3; i++) {
          yield i;
        }
      } finally {
        log.add('finally');
      }
    }

    bool caught = false;
    try {
      int count = 0;
      await for (final int _ in generator()) {
        if (count == 1) {
          throw ArgumentError('consumer error');
        }
        count++;
      }
    } catch (e) {
      caught = e is ArgumentError;
    }

    expect(log.contains('finally'), '소비자 예외 시 finally 실행');
    expect(caught, '소비자 예외 전파');
  });

  print('\n경계 조건 테스트\n');

  await test('listen 전 본문 미실행', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      yield 1;
    }

    generator();
    await Future<void>.delayed(Duration(milliseconds: 10));

    expect(log.isEmpty, 'listen 전 본문 미실행');
  });

  await test('빈 스트림 정리', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        // 빈 스트림
      } finally {
        log.add('finally');
      }
    }

    await for (final int _ in generator()) {
      // empty
    }

    expect(log.contains('finally'), '빈 스트림도 finally 실행');
  });

  await test('원소 1개 스트림 완주', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        yield 0;
      } finally {
        log.add('finally');
      }
    }

    final List<int> result = await generator().toList();

    expect(result.length == 1, '원소 1개');
    expect(log.contains('finally'), 'finally 실행');
  });

  await test('두 번 listen 시 StateError', () async {
    bool caught = false;
    Stream<int> generator() async* {
      yield 1;
    }

    final Stream<int> stream = generator();
    stream.listen((int v) {});

    try {
      stream.listen((int v) {});
    } catch (e) {
      caught = e is StateError;
    }

    await Future<void>.delayed(Duration(milliseconds: 10));

    expect(caught, '두 번 listen 시 StateError');
  });

  await test('await 중 취소 시 await 완료 후 종료', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        yield 1;
        log.add('await-start');
        await Future<void>.delayed(Duration(milliseconds: 30));
        log.add('await-end');
        yield 2;
        log.add('after-yield-2');
      } finally {
        log.add('finally');
      }
    }

    late final StreamSubscription<int> sub;
    sub = generator().listen((int v) {
      if (v == 1) {
        Future<void>.delayed(Duration(milliseconds: 10)).then((_) {
          sub.cancel();
        });
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 100));

    expect(log.contains('await-end'), 'await 완료');
    expect(!log.contains('after-yield-2'), 'yield 2 다음 줄 미실행');
    expect(log.contains('finally'), 'finally 실행');
  });

  await test('yield* 중첩 정리 순서', () async {
    final List<String> log = [];
    Stream<int> inner() async* {
      try {
        for (int i = 0; i < 3; i++) {
          yield i;
        }
      } finally {
        log.add('inner-finally');
      }
    }

    Stream<int> outer() async* {
      try {
        yield* inner();
      } finally {
        log.add('outer-finally');
      }
    }

    await for (final int v in outer()) {
      if (v == 1) break;
    }

    expect(log.contains('inner-finally'), 'inner-finally 존재');
    expect(log.contains('outer-finally'), 'outer-finally 존재');
    expect(
      log.indexOf('inner-finally') < log.indexOf('outer-finally'),
      'inner 먼저, outer 나중',
    );
  });

  await test('cancel 두 번 호출 시 동일 Future', () async {
    Stream<int> generator() async* {
      try {
        for (int i = 0; i < 3; i++) {
          yield i;
        }
      } finally {
        await Future<void>.delayed(Duration(milliseconds: 10));
      }
    }

    Future<void>? future1;
    Future<void>? future2;

    late final StreamSubscription<int> sub;
    sub = generator().listen((int v) {
      if (v == 0) {
        future1 = sub.cancel();
        future2 = sub.cancel();
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 30));

    expect(identical(future1, future2), 'cancel 두 번이 같은 Future');
  });

  await test('cancel 두 번 호출 시 정리 1회', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      try {
        for (int i = 0; i < 3; i++) {
          yield i;
        }
      } finally {
        log.add('finally');
      }
    }

    late final StreamSubscription<int> sub;
    sub = generator().listen((int v) {
      if (v == 0) {
        sub.cancel();
        sub.cancel();
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 20));

    final int finallyCount = log.where((String s) => s == 'finally').length;
    expect(finallyCount == 1, 'finally 1회만 (실제: $finallyCount회)');
  });

  await test('take(0) 동작 확인', () async {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        yield 0;
      } finally {
        log.add('finally');
      }
    }

    final List<int> result = await generator().take(0).toList();

    expect(result.isEmpty, 'take(0) 결과 비어 있음');
    expect(log.contains('start'), 'take(0)도 본문 실행');
    expect(log.contains('finally'), 'take(0)도 finally 실행');
  });

  print('\n설계 A(try/finally) 테스트\n');

  await test('A: break 시 정리 실행', () async {
    final FakeResource resource = FakeResource(name: 'A');
    await for (final int v in designA_tryFinally(resource, 3)) {
      if (v == 1) break;
    }

    expect(resource.closeCount == 1, 'A: break 시 close 1회');
  });

  await test('A: 완주 시 정리 실행', () async {
    final FakeResource resource = FakeResource(name: 'A');
    await for (final int _ in designA_tryFinally(resource, 3)) {
      // 완주
    }

    expect(resource.closeCount == 1, 'A: 완주 시 close 1회');
    expect(resource.log.contains('designA: loop-done'), 'A: 루프 완료');
  });

  await test('A: first 시 정리 실행', () async {
    final FakeResource resource = FakeResource(name: 'A');
    final int first = await designA_tryFinally(resource, 3).first;

    expect(first == 0, 'A: first 값 0');
    expect(resource.closeCount == 1, 'A: first 시 close 1회');
  });

  print('\n설계 B(onCancel async) 테스트\n');

  await test('B: cancel 시 정리 완료 대기', () async {
    final FakeResource resource = FakeResource(name: 'B', closeDelayMs: 10);
    late final StreamSubscription<int> sub;
    sub = designB_onCancelAsync(resource, 3).listen((int v) {
      if (v == 1) {
        sub.cancel().then((_) {
          resource.log.add('cancel-future-done');
        });
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 50));

    expect(resource.closeCount == 1, 'B: close 완료');
    expect(resource.log.contains('designB: onCancel-end'), 'B: onCancel 완료');
    expect(resource.log.contains('B: close-end'), 'B: close-end 존재');
    expect(
      resource.log.contains('cancel-future-done'),
      'cancel-future-done 존재',
    );
    expect(
      resource.log.indexOf('B: close-end') <
          resource.log.indexOf('cancel-future-done'),
      'B: cancel Future는 정리 완료 후 완료',
    );
  });

  await test('B: 완주 시에도 onCancel 호출', () async {
    final FakeResource resource = FakeResource(name: 'B');
    await for (final int _ in designB_onCancelAsync(resource, 2)) {
      // 완주
    }

    expect(resource.closeCount == 1, 'B: 완주 시에도 close 1회');
    expect(
      resource.log.contains('designB: onCancel-begin'),
      'B: 완주 시에도 onCancel 호출',
    );
  });

  await test('B: cancel 후 add 중단', () async {
    final FakeResource resource = FakeResource(name: 'B');
    late final StreamSubscription<int> sub;
    sub = designB_onCancelAsync(resource, 5).listen((int v) {
      if (v == 1) {
        sub.cancel();
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 50));

    expect(
      resource.log.contains('designB: no-listener-after-2'),
      'B: cancel 후 add 중단 (no-listener-after-2)',
    );
    expect(!resource.log.contains('designB: before-add 3'), 'B: add 3 미실행');
  });

  print('\n설계 C(onCancel fire-and-forget) 테스트\n');

  await test('C: cancel 시 정리 대기 누락', () async {
    final FakeResource resource = FakeResource(name: 'C', closeDelayMs: 20);
    final List<String> timing = [];
    late final StreamSubscription<int> sub;
    sub = designC_onCancelFireAndForget(resource, 3).listen((int v) {
      if (v == 1) {
        sub.cancel().then((_) {
          timing.add('cancel-done');
        });
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 5));
    timing.add('after-short-wait');

    expect(timing.contains('cancel-done'), 'C: cancel Future 즉시 완료');
    expect(
      timing.indexOf('cancel-done') < timing.indexOf('after-short-wait'),
      'C: 정리 완료 전 cancel Future 완료',
    );

    await Future<void>.delayed(Duration(milliseconds: 30));
    expect(resource.closeCount == 1, 'C: 나중에 close 완료');
  });

  await test('C: onCancel 에러는 Zone으로', () async {
    final FakeResource resource = FakeResource(
      name: 'C',
      shouldFailOnClose: true,
    );
    final List<String> zoneErrors = [];
    bool cancelFutureFailed = false;

    await runZonedGuarded(
      () async {
        late final StreamSubscription<int> sub;
        sub = designC_onCancelFireAndForget(resource, 3).listen((int v) {
          if (v == 1) {
            sub
                .cancel()
                .then((_) {
                  resource.log.add('cancel-future-done');
                })
                .catchError((Object e) {
                  cancelFutureFailed = true;
                });
          }
        });

        await Future<void>.delayed(Duration(milliseconds: 50));
      },
      (Object error, StackTrace stack) {
        zoneErrors.add('zone-error: $error');
      },
    );

    expect(
      resource.log.contains('cancel-future-done'),
      'C: cancel Future 정상 완료',
    );
    expect(!cancelFutureFailed, 'C: cancel Future는 에러 없음');
    expect(zoneErrors.isNotEmpty, 'C: Zone 에러 발생');
    expect(zoneErrors[0].contains('Bad state'), 'C: Zone 에러는 cleanup failed');
  });

  await test('C: cancel 후 add 중단', () async {
    final FakeResource resource = FakeResource(name: 'C');
    late final StreamSubscription<int> sub;
    sub = designC_onCancelFireAndForget(resource, 5).listen((int v) {
      if (v == 1) {
        sub.cancel();
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 50));

    expect(
      resource.log.contains('designC: no-listener-after-2'),
      'C: cancel 후 add 중단 (no-listener-after-2)',
    );
    expect(!resource.log.contains('designC: before-add 3'), 'C: add 3 미실행');
  });

  print('\n설계 D(루프 뒤 정리) 테스트\n');

  await test('D: break 시 정리 미실행 (누수)', () async {
    final FakeResource resource = FakeResource(name: 'D');
    await for (final int v in designD_cleanupAfterLoop(resource, 3)) {
      if (v == 1) break;
    }

    expect(resource.closeCount == 0, 'D: break 시 정리 미실행 (누수)');
    expect(
      !resource.log.contains('designD: cleanup-begin'),
      'D: cleanup 코드 미실행',
    );
  });

  await test('D: 완주 시 정리 실행', () async {
    final FakeResource resource = FakeResource(name: 'D');
    await for (final int _ in designD_cleanupAfterLoop(resource, 3)) {
      // 완주
    }

    expect(resource.closeCount == 1, 'D: 완주 시 close 1회');
    expect(resource.log.contains('designD: loop-done'), 'D: 루프 완료');
  });

  await test('B: onCancel async는 에러 전파', () async {
    final FakeResource resource = FakeResource(
      name: 'B',
      shouldFailOnClose: true,
    );
    bool cancelFutureFailed = false;

    late final StreamSubscription<int> sub;
    sub = designB_onCancelAsync(resource, 3).listen((int v) {
      if (v == 1) {
        sub.cancel().catchError((Object e) {
          cancelFutureFailed = e is StateError;
        });
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 50));

    expect(cancelFutureFailed, 'B: cancel Future는 StateError로 완료');
  });

  await test('B: 늦게 listen해도 모든 값 수신', () async {
    final FakeResource resource = FakeResource(name: 'B');
    final Stream<int> stream = designB_onCancelAsync(resource, 3);

    await Future<void>.delayed(Duration(milliseconds: 5));
    final List<int> result = await stream.toList();

    expect(result.length == 3, 'B: 늦게 listen해도 3개 수신');
    expect(result[0] == 0 && result[1] == 1 && result[2] == 2, 'B: 값은 0,1,2');
    expect(resource.closeCount == 1, 'B: close 1회');
  });

  await test('B: listen하지 않으면 자원 미할당', () async {
    final FakeResource resource = FakeResource(name: 'B');
    designB_onCancelAsync(resource, 3);

    await Future<void>.delayed(Duration(milliseconds: 50));

    expect(resource.openCount == 0, 'B: listen 없으면 open 0회');
    expect(resource.closeCount == 0, 'B: listen 없으면 close 0회');
  });

  await test('C: 늦게 listen해도 모든 값 수신', () async {
    final FakeResource resource = FakeResource(name: 'C');
    final Stream<int> stream = designC_onCancelFireAndForget(resource, 3);

    await Future<void>.delayed(Duration(milliseconds: 5));
    final List<int> result = await stream.toList();

    expect(result.length == 3, 'C: 늦게 listen해도 3개 수신');
    expect(result[0] == 0 && result[1] == 1 && result[2] == 2, 'C: 값은 0,1,2');
    expect(resource.closeCount == 1, 'C: close 1회');
  });

  await test('C: listen하지 않으면 자원 미할당', () async {
    final FakeResource resource = FakeResource(name: 'C');
    designC_onCancelFireAndForget(resource, 3);

    await Future<void>.delayed(Duration(milliseconds: 50));

    expect(resource.openCount == 0, 'C: listen 없으면 open 0회');
    expect(resource.closeCount == 0, 'C: listen 없으면 close 0회');
  });

  print('\n=== 테스트 결과 ===');
  print('전체: ${allTests.length}개');
  print('통과: ${allTests.length - failedTests.length}개');
  print('실패: ${failedTests.length}개');

  if (failedTests.isNotEmpty) {
    print('\n실패한 테스트:');
    for (final String failure in failedTests) {
      print('  - $failure');
    }
    exit(1);
  }

  print('\n모든 테스트 통과!');
  exit(0);
}
