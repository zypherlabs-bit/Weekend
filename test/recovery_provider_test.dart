import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:weekend/providers/recovery_provider.dart';
import 'package:weekend/providers/auth_provider.dart';
import 'package:weekend/repositories/auth_repository.dart';

// Mocked AuthRepository
class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository repo;
  late ProviderContainer container;
  late RecoveryNotifier notifier;

  setUpAll(() {
    // Register fallback for any unmatched parameters (mocktail requirement).
  });

  setUp(() {
    repo = MockAuthRepository();
    container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    );
    notifier = container.read(recoveryProvider.notifier);
    // Reset SupabaseConfig so unconfigured mode is used (no live backend).
    // The repository returns failure/empty results when client is null.
  });

  tearDown(() {
    container.dispose();
  });

  group('RecoveryState', () {
    test('default state is identifier phase', () {
      final state = const RecoveryState();
      expect(state.phase, RecoveryPhase.identifier);
      expect(state.identifier, isNull);
      expect(state.method, isNull);
      expect(state.challengeId, isNull);
      expect(state.resetToken, isNull);
      expect(state.submitting, isFalse);
      expect(state.error, isNull);
      expect(state.canCancel, isFalse);
    });

    test('copyWith updates fields and respects clear flags', () {
      const base = RecoveryState(
        identifier: 'a@b.com',
        method: 'passkey',
        challengeId: 'c1',
        resetToken: 'r1',
        submitting: true,
        error: 'err',
        canCancel: true,
      );

      final updated = base.copyWith(
        phase: RecoveryPhase.verifying,
        clearIdentifier: true,
        clearResetToken: true,
        clearError: true,
      );

      expect(updated.phase, RecoveryPhase.verifying);
      expect(updated.identifier, isNull);
      expect(updated.method, 'passkey');
      expect(updated.challengeId, 'c1');
      expect(updated.resetToken, isNull);
      expect(updated.submitting, isTrue);
      expect(updated.error, isNull);
      expect(updated.canCancel, isTrue);
    });

    test('copyWith with new resetToken keeps it', () {
      const base = RecoveryState();
      final updated = base.copyWith(resetToken: 'new-token');
      expect(updated.resetToken, 'new-token');
    });
  });

  group('RecoveryNotifier: setIdentifier', () {
    test('moves to methodSelection and stores identifier', () async {
      await notifier.setIdentifier('  test@example.com  ');

      final state = notifier.state;
      expect(state.phase, RecoveryPhase.methodSelection);
      expect(state.identifier, 'test@example.com'); // trimmed
      expect(state.canCancel, isTrue);
      expect(state.error, isNull);
    });

    test('setIdentifier clears prior error', () async {
      notifier.state = notifier.state.copyWith(error: 'previous error');
      await notifier.setIdentifier('x@y.com');

      expect(notifier.state.error, isNull);
      expect(notifier.state.submitting, isFalse);
    });
  });

  group('RecoveryNotifier: startRecovery', () {
    /// Sets up a successful startRecovery mock.
    void stubStartSuccess() {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult(
          ok: true,
          challengeId: 'challenge-123',
          expiresInSeconds: 600,
        ),
      );
    }

    test('does nothing when identifier is null', () async {
      await notifier.startRecovery('passkey');

      expect(notifier.state.phase, RecoveryPhase.identifier);
      expect(notifier.state.method, isNull);
    });

    test('on success moves to verifying with challengeId', () async {
      stubStartSuccess();

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('passkey');

      final state = notifier.state;
      expect(state.phase, RecoveryPhase.verifying);
      expect(state.method, 'passkey');
      expect(state.challengeId, 'challenge-123');
      expect(state.submitting, isFalse);
      expect(state.canCancel, isTrue);
      expect(state.error, isNull);
    });

    test('on failure returns to methodSelection with error', () async {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult.failure(
          'Too many recovery requests.',
          rateLimited: true,
        ),
      );

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('totp');

      final state = notifier.state;
      expect(state.phase, RecoveryPhase.methodSelection);
      expect(state.method, 'totp');
      expect(state.submitting, isFalse);
      expect(state.error, contains('Too many recovery requests'));
      expect(state.canCancel, isTrue);
    });

    test('on unexpected exception surfaces generic error', () async {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenThrow(Exception('network down'));

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('passkey');

      expect(notifier.state.phase, RecoveryPhase.methodSelection);
      expect(notifier.state.error, isNotNull);
      expect(notifier.state.submitting, isFalse);
    });

    test('does not proceed without identifier', () async {
      // No setIdentifier called, identifier is null.
      await notifier.startRecovery('totp');
      expect(notifier.state.method, isNull);
    });
  });

  group('RecoveryNotifier: verifyPasskey', () {
    /// Sets up the full chain: successful startRecovery + passkey verification.
    void stubVerifyPasskeySuccess() {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult(
          ok: true,
          challengeId: 'challenge-123',
          expiresInSeconds: 600,
        ),
      );
      when(
        () => repo.verifyPasskeyRecovery(
          challengeId: any(named: 'challengeId'),
          accessToken: any(named: 'accessToken'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryVerifyResult.success(
          resetToken: 'reset-token-abc',
          resetTokenExpiresInSeconds: 600,
        ),
      );
    }

    test('on success moves to resetPassword with token', () async {
      stubVerifyPasskeySuccess();

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('passkey');
      await notifier.verifyPasskey('some-access-token');

      final state = notifier.state;
      expect(state.phase, RecoveryPhase.resetPassword);
      expect(state.resetToken, 'reset-token-abc');
      expect(state.submitting, isFalse);
      expect(state.error, isNull);
    });

    test('on failure keeps phase verifying with error', () async {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult(
          ok: true,
          challengeId: 'challenge-123',
          expiresInSeconds: 600,
        ),
      );
      when(
        () => repo.verifyPasskeyRecovery(
          challengeId: any(named: 'challengeId'),
          accessToken: any(named: 'accessToken'),
        ),
      ).thenAnswer(
        (inv) async =>
            const RecoveryVerifyResult.failure('Passkey verification failed.'),
      );

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('passkey');
      await notifier.verifyPasskey('bad-token');

      final state = notifier.state;
      expect(state.phase, RecoveryPhase.verifying);
      expect(state.resetToken, isNull);
      expect(state.error, 'Passkey verification failed.');
      expect(state.submitting, isFalse);
    });

    test('on rate-limited verification surfaces rate-limit error', () async {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult(
          ok: true,
          challengeId: 'challenge-123',
          expiresInSeconds: 600,
        ),
      );
      when(
        () => repo.verifyPasskeyRecovery(
          challengeId: any(named: 'challengeId'),
          accessToken: any(named: 'accessToken'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryVerifyResult.failure(
          'Too many attempts.',
          rateLimited: true,
        ),
      );

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('passkey');
      await notifier.verifyPasskey('bad-token');

      expect(notifier.state.error, contains('Too many attempts'));
    });

    test('does nothing without challengeId', () async {
      await notifier.verifyPasskey('token');
      expect(notifier.state.phase, RecoveryPhase.identifier);
    });
  });

  group('RecoveryNotifier: verifyTotp', () {
    test('on success moves to resetPassword with token', () async {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult(
          ok: true,
          challengeId: 'challenge-123',
          expiresInSeconds: 600,
        ),
      );
      when(
        () => repo.verifyTotpRecovery(
          challengeId: any(named: 'challengeId'),
          code: any(named: 'code'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryVerifyResult.success(
          resetToken: 'totp-reset-token',
          resetTokenExpiresInSeconds: 600,
        ),
      );

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('totp');
      await notifier.verifyTotp('123456');

      final state = notifier.state;
      expect(state.phase, RecoveryPhase.resetPassword);
      expect(state.resetToken, 'totp-reset-token');
      expect(state.submitting, isFalse);
    });

    test('on failure keeps verifying with invalid code message', () async {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult(
          ok: true,
          challengeId: 'challenge-123',
          expiresInSeconds: 600,
        ),
      );
      when(
        () => repo.verifyTotpRecovery(
          challengeId: any(named: 'challengeId'),
          code: any(named: 'code'),
        ),
      ).thenAnswer(
        (inv) async =>
            const RecoveryVerifyResult.failure('Invalid or expired code.'),
      );

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('totp');
      await notifier.verifyTotp('000000');

      expect(notifier.state.phase, RecoveryPhase.verifying);
      expect(notifier.state.resetToken, isNull);
      // The notifier surfaces the backend's message verbatim.
      expect(notifier.state.error, 'Invalid or expired code.');
    });

    test('does nothing without challengeId', () async {
      await notifier.verifyTotp('123456');
      expect(notifier.state.phase, RecoveryPhase.identifier);
    });
  });

  group('RecoveryNotifier: verifyTrustedDevice', () {
    test('on success moves to resetPassword with token', () async {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult(
          ok: true,
          challengeId: 'challenge-123',
          expiresInSeconds: 600,
        ),
      );
      when(
        () => repo.verifyTrustedDeviceRecovery(
          challengeId: any(named: 'challengeId'),
          deviceId: any(named: 'deviceId'),
          signature: any(named: 'signature'),
          timestamp: any(named: 'timestamp'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryVerifyResult.success(
          resetToken: 'td-reset-token',
          resetTokenExpiresInSeconds: 600,
        ),
      );

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('trusted_device');
      await notifier.verifyTrustedDevice(
        deviceId: 'device-1',
        signature: 'sig',
        timestamp: '2026-12-21T00:00:00Z',
      );

      final state = notifier.state;
      expect(state.phase, RecoveryPhase.resetPassword);
      expect(state.resetToken, 'td-reset-token');
      expect(state.submitting, isFalse);
    });

    test('on failure keeps verifying with device error', () async {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult(
          ok: true,
          challengeId: 'challenge-123',
          expiresInSeconds: 600,
        ),
      );
      when(
        () => repo.verifyTrustedDeviceRecovery(
          challengeId: any(named: 'challengeId'),
          deviceId: any(named: 'deviceId'),
          signature: any(named: 'signature'),
          timestamp: any(named: 'timestamp'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryVerifyResult.failure(
          'Device approval could not be verified.',
        ),
      );

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('trusted_device');
      await notifier.verifyTrustedDevice(
        deviceId: 'device-1',
        signature: 'bad',
        timestamp: '2026-12-21T00:00:00Z',
      );

      expect(notifier.state.phase, RecoveryPhase.verifying);
      // The notifier surfaces the backend's message verbatim.
      expect(notifier.state.error, 'Device approval could not be verified.');
    });

    test('does nothing without challengeId', () async {
      await notifier.verifyTrustedDevice(
        deviceId: 'd',
        signature: 's',
        timestamp: 't',
      );
      expect(notifier.state.phase, RecoveryPhase.identifier);
    });
  });

  group('RecoveryNotifier: completePasswordReset', () {
    /// Stub the start + TOTP-verify chain so state holds a reset token.
    void stubVerifiedChain() {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult(
          ok: true,
          challengeId: 'challenge-123',
          expiresInSeconds: 600,
        ),
      );
      when(
        () => repo.verifyTotpRecovery(
          challengeId: any(named: 'challengeId'),
          code: any(named: 'code'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryVerifyResult.success(
          resetToken: 'totp-reset-token',
          resetTokenExpiresInSeconds: 600,
        ),
      );
    }

    test('on success returns true and resets to completed', () async {
      stubVerifiedChain();
      when(
        () => repo.completePasswordReset(
          resetToken: any(named: 'resetToken'),
          newPassword: any(named: 'newPassword'),
        ),
      ).thenAnswer((inv) async => const PasswordResetResult.success());

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('totp');
      await notifier.verifyTotp('123456');
      // state now has resetToken
      final result = await notifier.completePasswordReset('newpass123');

      expect(result, isTrue);
      expect(notifier.state.phase, RecoveryPhase.completed);
      expect(notifier.state.resetToken, isNull);
      expect(notifier.state.error, isNull);
    });

    test('on failure returns false and sets error', () async {
      stubVerifiedChain();
      when(
        () => repo.completePasswordReset(
          resetToken: any(named: 'resetToken'),
          newPassword: any(named: 'newPassword'),
        ),
      ).thenAnswer(
        (inv) async => const PasswordResetResult.failure('Token expired.'),
      );

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('totp');
      await notifier.verifyTotp('123456');
      final result = await notifier.completePasswordReset('newpass123');

      expect(result, isFalse);
      expect(notifier.state.phase, RecoveryPhase.resetPassword);
      expect(notifier.state.error, 'Token expired.');
      expect(notifier.state.submitting, isFalse);
    });

    test('on exception returns false with generic error', () async {
      stubVerifiedChain();
      when(
        () => repo.completePasswordReset(
          resetToken: any(named: 'resetToken'),
          newPassword: any(named: 'newPassword'),
        ),
      ).thenThrow(Exception('boom'));

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('totp');
      await notifier.verifyTotp('123456');
      final result = await notifier.completePasswordReset('newpass123');

      expect(result, isFalse);
      expect(notifier.state.error, contains('could not be updated'));
    });

    test('returns false immediately without resetToken', () async {
      final result = await notifier.completePasswordReset('anything');
      expect(result, isFalse);
      expect(notifier.state.phase, RecoveryPhase.identifier);
    });
  });

  group('RecoveryNotifier: cancel', () {
    test('resets to pristine state and clears sensitive data', () async {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult(
          ok: true,
          challengeId: 'challenge-123',
          expiresInSeconds: 600,
        ),
      );
      when(
        () => repo.verifyTotpRecovery(
          challengeId: any(named: 'challengeId'),
          code: any(named: 'code'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryVerifyResult.success(
          resetToken: 'totp-reset-token',
          resetTokenExpiresInSeconds: 600,
        ),
      );
      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('totp');
      await notifier.verifyTotp('123456');
      // resetToken set
      expect(notifier.state.resetToken, isNotNull);

      notifier.cancel();

      expect(notifier.state.phase, RecoveryPhase.identifier);
      expect(notifier.state.identifier, isNull);
      expect(notifier.state.method, isNull);
      expect(notifier.state.challengeId, isNull);
      expect(notifier.state.resetToken, isNull);
      expect(notifier.state.submitting, isFalse);
      expect(notifier.state.error, isNull);
      expect(notifier.state.canCancel, isFalse);
    });
  });

  group('RecoveryNotifier: rate-limited start', () {
    test('rate limited response surfaces rate-limited error', () async {
      when(
        () => repo.startRecovery(
          identifier: any(named: 'identifier'),
          method: any(named: 'method'),
        ),
      ).thenAnswer(
        (inv) async => const RecoveryStartResult.failure(
          'Too many recovery requests. Please try again later.',
          rateLimited: true,
        ),
      );

      await notifier.setIdentifier('user@example.com');
      await notifier.startRecovery('trusted_device');

      expect(notifier.state.error, contains('Too many recovery requests'));
      expect(notifier.state.phase, RecoveryPhase.methodSelection);
    });
  });

  group('RecoveryNotifier: account switching & stale state regressions', () {
    test(
      'setIdentifier clears stale challengeId, resetToken, and method',
      () async {
        notifier.state = const RecoveryState(
          phase: RecoveryPhase.resetPassword,
          identifier: 'account-a@example.com',
          method: 'totp',
          challengeId: 'challenge-a',
          resetToken: 'reset-token-a',
          error: 'old error',
          canCancel: true,
        );

        await notifier.setIdentifier('account-b@example.com');

        expect(notifier.state.phase, RecoveryPhase.methodSelection);
        expect(notifier.state.identifier, 'account-b@example.com');
        expect(notifier.state.method, isNull);
        expect(notifier.state.challengeId, isNull);
        expect(notifier.state.resetToken, isNull);
        expect(notifier.state.error, isNull);
      },
    );

    test(
      'startRecovery clears stale challengeId and resetToken on failure',
      () async {
        when(
          () => repo.startRecovery(
            identifier: any(named: 'identifier'),
            method: any(named: 'method'),
          ),
        ).thenAnswer(
          (_) async => const RecoveryStartResult.failure('Unavailable'),
        );

        notifier.state = const RecoveryState(
          phase: RecoveryPhase.resetPassword,
          identifier: 'account-b@example.com',
          method: 'passkey',
          challengeId: 'stale-challenge',
          resetToken: 'stale-token',
        );

        await notifier.startRecovery('totp');

        expect(notifier.state.phase, RecoveryPhase.methodSelection);
        expect(notifier.state.challengeId, isNull);
        expect(notifier.state.resetToken, isNull);
        expect(notifier.state.error, 'Unavailable');
      },
    );

    test('verifyTotp failure clears any prior resetToken', () async {
      when(
        () => repo.verifyTotpRecovery(
          challengeId: any(named: 'challengeId'),
          code: any(named: 'code'),
        ),
      ).thenAnswer(
        (_) async => const RecoveryVerifyResult.failure('Invalid code.'),
      );

      notifier.state = const RecoveryState(
        phase: RecoveryPhase.verifying,
        identifier: 'user@example.com',
        method: 'totp',
        challengeId: 'challenge-2',
        resetToken: 'old-token',
      );

      await notifier.verifyTotp('000000');

      expect(notifier.state.resetToken, isNull);
      expect(notifier.state.error, 'Invalid code.');
    });
  });
}
