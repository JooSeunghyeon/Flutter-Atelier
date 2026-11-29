import 'dart:async';
import 'dart:io';

import 'fake_resource.dart';
import 'cancel_cleanup_streams.dart';

Future<void> main() async {
  print('=== async* 취소 시 정리(finally, cancel 대기, onCancel) 동작 확인 ===\n');

  int checkCount = 0;
  int passedCount = 0;

  void check(bool condition, String message) {
    checkCount++;
    if (condition) {
      passedCount++;
      print('✓ $message');
    } else {
      print('✗ $message');
      exit(1);
    }
  }

  print('1. break 시 finally 실행과 다음 줄 미실행');
  {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        for (int i = 0; i < 3; i++) {
          log.add('before-yield $i');
          yield i;
          log.add('after-yield $i');
        }
        log.add('loop-done');
      } finally {
        log.add('finally-begin');
        await Future<void>.delayed(Duration(milliseconds: 10));
        log.add('finally-end');
      }
    }

    await for (final int v in generator()) {
      log.add('got $v');
      if (v == 0) break;
    }
    log.add('after-loop');

    check(log.contains('got 0'), 'yield 0 받음');
    check(!log.contains('after-yield 0'), 'break 시 yield 다음 줄 미실행');
    check(log.contains('finally-begin'), 'finally 실행됨');
    check(log.contains('finally-end'), 'finally 안 await 완료');
    check(
      log.indexOf('finally-end') < log.indexOf('after-loop'),
      'finally 완료 후 루프 뒤 코드 실행',
    );
    print('  로그: ${log.join(', ')}\n');
  }

  print('2. cancel()이 반환한 Future가 finally 완료를 기다림');
  {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        for (int i = 0; i < 3; i++) {
          log.add('before-yield $i');
          yield i;
          log.add('after-yield $i');
        }
      } finally {
        log.add('finally-begin');
        await Future<void>.delayed(Duration(milliseconds: 10));
        log.add('finally-end');
      }
    }

    late final StreamSubscription<int> sub;
    sub = generator().listen((int v) {
      log.add('got $v');
      if (v == 0) {
        log.add('cancel-call');
        sub.cancel().then((_) {
          log.add('cancel-done');
        });
        log.add('cancel-returned');
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 50));

    check(log.contains('got 0'), 'yield 0 받음');
    check(log.contains('cancel-call'), 'cancel() 호출');
    check(
      log.indexOf('cancel-returned') < log.indexOf('finally-begin'),
      'cancel()은 즉시 Future 반환',
    );
    check(
      log.indexOf('finally-end') < log.indexOf('cancel-done'),
      'cancel Future는 finally 완료 후 완료',
    );
    print('  로그: ${log.join(', ')}\n');
  }

  print('3. finally에서 예외 시 await for 밖에서 잡힘');
  {
    bool caughtInAwaitFor = false;
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        for (int i = 0; i < 3; i++) {
          log.add('yield $i');
          yield i;
        }
      } finally {
        log.add('finally-begin');
        throw StateError('cleanup failed');
      }
    }

    try {
      await for (final int v in generator()) {
        log.add('got $v');
        if (v == 0) break;
      }
    } catch (e) {
      log.add('caught: $e');
      caughtInAwaitFor = e is StateError;
    }

    check(caughtInAwaitFor, 'finally 예외가 await for 밖에서 잡힘');
    print('  로그: ${log.join(', ')}\n');
  }

  print('4. cancel() 중 finally 예외는 cancel Future로 전달');
  {
    bool cancelFutureFailed = false;
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        for (int i = 0; i < 3; i++) {
          log.add('yield $i');
          yield i;
        }
      } finally {
        log.add('finally-begin');
        throw StateError('cleanup failed');
      }
    }

    late final StreamSubscription<int> sub;
    sub = generator().listen((int v) {
      log.add('got $v');
      if (v == 0) {
        sub.cancel().catchError((Object e) {
          log.add('cancel-error: $e');
          cancelFutureFailed = e is StateError;
        });
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 20));

    check(cancelFutureFailed, 'finally 예외가 cancel Future로 전달');
    print('  로그: ${log.join(', ')}\n');
  }

  print('5. first는 정리 완료 후 값 반환');
  {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        for (int i = 0; i < 3; i++) {
          log.add('yield $i');
          yield i;
        }
      } finally {
        log.add('finally-begin');
        await Future<void>.delayed(Duration(milliseconds: 20));
        log.add('finally-end');
      }
    }

    log.add('before-first');
    final int first = await generator().first;
    log.add('first=$first');

    check(log.contains('finally-begin'), 'first는 finally 실행');
    check(
      log.indexOf('finally-end') < log.indexOf('first=$first'),
      'first는 정리 완료 후 반환',
    );
    print('  로그: ${log.join(', ')}\n');
  }

  print('6. take(2)는 필요한 만큼만 평가');
  {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        for (int i = 0; i < 5; i++) {
          log.add('before-yield $i');
          yield i;
          log.add('after-yield $i');
        }
        log.add('loop-done');
      } finally {
        log.add('finally');
      }
    }

    final List<int> result = await generator().take(2).toList();

    check(
      result.length == 2 && result[0] == 0 && result[1] == 1,
      'take(2) 결과 [0, 1]',
    );
    check(log.contains('before-yield 1'), 'yield 1까지 실행');
    check(!log.contains('before-yield 2'), 'yield 2는 미실행');
    check(log.contains('finally'), 'finally 실행');
    print('  로그: ${log.join(', ')}\n');
  }

  print('7. await 중 취소 시 await 완료 후 다음 yield에서 종료');
  {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        log.add('yield 1');
        yield 1;
        log.add('await-start');
        await Future<void>.delayed(Duration(milliseconds: 30));
        log.add('await-end');
        log.add('yield 2');
        yield 2;
        log.add('after-yield 2');
      } finally {
        log.add('finally');
      }
    }

    late final StreamSubscription<int> sub;
    sub = generator().listen((int v) {
      log.add('got $v');
      if (v == 1) {
        Future<void>.delayed(Duration(milliseconds: 10)).then((_) {
          log.add('cancel-call');
          sub.cancel().then((_) {
            log.add('cancel-done');
          });
        });
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 100));

    check(log.contains('got 1'), 'yield 1 받음');
    check(log.contains('await-end'), 'await 완료');
    check(!log.contains('got 2'), 'yield 2는 전달되지 않음');
    check(!log.contains('after-yield 2'), 'yield 2 다음 줄 미실행');
    check(log.contains('finally'), 'finally 실행');
    print('  로그: ${log.join(', ')}\n');
  }

  print('8. yield* 중첩 시 정리 순서');
  {
    final List<String> log = [];
    Stream<int> inner() async* {
      log.add('inner-start');
      try {
        for (int i = 0; i < 3; i++) {
          log.add('inner-yield $i');
          yield i;
        }
      } finally {
        log.add('inner-finally');
      }
    }

    Stream<int> outer() async* {
      log.add('outer-start');
      try {
        yield* inner();
      } finally {
        log.add('outer-finally');
      }
    }

    await for (final int v in outer()) {
      log.add('got $v');
      if (v == 1) break;
    }

    check(log.contains('got 1'), 'yield 1 받음');
    check(
      log.indexOf('inner-finally') < log.indexOf('outer-finally'),
      'inner finally 먼저, outer finally 나중',
    );
    print('  로그: ${log.join(', ')}\n');
  }

  print('9. cancel() 두 번 호출 시 동일 Future·정리 1회');
  {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        for (int i = 0; i < 3; i++) {
          log.add('yield $i');
          yield i;
        }
      } finally {
        log.add('finally');
      }
    }

    Future<void>? future1;
    Future<void>? future2;

    late final StreamSubscription<int> sub;
    sub = generator().listen((int v) {
      log.add('got $v');
      if (v == 0) {
        future1 = sub.cancel();
        future2 = sub.cancel();
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 20));

    check(identical(future1, future2), 'cancel() 두 번이 같은 Future 반환');
    final int finallyCount = log.where((String s) => s == 'finally').length;
    check(finallyCount == 1, 'finally는 1회만 실행 (실제: $finallyCount회)');
    print('  로그: ${log.join(', ')}\n');
  }

  print('10. 본문 예외 시 finally 실행');
  {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        log.add('yield 1');
        yield 1;
        log.add('throw');
        throw FormatException('body error');
      } finally {
        log.add('finally');
      }
    }

    bool caught = false;
    try {
      await for (final int v in generator()) {
        log.add('got $v');
      }
    } catch (e) {
      log.add('caught');
      caught = e is FormatException;
    }

    check(log.contains('finally'), '본문 예외 시 finally 실행');
    check(caught, '예외가 await for 밖으로 전파');
    print('  로그: ${log.join(', ')}\n');
  }

  print('11. 소비자 루프 본문 예외 시 생성기 finally 실행');
  {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      try {
        for (int i = 0; i < 3; i++) {
          log.add('yield $i');
          yield i;
        }
      } finally {
        log.add('finally');
      }
    }

    bool caught = false;
    try {
      await for (final int v in generator()) {
        log.add('got $v');
        if (v == 1) {
          throw ArgumentError('consumer error');
        }
      }
    } catch (e) {
      log.add('caught');
      caught = e is ArgumentError;
    }

    check(log.contains('finally'), '소비자 예외 시에도 finally 실행');
    check(caught, '소비자 예외가 밖으로 전파');
    print('  로그: ${log.join(', ')}\n');
  }

  print('12. listen 전에는 본문 미실행');
  {
    final List<String> log = [];
    Stream<int> generator() async* {
      log.add('start');
      yield 1;
    }

    generator();
    await Future<void>.delayed(Duration(milliseconds: 10));

    check(log.isEmpty, 'listen 전에는 본문 미실행');
    print('  로그: ${log.join(', ')}\n');
  }

  print('13. 같은 스트림 두 번 listen 시 StateError');
  {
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

    check(caught, '같은 스트림 두 번 listen 시 StateError');
    print('');
  }

  print('\n=== 설계 비교 ===\n');

  print('A. try/finally 설계: break 시 정리 실행');
  {
    final FakeResource resource = FakeResource(name: 'A');
    await for (final int v in designA_tryFinally(resource, 3)) {
      if (v == 1) break;
    }

    check(resource.closeCount == 1, 'A: break 시 close 1회');
    check(resource.log.contains('designA: finally-begin'), 'A: finally 실행');
    print('  로그: ${resource.log.join(', ')}\n');
  }

  print('B. onCancel async 설계: cancel 시 정리 완료 대기');
  {
    final FakeResource resource = FakeResource(name: 'B', closeDelayMs: 10);
    late final StreamSubscription<int> sub;
    sub = designB_onCancelAsync(resource, 3).listen((int v) {
      if (v == 1) {
        sub.cancel();
      }
    });

    await Future<void>.delayed(Duration(milliseconds: 50));

    check(resource.closeCount == 1, 'B: cancel 시 close 1회');
    check(resource.log.contains('designB: onCancel-begin'), 'B: onCancel 실행');
    check(resource.log.contains('designB: onCancel-end'), 'B: onCancel 완료');
    print('  로그: ${resource.log.join(', ')}\n');
  }

  print('C. onCancel fire-and-forget 설계: 정리 대기 누락');
  {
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

    await Future<void>.delayed(Duration(milliseconds: 30));

    check(resource.log.contains('designC: onCancel-begin'), 'C: onCancel 호출');
    check(
      timing.indexOf('cancel-done') < timing.indexOf('after-short-wait'),
      'C: cancel Future가 정리 완료를 기다리지 않음',
    );
    check(resource.closeCount == 1, 'C: 나중에 close 완료 (대기 누락)');
    print('  타이밍: ${timing.join(', ')}');
    print('  로그: ${resource.log.join(', ')}\n');
  }

  print('D. 루프 뒤 정리 설계: break 시 정리 미실행 (누수)');
  {
    final FakeResource resource = FakeResource(name: 'D');
    await for (final int v in designD_cleanupAfterLoop(resource, 3)) {
      if (v == 1) break;
    }

    check(resource.closeCount == 0, 'D: break 시 close 미실행 (누수)');
    check(!resource.log.contains('designD: cleanup-begin'), 'D: 정리 코드 미실행');
    print('  로그: ${resource.log.join(', ')}\n');
  }

  print('E. 설계 C의 close 실패가 Zone으로 전파되는지 검증');
  {
    List<Object> zoneErrors = <Object>[];
    await runZonedGuarded(
      () async {
        final FakeResource resource = FakeResource(
          name: 'C-zone',
          shouldFailOnClose: true,
        );
        final Stream<int> stream = designC_onCancelFireAndForget(resource, 3);
        await stream.take(1).toList();
        await Future<void>.delayed(Duration(milliseconds: 50));
      },
      (Object error, StackTrace stack) {
        zoneErrors.add(error);
      },
    );
    check(zoneErrors.length == 1, 'C: close 실패 시 Zone에 에러 1개');
    check(zoneErrors.first is StateError, 'C: Zone 에러는 StateError');
    print('  Zone 에러 개수: ${zoneErrors.length}\n');
  }

  print('=== 설계 비교 요약 ===\n');
  print('| 설계 | break/cancel 시 정리 | 정리 완료 대기 | 정리 예외 전파 |');
  print('|------|-------------------|--------------|--------------|');
  print('| A(try/finally) | 실행 | 대기함 | await for/cancel Future로 |');
  print('| B(onCancel async) | 실행 | 대기함 | cancel Future로 |');
  print('| C(onCancel fire-forget) | 실행 | 대기 안 함 | Zone 에러로 |');
  print('| D(루프 뒤) | 미실행 (누수) | - | - |');
  print('');

  print('=== 검증 결과 ===');
  print('전체 검사: $checkCount개');
  print('통과: $passedCount개');

  if (checkCount == passedCount) {
    print('\nALL_CHECKS_PASSED');
    exit(0);
  } else {
    print('\n일부 검사 실패');
    exit(1);
  }
}
