import 'dart:async';

import 'fake_resource.dart';

Stream<int> designA_tryFinally(FakeResource resource, int count) async* {
  resource.open();
  try {
    for (int i = 0; i < count; i++) {
      resource.log.add('designA: before-yield $i');
      yield i;
      resource.log.add('designA: after-yield $i');
    }
    resource.log.add('designA: loop-done');
  } finally {
    resource.log.add('designA: finally-begin');
    await resource.close();
    resource.log.add('designA: finally-end');
  }
}

Stream<int> designB_onCancelAsync(FakeResource resource, int count) {
  late final StreamController<int> controller;
  controller = StreamController<int>(
    onListen: () {
      resource.open();
      Future<void>.microtask(() async {
        try {
          for (int i = 0; i < count; i++) {
            if (!controller.hasListener) {
              resource.log.add('designB: no-listener-after-$i');
              break;
            }
            resource.log.add('designB: before-add $i');
            controller.add(i);
            resource.log.add('designB: after-add $i');
            await Future<void>.delayed(Duration.zero);
          }
          resource.log.add('designB: loop-done');
        } catch (e) {
          resource.log.add('designB: error $e');
          controller.addError(e);
        } finally {
          resource.log.add('designB: before-close-controller');
          await controller.close();
          resource.log.add('designB: after-close-controller');
        }
      });
    },
    onCancel: () async {
      resource.log.add('designB: onCancel-begin');
      await resource.close();
      resource.log.add('designB: onCancel-end');
    },
  );

  return controller.stream;
}

Stream<int> designC_onCancelFireAndForget(FakeResource resource, int count) {
  late final StreamController<int> controller;
  controller = StreamController<int>(
    onListen: () {
      resource.open();
      Future<void>.microtask(() async {
        try {
          for (int i = 0; i < count; i++) {
            if (!controller.hasListener) {
              resource.log.add('designC: no-listener-after-$i');
              break;
            }
            resource.log.add('designC: before-add $i');
            controller.add(i);
            resource.log.add('designC: after-add $i');
            await Future<void>.delayed(Duration.zero);
          }
          resource.log.add('designC: loop-done');
        } catch (e) {
          resource.log.add('designC: error $e');
          controller.addError(e);
        } finally {
          resource.log.add('designC: before-close-controller');
          await controller.close();
          resource.log.add('designC: after-close-controller');
        }
      });
    },
    onCancel: () {
      resource.log.add('designC: onCancel-begin');
      resource.close().then((_) {
        resource.log.add('designC: onCancel-end');
      });
    },
  );

  return controller.stream;
}

Stream<int> designD_cleanupAfterLoop(FakeResource resource, int count) async* {
  resource.open();
  for (int i = 0; i < count; i++) {
    resource.log.add('designD: before-yield $i');
    yield i;
    resource.log.add('designD: after-yield $i');
  }
  resource.log.add('designD: loop-done');
  resource.log.add('designD: cleanup-begin');
  await resource.close();
  resource.log.add('designD: cleanup-end');
}
