import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/auth_repository.dart';
import 'auth_provider.dart';

/// Where the user is in the account-recovery flow.
enum RecoveryPhase {
  /// Entering the account identifier.
  identifier,

  /// Choosing a recovery method.
  methodSelection,

  /// Verifying the chosen factor (passkey / TOTP / trusted device).
  verifying,

  /// Setting a new password (only after backend-authorized verification).
  resetPassword,

  /// Done.
  completed,
}

/// In-memory state for a single password-recovery attempt. The reset token is
/// held here only for the lifetime of the attempt and is cleared on completion
/// or cancellation. It is never written to disk.
class RecoveryState {
  final RecoveryPhase phase;
  final String? identifier;
  final String? method;
  final String? challengeId;
  final String? resetToken;
  final bool submitting;
  final String? error;
  final bool canCancel;

  const RecoveryState({
    this.phase = RecoveryPhase.identifier,
    this.identifier,
    this.method,
    this.challengeId,
    this.resetToken,
    this.submitting = false,
    this.error,
    this.canCancel = false,
  });

  RecoveryState copyWith({
    RecoveryPhase? phase,
    String? identifier,
    bool clearIdentifier = false,
    String? method,
    bool clearMethod = false,
    String? challengeId,
    bool clearChallengeId = false,
    String? resetToken,
    bool clearResetToken = false,
    bool? submitting,
    String? error,
    bool clearError = false,
    bool? canCancel,
  }) {
    return RecoveryState(
      phase: phase ?? this.phase,
      identifier: clearIdentifier ? null : (identifier ?? this.identifier),
      method: clearMethod ? null : (method ?? this.method),
      challengeId: clearChallengeId ? null : (challengeId ?? this.challengeId),
      resetToken: clearResetToken ? null : (resetToken ?? this.resetToken),
      submitting: submitting ?? this.submitting,
      error: clearError ? null : (error ?? this.error),
      canCancel: canCancel ?? this.canCancel,
    );
  }
}

/// Drives the password-recovery flow. Every factor verification and the
/// password change itself are authorized by the backend; the notifier never
/// treats a successful verification screen as authority to change a password.
class RecoveryNotifier extends StateNotifier<RecoveryState> {
  final AuthRepository _repo;

  RecoveryNotifier(this._repo) : super(const RecoveryState());

  /// Enter the account identifier and move to method selection.
  /// Clears any prior challenge/reset token so state from a previous account
  /// can never leak into a new recovery attempt.
  Future<void> setIdentifier(String identifier) async {
    state = state.copyWith(
      phase: RecoveryPhase.methodSelection,
      identifier: identifier.trim(),
      clearMethod: true,
      clearChallengeId: true,
      clearResetToken: true,
      clearError: true,
      canCancel: true,
    );
  }

  /// Start a recovery challenge for [method]. The backend response is neutral
  /// and does not reveal whether the account exists.
  Future<void> startRecovery(String method) async {
    final identifier = state.identifier;
    if (identifier == null || identifier.isEmpty) return;
    state = state.copyWith(
      phase: RecoveryPhase.verifying,
      method: method,
      clearChallengeId: true,
      clearResetToken: true,
      submitting: true,
      clearError: true,
    );
    try {
      final result = await _repo.startRecovery(
        identifier: identifier,
        method: method,
      );
      if (result.ok) {
        state = state.copyWith(
          phase: RecoveryPhase.verifying,
          challengeId: result.challengeId,
          submitting: false,
          canCancel: true,
        );
      } else {
        state = state.copyWith(
          phase: RecoveryPhase.methodSelection,
          submitting: false,
          error:
              result.error ??
              (result.rateLimited
                  ? 'Too many recovery requests. Please try again later.'
                  : 'Recovery could not be started. Please try again.'),
        );
      }
    } catch (_) {
      state = state.copyWith(
        phase: RecoveryPhase.methodSelection,
        submitting: false,
        error: 'Recovery could not be started. Please try again.',
      );
    }
  }

  /// Verify a passkey. The caller must have completed the native passkey
  /// ceremony and supply the resulting access token.
  Future<void> verifyPasskey(String accessToken) async {
    final challengeId = state.challengeId;
    if (challengeId == null) return;
    state = state.copyWith(submitting: true, clearError: true);
    try {
      final result = await _repo.verifyPasskeyRecovery(
        challengeId: challengeId,
        accessToken: accessToken,
      );
      if (result.success) {
        state = state.copyWith(
          phase: RecoveryPhase.resetPassword,
          resetToken: result.resetToken,
          submitting: false,
        );
      } else {
        state = state.copyWith(
          submitting: false,
          clearResetToken: true,
          error:
              result.error ??
              (result.rateLimited
                  ? 'Too many attempts. Please start a new recovery.'
                  : 'Passkey verification failed. Please try again.'),
        );
      }
    } catch (_) {
      state = state.copyWith(
        submitting: false,
        error: 'Passkey verification failed. Please try again.',
      );
    }
  }

  /// Verify an authenticator-app TOTP code.
  Future<void> verifyTotp(String code) async {
    final challengeId = state.challengeId;
    if (challengeId == null) return;
    state = state.copyWith(submitting: true, clearError: true);
    try {
      final result = await _repo.verifyTotpRecovery(
        challengeId: challengeId,
        code: code,
      );
      if (result.success) {
        state = state.copyWith(
          phase: RecoveryPhase.resetPassword,
          resetToken: result.resetToken,
          submitting: false,
        );
      } else {
        state = state.copyWith(
          submitting: false,
          clearResetToken: true,
          error:
              result.error ??
              (result.rateLimited
                  ? 'Too many attempts. Please start a new recovery.'
                  : 'Invalid or expired code. Please try again.'),
        );
      }
    } catch (_) {
      state = state.copyWith(
        submitting: false,
        error: 'Verification failed. Please try again.',
      );
    }
  }

  /// Verify a trusted-device approval (HMAC challenge-response).
  Future<void> verifyTrustedDevice({
    required String deviceId,
    required String signature,
    required String timestamp,
  }) async {
    final challengeId = state.challengeId;
    if (challengeId == null) return;
    state = state.copyWith(submitting: true, clearError: true);
    try {
      final result = await _repo.verifyTrustedDeviceRecovery(
        challengeId: challengeId,
        deviceId: deviceId,
        signature: signature,
        timestamp: timestamp,
      );
      if (result.success) {
        state = state.copyWith(
          phase: RecoveryPhase.resetPassword,
          resetToken: result.resetToken,
          submitting: false,
        );
      } else {
        state = state.copyWith(
          submitting: false,
          clearResetToken: true,
          error:
              result.error ??
              (result.rateLimited
                  ? 'Too many attempts. Please start a new recovery.'
                  : 'Device approval could not be verified. Please try again.'),
        );
      }
    } catch (_) {
      state = state.copyWith(
        submitting: false,
        error: 'Device approval could not be verified. Please try again.',
      );
    }
  }

  /// Verify a biometric device-bound signature during recovery.
  ///
  /// The caller must complete a native biometric authentication ceremony on
  /// the registered device (using Android BiometricPrompt with Keystore key),
  /// and pass the resulting signature and timestamp. The backend verifies the
  /// EC signature against the registered public key.
  Future<void> verifyBiometricDevice({
    required String signature,
    required String timestamp,
  }) async {
    final challengeId = state.challengeId;
    if (challengeId == null) return;
    state = state.copyWith(submitting: true, clearError: true);
    try {
      final result = await _repo.verifyBiometricDeviceRecovery(
        challengeId: challengeId,
        signature: signature,
        timestamp: timestamp,
      );
      if (result.success) {
        state = state.copyWith(
          phase: RecoveryPhase.resetPassword,
          resetToken: result.resetToken,
          submitting: false,
        );
      } else {
        state = state.copyWith(
          submitting: false,
          clearResetToken: true,
          error:
              result.error ??
              (result.rateLimited
                  ? 'Too many attempts. Please start a new recovery.'
                  : 'Biometric device verification failed. Please try again.'),
        );
      }
    } catch (_) {
      state = state.copyWith(
        submitting: false,
        error: 'Biometric device verification failed. Please try again.',
      );
    }
  }

  /// Verify a hardware security key signature during recovery.
  ///
  /// The caller must complete a native FIDO2 authentication ceremony with a
  /// registered hardware security key (USB, NFC, or USB-C), and pass the
  /// resulting attestation and authentication data. The backend verifies the
  /// signature and credential against the registered key.
  Future<void> verifyHardwareKey({
    required String credentialId,
    required String clientDataJson,
    required String attestationObject,
    required String signature,
  }) async {
    final challengeId = state.challengeId;
    if (challengeId == null) return;
    state = state.copyWith(submitting: true, clearError: true);
    try {
      final result = await _repo.verifyHardwareKeyRecovery(
        challengeId: challengeId,
        credentialId: credentialId,
        clientDataJson: clientDataJson,
        attestationObject: attestationObject,
        signature: signature,
      );
      if (result.success) {
        state = state.copyWith(
          phase: RecoveryPhase.resetPassword,
          resetToken: result.resetToken,
          submitting: false,
        );
      } else {
        state = state.copyWith(
          submitting: false,
          clearResetToken: true,
          error:
              result.error ??
              (result.rateLimited
                  ? 'Too many attempts. Please start a new recovery.'
                  : 'Hardware key verification failed. Please try again.'),
        );
      }
    } catch (_) {
      state = state.copyWith(
        submitting: false,
        error: 'Hardware key verification failed. Please try again.',
      );
    }
  }

  /// Complete the password reset. The token is single-use and backend-authorized.
  Future<bool> completePasswordReset(String newPassword) async {
    final resetToken = state.resetToken;
    if (resetToken == null) return false;
    state = state.copyWith(submitting: true, clearError: true);
    try {
      final result = await _repo.completePasswordReset(
        resetToken: resetToken,
        newPassword: newPassword,
      );
      state = state.copyWith(submitting: false);
      if (result.success) {
        state = const RecoveryState(phase: RecoveryPhase.completed);
        return true;
      }
      state = state.copyWith(
        error: result.error ?? 'The password could not be updated.',
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        submitting: false,
        error: 'The password could not be updated. Please try again.',
      );
      return false;
    }
  }

  /// Cancel the recovery attempt and clear sensitive in-memory state.
  void cancel() {
    state = const RecoveryState();
  }
}

final recoveryProvider = StateNotifierProvider<RecoveryNotifier, RecoveryState>(
  (ref) {
    return RecoveryNotifier(ref.read(authRepositoryProvider));
  },
);
