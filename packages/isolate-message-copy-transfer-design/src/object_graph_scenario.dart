import 'dart:isolate';

Future<ObjectGraphResult> objectGraphSharing() async {
  final inner = [1];
  final outer = [inner, inner];
  final List<dynamic> copiedOuter = await Isolate.run(() => outer);
  return ObjectGraphResult(
    innerIdentical: identical(inner, copiedOuter[0]),
    innerSelfIdentical: identical(copiedOuter[0], copiedOuter[1]),
    outerIdentical: identical(outer, copiedOuter),
  );
}

Future<NestedObjectGraphResult> nestedObjectGraphSharing() async {
  final a = [1, 2];
  final b = [a];
  final c = [a, b];
  final List<dynamic> copiedC = await Isolate.run(() => c);
  final copiedA = copiedC[0] as List<int>;
  final copiedB = copiedC[1] as List<dynamic>;
  final copiedAFromB = copiedB[0] as List<int>;
  return NestedObjectGraphResult(
    aIdentical: identical(a, copiedA),
    aFromBIdentical: identical(copiedA, copiedAFromB),
    originalAIdentical: identical(a, copiedAFromB),
  );
}

class ObjectGraphResult {
  final bool innerIdentical;
  final bool innerSelfIdentical;
  final bool outerIdentical;

  ObjectGraphResult({
    required this.innerIdentical,
    required this.innerSelfIdentical,
    required this.outerIdentical,
  });
}

class NestedObjectGraphResult {
  final bool aIdentical;
  final bool aFromBIdentical;
  final bool originalAIdentical;

  NestedObjectGraphResult({
    required this.aIdentical,
    required this.aFromBIdentical,
    required this.originalAIdentical,
  });
}
