import 'dart:io';

import '../src/capture_copy_scenario.dart';
import '../src/top_level_state_scenario.dart';
import '../src/object_graph_scenario.dart';
import '../src/unsendable_capture_scenario.dart';
import '../src/sendport_channel_scenario.dart';
import '../src/transferable_ownership_scenario.dart';
import '../src/error_propagation_scenario.dart';

void main() async {
  final tests = <(String, Future<void> Function())>[
    (
      'testCaptureListMutationDoesNotAffectOriginal',
      testCaptureListMutationDoesNotAffectOriginal,
    ),
    ('testCaptureListReturnsNewInstance', testCaptureListReturnsNewInstance),
    (
      'testCaptureBoxMutationDoesNotAffectOriginal',
      testCaptureBoxMutationDoesNotAffectOriginal,
    ),
    ('testCaptureBoxReturnsNewInstance', testCaptureBoxReturnsNewInstance),
    (
      'testCaptureUint8ListMutationDoesNotAffectOriginal',
      testCaptureUint8ListMutationDoesNotAffectOriginal,
    ),
    (
      'testCaptureUint8ListReturnsNewInstance',
      testCaptureUint8ListReturnsNewInstance,
    ),
    ('testConstStringIdentity', testConstStringIdentity),
    ('testTopLevelRunIsolateSeesOne', testTopLevelRunIsolateSeesOne),
    ('testTopLevelRunMainPreserves', testTopLevelRunMainPreserves),
    ('testTopLevelSpawnIsolateSeesOne', testTopLevelSpawnIsolateSeesOne),
    ('testTopLevelSpawnMainPreserves', testTopLevelSpawnMainPreserves),
    ('testObjectGraphInnerSelfIdentical', testObjectGraphInnerSelfIdentical),
    (
      'testObjectGraphInnerNotIdenticalToOriginal',
      testObjectGraphInnerNotIdenticalToOriginal,
    ),
    (
      'testNestedObjectGraphCopyInternalSharing',
      testNestedObjectGraphCopyInternalSharing,
    ),
    (
      'testNestedObjectGraphNotIdenticalToOriginal',
      testNestedObjectGraphNotIdenticalToOriginal,
    ),
    (
      'testUnsendableReceivePortDirectFails',
      testUnsendableReceivePortDirectFails,
    ),
    (
      'testUnsendableReceivePortNestedFails',
      testUnsendableReceivePortNestedFails,
    ),
    (
      'testUnsendableReceivePortInListFails',
      testUnsendableReceivePortInListFails,
    ),
    ('testSendPortChannelWithRunSuccess', testSendPortChannelWithRunSuccess),
    (
      'testSendPortChannelWithSpawnSuccess',
      testSendPortChannelWithSpawnSuccess,
    ),
    ('testSendPortRequestResponseSuccess', testSendPortRequestResponseSuccess),
    (
      'testTransferableOwnershipReceiverSucceeds',
      testTransferableOwnershipReceiverSucceeds,
    ),
    (
      'testTransferableOwnershipSenderFails',
      testTransferableOwnershipSenderFails,
    ),
    ('testNormalCopyOriginalPreserved', testNormalCopyOriginalPreserved),
    ('testNormalCopyReturnsNewInstance', testNormalCopyReturnsNewInstance),
    ('testLargeTransferableDataLength', testLargeTransferableDataLength),
    ('testLargeTransferableDataContent', testLargeTransferableDataContent),
    ('testLargeTransferableSenderFails', testLargeTransferableSenderFails),
    ('testPropagateStateErrorType', testPropagateStateErrorType),
    (
      'testPropagateStateErrorHasRemoteRunner',
      testPropagateStateErrorHasRemoteRunner,
    ),
    ('testPropagateArgumentErrorType', testPropagateArgumentErrorType),
    ('testPropagateStringType', testPropagateStringType),
    ('testPropagateExceptionType', testPropagateExceptionType),
    ('testWrappedErrorSuccessCase', testWrappedErrorSuccessCase),
    ('testWrappedErrorFailureCase', testWrappedErrorFailureCase),
  ];
  int passed = 0;
  int failed = 0;
  for (final test in tests) {
    try {
      await test.$2();
      passed++;
      print('✓ ${test.$1}');
    } catch (e, stack) {
      failed++;
      print('✗ ${test.$1}: $e');
      print('  $stack');
    }
  }
  print('');
  print('전체: ${tests.length}개 / 통과: $passed개 / 실패: $failed개');
  if (failed > 0) {
    exit(1);
  }
}

void _assert(bool condition, String message) {
  if (!condition) {
    throw AssertionError(message);
  }
}

Future<void> testCaptureListMutationDoesNotAffectOriginal() async {
  final result = await captureListMutation();
  _assert(result.original.length == 3, 'Original list should have 3 elements');
  _assert(
    result.original[0] == 1 &&
        result.original[1] == 2 &&
        result.original[2] == 3,
    'Original list should be [1, 2, 3]',
  );
}

Future<void> testCaptureListReturnsNewInstance() async {
  final result = await captureListMutation();
  _assert(
    !result.areIdentical,
    'Returned list should not be identical to original',
  );
  _assert(result.returned.length == 4, 'Returned list should have 4 elements');
  _assert(
    result.returned[3] == 4,
    'Returned list should have 4 as last element',
  );
}

Future<void> testCaptureBoxMutationDoesNotAffectOriginal() async {
  final result = await captureBoxMutation();
  _assert(
    result.originalItems.length == 2,
    'Original box items should have 2 elements',
  );
  _assert(
    result.originalItems[0] == 1 && result.originalItems[1] == 2,
    'Original box items should be [1, 2]',
  );
}

Future<void> testCaptureBoxReturnsNewInstance() async {
  final result = await captureBoxMutation();
  _assert(
    !result.areIdentical,
    'Returned box should not be identical to original',
  );
  _assert(
    !result.itemsIdentical,
    'Returned box items should not be identical to original items',
  );
  _assert(
    result.returnedItems.length == 3,
    'Returned box items should have 3 elements',
  );
  _assert(
    result.returnedItems[2] == 3,
    'Returned box items should have 3 as last element',
  );
}

Future<void> testCaptureUint8ListMutationDoesNotAffectOriginal() async {
  final result = await captureUint8ListMutation();
  _assert(
    result.original[0] == 9 && result.original[1] == 9,
    'Original Uint8List should be [9, 9]',
  );
}

Future<void> testCaptureUint8ListReturnsNewInstance() async {
  final result = await captureUint8ListMutation();
  _assert(
    !result.areIdentical,
    'Returned Uint8List should not be identical to original',
  );
  _assert(
    result.returned[0] == 1 && result.returned[1] == 9,
    'Returned Uint8List should be [1, 9]',
  );
}

Future<void> testConstStringIdentity() async {
  final result = await constStringIdentity();
  _assert(
    result.areIdentical,
    'const string should be identical after isolate round trip',
  );
}

Future<void> testTopLevelRunIsolateSeesOne() async {
  topLevelCounter = 10;
  final result = await topLevelStateWithRun();
  _assert(result.isolateValue == 1, 'Isolate should see counter as 1 (0 + 1)');
}

Future<void> testTopLevelRunMainPreserves() async {
  topLevelCounter = 10;
  final result = await topLevelStateWithRun();
  _assert(result.mainValue == 10, 'Main should preserve counter as 10');
}

Future<void> testTopLevelSpawnIsolateSeesOne() async {
  topLevelCounter = 10;
  final result = await topLevelStateWithSpawn();
  _assert(result.isolateValue == 1, 'Isolate should see counter as 1 (0 + 1)');
}

Future<void> testTopLevelSpawnMainPreserves() async {
  topLevelCounter = 10;
  final result = await topLevelStateWithSpawn();
  _assert(result.mainValue == 10, 'Main should preserve counter as 10');
}

Future<void> testObjectGraphInnerSelfIdentical() async {
  final result = await objectGraphSharing();
  _assert(
    result.innerSelfIdentical,
    'Copied graph should preserve internal sharing',
  );
}

Future<void> testObjectGraphInnerNotIdenticalToOriginal() async {
  final result = await objectGraphSharing();
  _assert(
    !result.innerIdentical,
    'Copied inner should not be identical to original',
  );
  _assert(
    !result.outerIdentical,
    'Copied outer should not be identical to original',
  );
}

Future<void> testNestedObjectGraphCopyInternalSharing() async {
  final result = await nestedObjectGraphSharing();
  _assert(
    result.aFromBIdentical,
    'Copied graph should preserve internal sharing of a',
  );
}

Future<void> testNestedObjectGraphNotIdenticalToOriginal() async {
  final result = await nestedObjectGraphSharing();
  _assert(!result.aIdentical, 'Copied a should not be identical to original');
  _assert(
    !result.originalAIdentical,
    'Copied a from b should not be identical to original',
  );
}

Future<void> testUnsendableReceivePortDirectFails() async {
  final result = await unsendableReceivePortDirect();
  _assert(!result.didSucceed, 'Direct ReceivePort should fail to send');
  _assert(result.errorMessage != null, 'Error message should be present');
  _assert(
    result.errorMessage!.contains('Illegal argument') ||
        result.errorMessage!.contains('unsendable'),
    'Error message should mention unsendable',
  );
}

Future<void> testUnsendableReceivePortNestedFails() async {
  final result = await unsendableReceivePortNested();
  _assert(!result.didSucceed, 'Nested ReceivePort should fail to send');
  _assert(result.errorMessage != null, 'Error message should be present');
  _assert(
    result.errorMessage!.contains('Illegal argument') ||
        result.errorMessage!.contains('unsendable'),
    'Error message should mention unsendable',
  );
}

Future<void> testUnsendableReceivePortInListFails() async {
  final result = await unsendableReceivePortInList();
  _assert(!result.didSucceed, 'ReceivePort in list should fail to send');
  _assert(result.errorMessage != null, 'Error message should be present');
  _assert(
    result.errorMessage!.contains('Illegal argument') ||
        result.errorMessage!.contains('unsendable'),
    'Error message should mention unsendable',
  );
}

Future<void> testSendPortChannelWithRunSuccess() async {
  final result = await sendPortChannelWithRun();
  _assert(result.succeeded, 'SendPort channel with Isolate.run should succeed');
  _assert(result.result == 30, 'Result should be 30 (10 + 20)');
}

Future<void> testSendPortChannelWithSpawnSuccess() async {
  final result = await sendPortChannelWithSpawn();
  _assert(
    result.succeeded,
    'SendPort channel with Isolate.spawn should succeed',
  );
  _assert(result.result == 40, 'Result should be 40 (15 + 25)');
}

Future<void> testSendPortRequestResponseSuccess() async {
  final result = await sendPortRequestResponse();
  _assert(result.succeeded, 'SendPort request/response should succeed');
  _assert(result.result == 300, 'Result should be 300 (100 + 200)');
}

Future<void> testTransferableOwnershipReceiverSucceeds() async {
  final result = await transferableOwnershipTransfer();
  _assert(
    result.receivedData != null,
    'Receiver should materialize successfully',
  );
  _assert(
    result.receivedData!.length == 4,
    'Received data should have 4 elements',
  );
  _assert(
    result.receivedData![0] == 1 && result.receivedData![3] == 4,
    'Received data should be [1, 2, 3, 4]',
  );
}

Future<void> testTransferableOwnershipSenderFails() async {
  final result = await transferableOwnershipTransfer();
  _assert(result.firstError != null, 'Sender first materialize should fail');
  _assert(
    result.firstError!.contains('Attempt to materialize') ||
        result.firstError!.contains('ArgumentError'),
    'Error should mention materialize failure',
  );
  _assert(
    result.secondError != null,
    'Sender second materialize should also fail',
  );
}

Future<void> testNormalCopyOriginalPreserved() async {
  final result = await normalCopyComparison();
  _assert(result.originalData.length == 4, 'Original data should be preserved');
  _assert(
    result.originalData[0] == 1 && result.originalData[3] == 4,
    'Original data should be [1, 2, 3, 4]',
  );
}

Future<void> testNormalCopyReturnsNewInstance() async {
  final result = await normalCopyComparison();
  _assert(!result.areIdentical, 'Normal copy should return new instance');
  _assert(
    result.receivedData[0] == 1 && result.receivedData[3] == 4,
    'Received data should be [1, 2, 3, 4]',
  );
}

Future<void> testLargeTransferableDataLength() async {
  final result = await largeTransferableData();
  _assert(result.originalLength == 1024, 'Original length should be 1024');
  _assert(result.receivedLength == 1024, 'Received length should be 1024');
}

Future<void> testLargeTransferableDataContent() async {
  final result = await largeTransferableData();
  _assert(result.firstElementMatches, 'First element should match (42)');
  _assert(result.lastElementMatches, 'Last element should match (99)');
}

Future<void> testLargeTransferableSenderFails() async {
  final result = await largeTransferableData();
  _assert(result.materializeError != null, 'Sender materialize should fail');
  _assert(
    result.materializeError!.contains('Attempt to materialize') ||
        result.materializeError!.contains('ArgumentError'),
    'Error should mention materialize failure',
  );
}

Future<void> testPropagateStateErrorType() async {
  final result = await propagateStateError();
  _assert(result.errorType == 'StateError', 'Error type should be StateError');
}

Future<void> testPropagateStateErrorHasRemoteRunner() async {
  final result = await propagateStateError();
  _assert(result.hasRemoteRunner, 'Stack trace should contain _RemoteRunner');
}

Future<void> testPropagateArgumentErrorType() async {
  final result = await propagateArgumentError();
  _assert(
    result.errorType == 'ArgumentError',
    'Error type should be ArgumentError',
  );
}

Future<void> testPropagateStringType() async {
  final result = await propagateString();
  _assert(result.errorType == 'String', 'Error type should be String');
}

Future<void> testPropagateExceptionType() async {
  final result = await propagateException();
  _assert(
    result.errorType.contains('Exception'),
    'Error type should contain Exception',
  );
}

Future<void> testWrappedErrorSuccessCase() async {
  final result = await wrappedErrorComparison();
  _assert(
    result.successResult is Success<int>,
    'Success case should return Success',
  );
  final success = result.successResult as Success<int>;
  _assert(success.value == 42, 'Success value should be 42');
}

Future<void> testWrappedErrorFailureCase() async {
  final result = await wrappedErrorComparison();
  _assert(
    result.failureResult is Failure<int>,
    'Failure case should return Failure',
  );
  final failure = result.failureResult as Failure<int>;
  _assert(failure.error == 'intentional failure', 'Failure error should match');
}
