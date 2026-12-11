import 'dart:isolate';

class SendPortChannelResult {
  final int result;
  final bool succeeded;

  SendPortChannelResult({required this.result, required this.succeeded});
}

Future<SendPortChannelResult> sendPortChannelWithRun() async {
  final receivePort = ReceivePort();
  final sendPort = receivePort.sendPort;
  Isolate.run(() {
    final sum = 10 + 20;
    sendPort.send(sum);
  });
  final int result =
      await receivePort.first.timeout(Duration(seconds: 5)) as int;
  return SendPortChannelResult(result: result, succeeded: true);
}

void _workerWithSendPort(SendPort replyPort) {
  final sum = 15 + 25;
  replyPort.send(sum);
}

Future<SendPortChannelResult> sendPortChannelWithSpawn() async {
  final receivePort = ReceivePort();
  await Isolate.spawn(_workerWithSendPort, receivePort.sendPort);
  final int result =
      await receivePort.first.timeout(Duration(seconds: 5)) as int;
  return SendPortChannelResult(result: result, succeeded: true);
}

class RequestMessage {
  final int a;
  final int b;
  final SendPort replyPort;

  RequestMessage({required this.a, required this.b, required this.replyPort});
}

void _workerWithRequest(RequestMessage message) {
  final sum = message.a + message.b;
  message.replyPort.send(sum);
}

Future<SendPortChannelResult> sendPortRequestResponse() async {
  final receivePort = ReceivePort();
  final request = RequestMessage(
    a: 100,
    b: 200,
    replyPort: receivePort.sendPort,
  );
  await Isolate.spawn(_workerWithRequest, request);
  final int result =
      await receivePort.first.timeout(Duration(seconds: 5)) as int;
  return SendPortChannelResult(result: result, succeeded: true);
}
