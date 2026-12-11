import 'dart:isolate';
import 'dart:typed_data';

class Box {
  final List<int> items;

  Box(this.items);
}

Future<CaptureListResult> captureListMutation() async {
  final List<int> originalList = [1, 2, 3];
  final List<int> returnedList = await Isolate.run(() {
    originalList.add(4);
    return originalList;
  });
  return CaptureListResult(
    original: originalList,
    returned: returnedList,
    areIdentical: identical(originalList, returnedList),
  );
}

Future<CaptureBoxResult> captureBoxMutation() async {
  final box = Box([1, 2]);
  final Box returnedBox = await Isolate.run(() {
    box.items.add(3);
    return box;
  });
  return CaptureBoxResult(
    originalItems: box.items,
    returnedItems: returnedBox.items,
    areIdentical: identical(box, returnedBox),
    itemsIdentical: identical(box.items, returnedBox.items),
  );
}

Future<CaptureUint8ListResult> captureUint8ListMutation() async {
  final data = Uint8List.fromList([9, 9]);
  final Uint8List returnedData = await Isolate.run(() {
    data[0] = 1;
    return data;
  });
  return CaptureUint8ListResult(
    original: data,
    returned: returnedData,
    areIdentical: identical(data, returnedData),
  );
}

Future<ConstStringResult> constStringIdentity() async {
  const String str = 'hello';
  final String returnedStr = await Isolate.run(() => str);
  return ConstStringResult(
    original: str,
    returned: returnedStr,
    areIdentical: identical(str, returnedStr),
  );
}

class CaptureListResult {
  final List<int> original;
  final List<int> returned;
  final bool areIdentical;

  CaptureListResult({
    required this.original,
    required this.returned,
    required this.areIdentical,
  });
}

class CaptureBoxResult {
  final List<int> originalItems;
  final List<int> returnedItems;
  final bool areIdentical;
  final bool itemsIdentical;

  CaptureBoxResult({
    required this.originalItems,
    required this.returnedItems,
    required this.areIdentical,
    required this.itemsIdentical,
  });
}

class CaptureUint8ListResult {
  final Uint8List original;
  final Uint8List returned;
  final bool areIdentical;

  CaptureUint8ListResult({
    required this.original,
    required this.returned,
    required this.areIdentical,
  });
}

class ConstStringResult {
  final String original;
  final String returned;
  final bool areIdentical;

  ConstStringResult({
    required this.original,
    required this.returned,
    required this.areIdentical,
  });
}
