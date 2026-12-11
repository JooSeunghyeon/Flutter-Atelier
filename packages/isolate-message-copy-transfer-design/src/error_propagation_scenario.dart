import 'dart:isolate';

class ErrorPropagationResult {
  final String errorType;
  final String errorMessage;
  final bool hasRemoteRunner;

  ErrorPropagationResult({
    required this.errorType,
    required this.errorMessage,
    required this.hasRemoteRunner,
  });
}

Future<ErrorPropagationResult> propagateStateError() async {
  try {
    await Isolate.run<void>(() {
      throw StateError('state error from isolate');
    });
    return ErrorPropagationResult(
      errorType: 'Never',
      errorMessage: 'Never',
      hasRemoteRunner: false,
    );
  } catch (e, stack) {
    return ErrorPropagationResult(
      errorType: e.runtimeType.toString(),
      errorMessage: e.toString(),
      hasRemoteRunner: stack.toString().contains('_RemoteRunner'),
    );
  }
}

Future<ErrorPropagationResult> propagateArgumentError() async {
  try {
    await Isolate.run<void>(() {
      throw ArgumentError('argument error from isolate');
    });
    return ErrorPropagationResult(
      errorType: 'Never',
      errorMessage: 'Never',
      hasRemoteRunner: false,
    );
  } catch (e, stack) {
    return ErrorPropagationResult(
      errorType: e.runtimeType.toString(),
      errorMessage: e.toString(),
      hasRemoteRunner: stack.toString().contains('_RemoteRunner'),
    );
  }
}

Future<ErrorPropagationResult> propagateString() async {
  try {
    await Isolate.run<void>(() {
      throw 'plain string error';
    });
    return ErrorPropagationResult(
      errorType: 'Never',
      errorMessage: 'Never',
      hasRemoteRunner: false,
    );
  } catch (e, stack) {
    return ErrorPropagationResult(
      errorType: e.runtimeType.toString(),
      errorMessage: e.toString(),
      hasRemoteRunner: stack.toString().contains('_RemoteRunner'),
    );
  }
}

Future<ErrorPropagationResult> propagateException() async {
  try {
    await Isolate.run<void>(() {
      throw Exception('exception from isolate');
    });
    return ErrorPropagationResult(
      errorType: 'Never',
      errorMessage: 'Never',
      hasRemoteRunner: false,
    );
  } catch (e, stack) {
    return ErrorPropagationResult(
      errorType: e.runtimeType.toString(),
      errorMessage: e.toString(),
      hasRemoteRunner: stack.toString().contains('_RemoteRunner'),
    );
  }
}

sealed class Result<T> {
  const Result();
}

class Success<T> extends Result<T> {
  final T value;
  const Success(this.value);
}

class Failure<T> extends Result<T> {
  final String error;
  const Failure(this.error);
}

Future<Result<int>> wrappedErrorDesign(bool shouldFail) async {
  return await Isolate.run(() {
    if (shouldFail) {
      return const Failure<int>('intentional failure');
    }
    return const Success<int>(42);
  });
}

class WrappedErrorResult {
  final Result<int> successResult;
  final Result<int> failureResult;

  WrappedErrorResult({
    required this.successResult,
    required this.failureResult,
  });
}

Future<WrappedErrorResult> wrappedErrorComparison() async {
  final successResult = await wrappedErrorDesign(false);
  final failureResult = await wrappedErrorDesign(true);
  return WrappedErrorResult(
    successResult: successResult,
    failureResult: failureResult,
  );
}
