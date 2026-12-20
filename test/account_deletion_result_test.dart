import 'package:flutter_test/flutter_test.dart';
import 'package:weekend/repositories/auth_repository.dart';

void main() {
  group('AccountDeletionResult.fromBody', () {
    test('success body keeps reference and completed status', () {
      final result = AccountDeletionResult.fromBody({
        'success': true,
        'reference': '3f8a2b6c-1d4e-4a5b-8c9d-0e1f2a3b4c5d',
        'status': 'completed',
        'message': 'Account deleted successfully',
      });

      expect(result.success, isTrue);
      expect(result.reference, '3f8a2b6c-1d4e-4a5b-8c9d-0e1f2a3b4c5d');
      expect(result.status, 'completed');
      expect(result.message, 'Account deleted successfully');
    });

    test('failure body keeps reference/status instead of losing them', () {
      final result = AccountDeletionResult.fromBody({
        'success': false,
        'reference': '3f8a2b6c-1d4e-4a5b-8c9d-0e1f2a3b4c5d',
        'status': 'failed',
        'error': 'Deletion could not be completed. Please try again.',
      });

      expect(result.success, isFalse);
      expect(result.reference, isNotNull);
      expect(result.status, 'failed');
      expect(result.message, contains('could not be completed'));
    });

    test('completed status alone counts as success (web shape)', () {
      final result = AccountDeletionResult.fromBody({
        'status': 'completed',
        'reference': '3f8a2b6c-1d4e-4a5b-8c9d-0e1f2a3b4c5d',
      });

      expect(result.success, isTrue);
    });

    test('legacy body without lifecycle fields still parses', () {
      final result = AccountDeletionResult.fromBody({
        'success': true,
        'userId': 'user-1',
        'message': 'Account deleted successfully',
      });

      expect(result.success, isTrue);
      expect(result.reference, isNull);
      expect(result.status, isNull);
    });

    test('null reference/status values are normalised to null', () {
      final result = AccountDeletionResult.fromBody({
        'success': false,
        'reference': null,
        'status': null,
        'error': 'Failed',
      });

      expect(result.success, isFalse);
      expect(result.reference, isNull);
      expect(result.status, isNull);
      expect(result.message, 'Failed');
    });
  });

  group('AccountDeletionException', () {
    test('carries reference/status for support', () {
      const e = AccountDeletionException(
        'Deletion failed',
        reference: 'ref-1',
        status: 'failed',
      );

      expect(e.reference, 'ref-1');
      expect(e.status, 'failed');
      expect(e.toString(), 'Deletion failed');
    });
  });
}
