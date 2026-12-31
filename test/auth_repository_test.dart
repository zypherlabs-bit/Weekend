import 'package:flutter_test/flutter_test.dart';
import 'package:weekend/repositories/auth_repository.dart';

/// Focused unit coverage for the account-deletion result parsing and the
/// error-handling contract that the corrected `deleteAccountWithResult`
/// relies on.
///
/// These tests pin the classification of backend deletion responses (the
/// lifecycle `reference`/`status` carried by both 2xx `response.data` and by
/// the `FunctionException.details` error body) so a future change cannot
/// silently turn a failed deletion into a success, nor discard the reference a
/// user/support team needs to trace a stuck request.
void main() {
  group('AccountDeletionResult.fromBody', () {
    test('maps an explicit success body', () {
      final result = AccountDeletionResult.fromBody({
        'success': true,
        'reference': 'ref-123',
        'status': 'completed',
        'message': 'done',
      });

      expect(result.success, isTrue);
      expect(result.reference, 'ref-123');
      expect(result.status, 'completed');
      expect(result.message, 'done');
    });

    test('treats a lifecycle status of "completed" as success', () {
      final result = AccountDeletionResult.fromBody({
        'reference': 'ref-456',
        'status': 'completed',
      });

      expect(result.success, isTrue);
      expect(result.reference, 'ref-456');
      expect(result.status, 'completed');
    });

    test('maps an error body without treating it as success', () {
      final result = AccountDeletionResult.fromBody({
        'error': 'invalid password',
        'status': 'unauthorized',
        'reference': 'ref-789',
      });

      expect(result.success, isFalse);
      expect(result.message, 'invalid password');
      expect(result.status, 'unauthorized');
      expect(result.reference, 'ref-789');
    });

    test('normalises the backend "null" string sentinel to null', () {
      final result = AccountDeletionResult.fromBody({
        'success': false,
        'reference': 'null',
        'status': 'null',
        'error': 'failed',
      });

      expect(result.reference, isNull);
      expect(result.status, isNull);
      expect(result.success, isFalse);
    });

    test('tolerates missing fields', () {
      final result = AccountDeletionResult.fromBody(<dynamic, dynamic>{});

      expect(result.success, isFalse);
      expect(result.reference, isNull);
      expect(result.status, isNull);
      expect(result.message, isNull);
    });
  });

  group('AccountDeletionException', () {
    test('carries the lifecycle reference and status', () {
      const error = AccountDeletionException(
        'Account deletion failed.',
        reference: 'ref-1',
        status: 'failed',
      );

      expect(error.message, 'Account deletion failed.');
      expect(error.reference, 'ref-1');
      expect(error.status, 'failed');
      expect(error.toString(), 'Account deletion failed.');
    });
  });

  group('deleteAccountWithResult (unconfigured backend)', () {
    test('returns a failure instead of fabricating success', () async {
      final result = await AuthRepository().deleteAccountWithResult(
        password: 'irrelevant',
      );

      expect(result.success, isFalse);
      expect(
        result.message,
        'Account deletion is unavailable without a backend connection.',
      );
    });
  });

  group('deleteAccount (unconfigured backend)', () {
    test(
      'throws AccountDeletionException with the real failure message',
      () async {
        expect(
          () => AuthRepository().deleteAccount(password: 'irrelevant'),
          throwsA(
            isA<AccountDeletionException>().having(
              (e) => e.message,
              'message',
              'Account deletion is unavailable without a backend connection.',
            ),
          ),
        );
      },
    );
  });
}
