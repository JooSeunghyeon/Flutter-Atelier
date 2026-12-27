import 'dart:convert';
import 'dart:io';

import 'package:extension_type_id_validation_bypass_design/class_wrapper_ids.dart';
import 'package:extension_type_id_validation_bypass_design/id_benchmark.dart';
import 'package:extension_type_id_validation_bypass_design/id_validation_error.dart';
import 'package:extension_type_id_validation_bypass_design/naive_extension_type_ids.dart';
import 'package:extension_type_id_validation_bypass_design/validated_extension_type_ids.dart';
import 'package:test/test.dart';

void main() {
  group('A NaiveExtensionTypeIds', () {
    test('Email primary constructor accepts non-email string', () {
      final NaiveEmail actual = NaiveEmail('not-an-email');
      expect(actual.value, equals('not-an-email'));
    });

    test('int as UserId succeeds at runtime', () {
      final NaiveUserId actual = 42 as NaiveUserId;
      expect(actual.value, equals(42));
    });

    test('(orderId as Object) as UserId succeeds', () {
      final NaiveOrderId orderId = NaiveOrderId(7);
      final NaiveUserId actual = (orderId as Object) as NaiveUserId;
      expect(actual.value, equals(7));
    });

    test('OrderId is UserId and int is UserId are true', () {
      expect(NaiveOrderId(7) is NaiveUserId, isTrue);
      expect(7 is NaiveUserId, isTrue);
      expect(NaiveOrderId(7) is int, isTrue);
    });

    test('UserId equals OrderId and bare int with same representation', () {
      expect(NaiveUserId(1) == NaiveOrderId(1), isTrue);
      expect(NaiveUserId(1) == 1, isTrue);
    });

    test('Map lookup crosses OrderId and bare int via erasure', () {
      final Map<NaiveUserId, String> map = <NaiveUserId, String>{
        NaiveUserId(7): 'alice',
      };
      final Map<Object?, Object?> erased = map as Map<Object?, Object?>;
      expect(erased[NaiveOrderId(7)], equals('alice'));
      expect(erased[7], equals('alice'));
      expect(map[7 as NaiveUserId], equals('alice'));
      expect(map[NaiveOrderId(7)], equals('alice'));
    });

    test('List<int> casts to List<UserId> without copy or validation', () {
      final List<int> inputInts = <int>[-1, 0, 7];
      final List<NaiveUserId> actual = inputInts as List<NaiveUserId>;
      expect(actual.length, equals(3));
      expect(actual[0].value, equals(-1));
      expect(actual[1].value, equals(0));
      expect(actual[2].value, equals(7));
    });

    test('jsonDecode negative and zero cast to UserId', () {
      final NaiveUserId negative = jsonDecode('-5') as NaiveUserId;
      final NaiveUserId zero = jsonDecode('0') as NaiveUserId;
      expect(negative.value, equals(-5));
      expect(zero.value, equals(0));
    });

    test('jsonDecode max int casts to UserId', () {
      final NaiveUserId actual =
          jsonDecode('${9223372036854775807}') as NaiveUserId;
      expect(actual.value, equals(9223372036854775807));
    });
  });

  group('B ValidatedExtensionTypeIds', () {
    test('parse rejects zero and negative with typed error', () {
      expect(
        () => ValidatedUserId.parse(0),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.nonPositiveId,
          ),
        ),
      );
      expect(
        () => ValidatedOrderId.parse(-1),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.nonPositiveId,
          ),
        ),
      );
    });

    test('parse accepts positive and round-trips toJson/fromJson', () {
      final ValidatedUserId actual = ValidatedUserId.parse(99);
      expect(actual.value, equals(99));
      expect(ValidatedUserId.fromJson(actual.toJson()).value, equals(99));
    });

    test('fromJson rejects String "42" and double 42.0', () {
      expect(
        () => ValidatedUserId.fromJson('42'),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.wrongJsonType,
          ),
        ),
      );
      expect(
        () => ValidatedUserId.fromJson(42.0),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.wrongJsonType,
          ),
        ),
      );
    });

    test('Email rejects empty, whitespace, and invalid shapes', () {
      expect(
        () => ValidatedEmail.parse(''),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.emptyEmail,
          ),
        ),
      );
      expect(
        () => ValidatedEmail.parse('   '),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.emptyEmail,
          ),
        ),
      );
      expect(
        () => ValidatedEmail.parse('not-an-email'),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.invalidEmailFormat,
          ),
        ),
      );
      expect(
        () => ValidatedEmail.parse('@no-local.com'),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.invalidEmailFormat,
          ),
        ),
      );
    });

    test('Email accepts simple valid address and trims', () {
      final ValidatedEmail actual = ValidatedEmail.parse('  a@b.co  ');
      expect(actual.value, equals('a@b.co'));
      expect(ValidatedEmail.fromJson(actual.toJson()).value, equals('a@b.co'));
    });

    test('as cast bypasses validation for negative id', () {
      final ValidatedUserId bypass = (-1 as ValidatedUserId);
      expect(bypass.value, equals(-1));
    });

    test('is checks still erase to representation type', () {
      expect(-1 is ValidatedUserId, isTrue);
      expect(ValidatedOrderId.parse(1) is ValidatedUserId, isTrue);
      expect(0 is ValidatedUserId, isTrue);
    });

    test('collection cast and map cross-type still bypass factories', () {
      final List<ValidatedUserId> castList =
          <int>[-5, 0] as List<ValidatedUserId>;
      expect(castList.first.value, equals(-5));
      final Map<ValidatedUserId, String> map = <ValidatedUserId, String>{
        ValidatedUserId.parse(1): 'alice',
      };
      expect(map[ValidatedOrderId.parse(1)], equals('alice'));
      expect((map as Map<Object?, Object?>)[1], equals('alice'));
    });

    test('jsonDecode cast bypasses ValidatedUserId.parse', () {
      final ValidatedUserId actual = jsonDecode('-3') as ValidatedUserId;
      expect(actual.value, equals(-3));
    });
  });

  group('C ClassWrapperIds', () {
    test('parse rejects zero/negative and wrong json types', () {
      expect(
        () => ClassUserId.parse(0),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.nonPositiveId,
          ),
        ),
      );
      expect(
        () => ClassUserId.parse(-7),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.nonPositiveId,
          ),
        ),
      );
      expect(
        () => ClassUserId.fromJson('42'),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.wrongJsonType,
          ),
        ),
      );
      expect(
        () => ClassUserId.fromJson(42.0),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.wrongJsonType,
          ),
        ),
      );
    });

    test('round-trip toJson/fromJson and max int', () {
      final ClassUserId actual = ClassUserId.parse(9223372036854775807);
      expect(ClassUserId.fromJson(actual.toJson()).value, equals(actual.value));
      expect(actual, equals(ClassUserId.parse(9223372036854775807)));
    });

    test('7 is UserId is false and as cast throws TypeError', () {
      expect(7 is ClassUserId, isFalse);
      expect(() => 7 as ClassUserId, throwsA(isA<TypeError>()));
    });

    test('OrderId never equals UserId with same int', () {
      final ClassUserId user = ClassUserId.parse(1);
      final ClassOrderId order = ClassOrderId.parse(1);
      expect(user == order, isFalse);
      expect(user.hashCode, isNot(equals(order.hashCode)));
    });

    test('Map lookups do not cross types', () {
      final ClassUserId user = ClassUserId.parse(1);
      final ClassOrderId order = ClassOrderId.parse(1);
      final Map<ClassUserId, String> map = <ClassUserId, String>{user: 'alice'};
      expect(map[user], equals('alice'));
      expect((map as Map<Object?, Object?>)[order], isNull);
      expect((map as Map<Object?, Object?>)[1], isNull);
    });

    test('List<int> cannot be cast to List<ClassUserId>', () {
      expect(
        () => <int>[1, 2] as List<ClassUserId>,
        throwsA(isA<TypeError>()),
      );
    });

    test('List.cast access throws TypeError on int elements', () {
      final List<ClassUserId> lazy = <dynamic>[1, 2].cast<ClassUserId>();
      expect(() => lazy.first, throwsA(isA<TypeError>()));
    });

    test('Email validation and round-trip', () {
      expect(
        () => ClassEmail.parse(''),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.emptyEmail,
          ),
        ),
      );
      expect(
        () => ClassEmail.parse('  '),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.emptyEmail,
          ),
        ),
      );
      expect(
        () => ClassEmail.parse('not-an-email'),
        throwsA(
          isA<IdValidationException>().having(
            (IdValidationException e) => e.code,
            'code',
            IdValidationErrorCode.invalidEmailFormat,
          ),
        ),
      );
      final ClassEmail email = ClassEmail.parse('  user@example.com  ');
      expect(email.value, equals('user@example.com'));
      expect(ClassEmail.fromJson(email.toJson()), equals(email));
    });
  });

  group('static checker fixture', () {
    test('dart analyze reports argument_type_not_assignable for OrderId→UserId',
        () async {
      final String packageRoot = Directory.current.path;
      final File fixture = File(
        '$packageRoot/tool/static_mismatch_fixture.dart',
      );
      expect(fixture.existsSync(), isTrue);
      final ProcessResult result = await Process.run(
        Platform.resolvedExecutable,
        <String>['analyze', fixture.path],
        workingDirectory: packageRoot,
      );
      final String output = '${result.stdout}\n${result.stderr}';
      expect(output, contains('argument_type_not_assignable'));
      expect(result.exitCode, isNot(0));
    });
  });

  group('benchmark smoke', () {
    test('runIdMapBenchmark returns positive timings without asserting values',
        () {
      final IdBenchmarkResult actual = runIdMapBenchmark(iterations: 2000);
      expect(actual.iterations, equals(2000));
      expect(actual.validatedBuildUs, greaterThanOrEqualTo(0));
      expect(actual.validatedLookupUs, greaterThanOrEqualTo(0));
      expect(actual.classBuildUs, greaterThanOrEqualTo(0));
      expect(actual.classLookupUs, greaterThanOrEqualTo(0));
    });
  });
}
