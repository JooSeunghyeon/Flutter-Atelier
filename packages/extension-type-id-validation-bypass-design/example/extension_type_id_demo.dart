import 'dart:convert';

import 'package:extension_type_id_validation_bypass_design/class_wrapper_ids.dart';
import 'package:extension_type_id_validation_bypass_design/id_validation_error.dart';
import 'package:extension_type_id_validation_bypass_design/naive_extension_type_ids.dart';
import 'package:extension_type_id_validation_bypass_design/validated_extension_type_ids.dart';

void main() {
  print('=== 재현 A: NaiveExtensionTypeIds ===\n');
  demonstrateNaive();
  print('\n=== 설계 B: ValidatedExtensionTypeIds ===\n');
  demonstrateValidated();
  print('\n=== 설계 C: ClassWrapperIds ===\n');
  demonstrateClassWrapper();
}

void demonstrateNaive() {
  final NaiveEmail badEmail = NaiveEmail('not-an-email');
  print('Email(\'not-an-email\') 수락: value=${badEmail.value}');
  final NaiveUserId fromAs = 42 as NaiveUserId;
  print('(42 as UserId).value=${fromAs.value}');
  final NaiveOrderId order = NaiveOrderId(7);
  final NaiveUserId crossed = (order as Object) as NaiveUserId;
  print('(order as Object) as UserId: value=${crossed.value}');
  print('OrderId(7) is UserId: ${NaiveOrderId(7) is NaiveUserId}');
  print('7 is UserId: ${7 is NaiveUserId}');
  final Map<NaiveUserId, String> map = <NaiveUserId, String>{
    NaiveUserId(7): 'alice',
  };
  final Map<Object?, Object?> erased = map as Map<Object?, Object?>;
  print('erased[OrderId(7)]: ${erased[NaiveOrderId(7)]}');
  print('map[7 as UserId]: ${map[7 as NaiveUserId]}');
  final List<NaiveUserId> castList = <int>[-1, 0, 7] as List<NaiveUserId>;
  print('List<int> as List<UserId> first/last: ${castList.first.value}/${castList.last.value}');
  final NaiveUserId fromJson = jsonDecode('-5') as NaiveUserId;
  print('jsonDecode(\'-5\') as UserId: ${fromJson.value}');
}

void demonstrateValidated() {
  try {
    ValidatedUserId.parse(0);
  } on IdValidationException catch (error) {
    print('parse(0) 거절: ${error.code.name}');
  }
  final ValidatedUserId bypass = (-1 as ValidatedUserId);
  print('(-1 as ValidatedUserId) 우회 value=${bypass.value}');
  print('-1 is ValidatedUserId: ${-1 is ValidatedUserId}');
  print('ValidatedOrderId(1) is ValidatedUserId: ${ValidatedOrderId.parse(1) is ValidatedUserId}');
  final Map<ValidatedUserId, String> map = <ValidatedUserId, String>{
    ValidatedUserId.parse(1): 'alice',
  };
  print('map[OrderId(1)] 교차 조회: ${map[ValidatedOrderId.parse(1) as Object]}');
}

void demonstrateClassWrapper() {
  print('7 is ClassUserId: ${7 is ClassUserId}');
  Object? castError;
  try {
    // ignore: unnecessary_cast
    final ClassUserId _ = 7 as ClassUserId;
  } catch (error) {
    castError = error;
  }
  print('7 as ClassUserId 예외: ${castError.runtimeType}');
  final ClassUserId user = ClassUserId.parse(1);
  final ClassOrderId order = ClassOrderId.parse(1);
  print('UserId==OrderId 같은 int: ${user == order}');
  final Map<ClassUserId, String> map = <ClassUserId, String>{user: 'alice'};
  print('erased map[OrderId]: ${(map as Map<Object?, Object?>)[order]}');
  Object? listCastError;
  try {
    final List<ClassUserId> _ = <int>[1, 2] as List<ClassUserId>;
  } catch (error) {
    listCastError = error;
  }
  print('List<int> as List<ClassUserId> 예외: ${listCastError.runtimeType}');
}
