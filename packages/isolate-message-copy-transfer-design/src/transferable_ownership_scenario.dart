import 'dart:isolate';
import 'dart:typed_data';

class TransferableResult {
  final List<int>? receivedData;
  final String? firstError;
  final String? secondError;

  TransferableResult({
    required this.receivedData,
    required this.firstError,
    required this.secondError,
  });
}

Future<TransferableResult> transferableOwnershipTransfer() async {
  final data = Uint8List.fromList([1, 2, 3, 4]);
  final transferable = TransferableTypedData.fromList([data]);
  final receivedTransferable = await Isolate.run(() => transferable);
  final receivedData = receivedTransferable.materialize().asUint8List();
  String? firstError;
  try {
    transferable.materialize();
  } catch (e) {
    firstError = e.toString();
  }
  String? secondError;
  try {
    transferable.materialize();
  } catch (e) {
    secondError = e.toString();
  }
  return TransferableResult(
    receivedData: receivedData.toList(),
    firstError: firstError,
    secondError: secondError,
  );
}

class NormalCopyResult {
  final List<int> originalData;
  final List<int> receivedData;
  final bool areIdentical;

  NormalCopyResult({
    required this.originalData,
    required this.receivedData,
    required this.areIdentical,
  });
}

Future<NormalCopyResult> normalCopyComparison() async {
  final data = Uint8List.fromList([1, 2, 3, 4]);
  final receivedData = await Isolate.run(() => data);
  return NormalCopyResult(
    originalData: data.toList(),
    receivedData: receivedData.toList(),
    areIdentical: identical(data, receivedData),
  );
}

class LargeTransferableResult {
  final int originalLength;
  final int receivedLength;
  final bool firstElementMatches;
  final bool lastElementMatches;
  final String? materializeError;

  LargeTransferableResult({
    required this.originalLength,
    required this.receivedLength,
    required this.firstElementMatches,
    required this.lastElementMatches,
    required this.materializeError,
  });
}

Future<LargeTransferableResult> largeTransferableData() async {
  final data = Uint8List(1024);
  data[0] = 42;
  data[1023] = 99;
  final transferable = TransferableTypedData.fromList([data]);
  final receivedTransferable = await Isolate.run(() => transferable);
  final receivedData = receivedTransferable.materialize().asUint8List();
  String? materializeError;
  try {
    transferable.materialize();
  } catch (e) {
    materializeError = e.toString();
  }
  return LargeTransferableResult(
    originalLength: data.length,
    receivedLength: receivedData.length,
    firstElementMatches: receivedData[0] == 42,
    lastElementMatches: receivedData[1023] == 99,
    materializeError: materializeError,
  );
}
