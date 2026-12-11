import 'dart:isolate';

int topLevelCounter = 0;

Future<TopLevelRunResult> topLevelStateWithRun() async {
  topLevelCounter = 10;
  final int isolateValue = await Isolate.run(() {
    topLevelCounter += 1;
    return topLevelCounter;
  });
  final int mainValue = topLevelCounter;
  return TopLevelRunResult(isolateValue: isolateValue, mainValue: mainValue);
}

void _workerEntryPoint(SendPort replyPort) {
  topLevelCounter += 1;
  replyPort.send(topLevelCounter);
}

Future<TopLevelSpawnResult> topLevelStateWithSpawn() async {
  topLevelCounter = 10;
  final receivePort = ReceivePort();
  await Isolate.spawn(_workerEntryPoint, receivePort.sendPort);
  final int isolateValue = await receivePort.first as int;
  final int mainValue = topLevelCounter;
  return TopLevelSpawnResult(isolateValue: isolateValue, mainValue: mainValue);
}

class TopLevelRunResult {
  final int isolateValue;
  final int mainValue;

  TopLevelRunResult({required this.isolateValue, required this.mainValue});
}

class TopLevelSpawnResult {
  final int isolateValue;
  final int mainValue;

  TopLevelSpawnResult({required this.isolateValue, required this.mainValue});
}
