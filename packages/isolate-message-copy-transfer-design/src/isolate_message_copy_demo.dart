import 'capture_copy_scenario.dart';
import 'top_level_state_scenario.dart';
import 'object_graph_scenario.dart';
import 'unsendable_capture_scenario.dart';
import 'sendport_channel_scenario.dart';
import 'transferable_ownership_scenario.dart';
import 'error_propagation_scenario.dart';

void main() async {
  print('=== 재현 A: 캡처 복사 ===');
  final listResult = await captureListMutation();
  print(
    '가변 List: 원본 ${listResult.original}, 반환 ${listResult.returned}, identical=${listResult.areIdentical}',
  );
  final boxResult = await captureBoxMutation();
  print(
    '사용자 클래스 Box: 원본 items ${boxResult.originalItems}, 반환 items ${boxResult.returnedItems}, identical=${boxResult.areIdentical}',
  );
  final uint8Result = await captureUint8ListMutation();
  print(
    'Uint8List: 원본 ${uint8Result.original}, 반환 ${uint8Result.returned}, identical=${uint8Result.areIdentical}',
  );
  final constStrResult = await constStringIdentity();
  print(
    'const 문자열: 원본 "${constStrResult.original}", 반환 "${constStrResult.returned}", identical=${constStrResult.areIdentical}',
  );
  print('');
  print('=== 재현 B: 최상위 변수 분리 ===');
  final runResult = await topLevelStateWithRun();
  print(
    'Isolate.run: isolate 쪽 ${runResult.isolateValue}, main 쪽 ${runResult.mainValue}',
  );
  final spawnResult = await topLevelStateWithSpawn();
  print(
    'Isolate.spawn: isolate 쪽 ${spawnResult.isolateValue}, main 쪽 ${spawnResult.mainValue}',
  );
  print('');
  print('=== 재현 C: 객체 그래프 복사 ===');
  final graphResult = await objectGraphSharing();
  print(
    '복사본 내부 공유: identical(copied[0], copied[1])=${graphResult.innerSelfIdentical}, identical(copied[0], original)=${graphResult.innerIdentical}',
  );
  final nestedResult = await nestedObjectGraphSharing();
  print(
    '중첩 그래프: 복사본 내부 identical(copiedA, copiedAFromB)=${nestedResult.aFromBIdentical}, 원본과 identical=${nestedResult.originalAIdentical}',
  );
  print('');
  print('=== 실패 D: 전송 불가 ReceivePort ===');
  final unsendableDirect = await unsendableReceivePortDirect();
  if (!unsendableDirect.didSucceed) {
    final message = unsendableDirect.errorMessage!;
    final prefix = message.length > 60 ? message.substring(0, 60) : message;
    print('직접 캡처: ArgumentError 발생, 메시지 시작 "$prefix..."');
  }
  final unsendableNested = await unsendableReceivePortNested();
  if (!unsendableNested.didSucceed) {
    final message = unsendableNested.errorMessage!;
    final prefix = message.length > 60 ? message.substring(0, 60) : message;
    print('중첩 필드: ArgumentError 발생, 메시지 시작 "$prefix..."');
  }
  print('');
  print('=== 설계 E: SendPort 채널 ===');
  final runChannel = await sendPortChannelWithRun();
  print('Isolate.run + SendPort: 결과 ${runChannel.result}');
  final spawnChannel = await sendPortChannelWithSpawn();
  print('Isolate.spawn + SendPort: 결과 ${spawnChannel.result}');
  final requestResponse = await sendPortRequestResponse();
  print('요청/응답 패턴: 결과 ${requestResponse.result}');
  print('');
  print('=== 설계 F: TransferableTypedData 소유권 이전 ===');
  final transferableResult = await transferableOwnershipTransfer();
  print('받는 쪽 materialize: 성공 ${transferableResult.receivedData}');
  if (transferableResult.firstError != null) {
    print('보낸 쪽 첫 번째 materialize: 실패 (ArgumentError)');
  }
  final normalCopy = await normalCopyComparison();
  print(
    '일반 복사 대비: 보낸 쪽 원본 ${normalCopy.originalData}, identical=${normalCopy.areIdentical}',
  );
  print('');
  print('=== 오류 G: 예외 전달 ===');
  final stateError = await propagateStateError();
  print(
    'StateError: 타입 ${stateError.errorType}, RemoteRunner=${stateError.hasRemoteRunner}',
  );
  final argumentError = await propagateArgumentError();
  print(
    'ArgumentError: 타입 ${argumentError.errorType}, RemoteRunner=${argumentError.hasRemoteRunner}',
  );
  final stringError = await propagateString();
  print(
    'String: 타입 ${stringError.errorType}, RemoteRunner=${stringError.hasRemoteRunner}',
  );
  final wrappedResult = await wrappedErrorComparison();
  if (wrappedResult.successResult is Success<int>) {
    final success = wrappedResult.successResult as Success<int>;
    print('값으로 감싸기 성공: Success(${success.value})');
  }
  if (wrappedResult.failureResult is Failure<int>) {
    final failure = wrappedResult.failureResult as Failure<int>;
    print('값으로 감싸기 실패: Failure("${failure.error}")');
  }
}
