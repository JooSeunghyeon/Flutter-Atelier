import 'dart:isolate';

class UnsendableResult {
  final String? errorMessage;
  final bool didSucceed;

  UnsendableResult({required this.errorMessage, required this.didSucceed});
}

class PortContainer {
  final ReceivePort port;

  PortContainer(this.port);
}

Future<UnsendableResult> unsendableReceivePortDirect() async {
  try {
    final receivePort = ReceivePort();
    await Isolate.run(() {
      return receivePort;
    });
    receivePort.close();
    return UnsendableResult(errorMessage: null, didSucceed: true);
  } catch (e) {
    return UnsendableResult(errorMessage: e.toString(), didSucceed: false);
  }
}

Future<UnsendableResult> unsendableReceivePortNested() async {
  try {
    final receivePort = ReceivePort();
    final container = PortContainer(receivePort);
    await Isolate.run(() {
      return container;
    });
    receivePort.close();
    return UnsendableResult(errorMessage: null, didSucceed: true);
  } catch (e) {
    return UnsendableResult(errorMessage: e.toString(), didSucceed: false);
  }
}

Future<UnsendableResult> unsendableReceivePortInList() async {
  try {
    final receivePort = ReceivePort();
    final list = [1, 2, receivePort];
    await Isolate.run(() {
      return list;
    });
    receivePort.close();
    return UnsendableResult(errorMessage: null, didSucceed: true);
  } catch (e) {
    return UnsendableResult(errorMessage: e.toString(), didSucceed: false);
  }
}
