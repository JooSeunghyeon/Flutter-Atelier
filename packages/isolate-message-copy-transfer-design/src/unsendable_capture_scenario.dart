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
  final receivePort = ReceivePort();
  try {
    await Isolate.run(() {
      return receivePort;
    });
    return UnsendableResult(errorMessage: null, didSucceed: true);
  } catch (e) {
    return UnsendableResult(errorMessage: e.toString(), didSucceed: false);
  } finally {
    receivePort.close();
  }
}

Future<UnsendableResult> unsendableReceivePortNested() async {
  final receivePort = ReceivePort();
  try {
    final container = PortContainer(receivePort);
    await Isolate.run(() {
      return container;
    });
    return UnsendableResult(errorMessage: null, didSucceed: true);
  } catch (e) {
    return UnsendableResult(errorMessage: e.toString(), didSucceed: false);
  } finally {
    receivePort.close();
  }
}

Future<UnsendableResult> unsendableReceivePortInList() async {
  final receivePort = ReceivePort();
  try {
    final list = [1, 2, receivePort];
    await Isolate.run(() {
      return list;
    });
    return UnsendableResult(errorMessage: null, didSucceed: true);
  } catch (e) {
    return UnsendableResult(errorMessage: e.toString(), didSucceed: false);
  } finally {
    receivePort.close();
  }
}
