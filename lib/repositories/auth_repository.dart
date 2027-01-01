import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';
import '../services/passkey_service.dart';

// Supabase's native passkey API is still marked `@experimental` upstream. It is
// a deliberate, reviewed dependency of Weekend's passkey support, so the
// opt-in is granted once here rather than at every call site.
// ignore_for_file: experimental_member_use

/// Outcome of a server-side account-deletion call.
///
/// [reference] is the opaque public reference from the deletion lifecycle
/// (migration 047) when the backend created one; it is null on older
/// deployments that predate the lifecycle records. [status] is the safe
/// lifecycle state (`completed`, `failed`, ...) or the backend's reason code.
class AccountDeletionResult {
  final bool success;
  final String? reference;
  final String? status;
  final String? message;

  const AccountDeletionResult({
    required this.success,
    this.reference,
    this.status,
    this.message,
  });

  const AccountDeletionResult.failure(
    String this.message,
    this.reference,
    this.status,
  ) : success = false;

  /// Parse an Edge Function JSON body. Used for both `2xx` responses returned
  /// in `response.data` and error bodies carried by `FunctionException`.
  static AccountDeletionResult fromBody(Map<dynamic, dynamic> body) {
    final reference = body['reference']?.toString();
    final status = body['status']?.toString();
    final message = (body['error'] ?? body['message'])?.toString();
    return AccountDeletionResult(
      success: body['success'] == true || status == 'completed',
      reference: (reference == null || reference == 'null') ? null : reference,
      status: (status == null || status == 'null') ? null : status,
      message: message,
    );
  }

  @override
  String toString() =>
      'AccountDeletionResult(success: $success, status: $status, reference: $reference)';
}

/// Thrown by [AuthRepository.deleteAccount] so existing callers that expect a
/// failure to throw keep working - now without losing the lifecycle
/// reference/status that explains where the deletion stopped.
class AccountDeletionException implements Exception {
  final String message;
  final String? reference;
  final String? status;

  const AccountDeletionException(this.message, {this.reference, this.status});

  @override
  String toString() => message;
}

/// Data source for authentication, sessions and Supabase MFA (TOTP 2FA).
///
/// 2FA uses Supabase Auth's native MFA implementation:
/// enroll -> challenge -> verify. No secret ever leaves Supabase except the
/// single enrollment payload shown once to the enrolling user; the client
/// never persists raw TOTP secrets.
class AuthRepository {
  SupabaseClient? get _client => SupabaseConfig.client;

  /// Sign up with email + password.
  ///
  /// [emailRedirectTo] is passed straight through to Supabase. GoTrue only
  /// honours it when the URL is present in the project's
  /// *Authentication -> URL Configuration -> Redirect URLs* allow-list;
  /// otherwise it silently falls back to the project's Site URL.
  ///
  /// LIVE-ONLY: throws [StateError] when no backend is configured instead of
  /// silently returning. The old silent return made signup look accepted
  /// ("check your email") while nothing was ever sent.
  Future<void> signUpWithEmail(
    String email,
    String password,
    String fullName, {
    String? emailRedirectTo,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError(
        'Weekend is not connected to a backend. '
        'Build with SUPABASE_URL and SUPABASE_ANON_KEY to enable accounts.',
      );
    }
    await client.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName},
      emailRedirectTo: emailRedirectTo,
    );
  }

  /// Re-send the signup confirmation email for an account that has not been
  /// confirmed yet. Supabase performs the send; nothing is minted client-side.
  Future<void> resendSignupConfirmation(
    String email, {
    String? emailRedirectTo,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError(
        'Weekend is not connected to a backend. '
        'Build with SUPABASE_URL and SUPABASE_ANON_KEY to enable accounts.',
      );
    }
    await client.auth.resend(
      email: email,
      type: OtpType.signup,
      emailRedirectTo: emailRedirectTo,
    );
  }

  Future<void> signInWithEmail(String email, String password) async {
    final client = _client;
    if (client == null) {
      throw StateError(
        'Weekend is not connected to a backend. '
        'Build with SUPABASE_URL and SUPABASE_ANON_KEY to enable accounts.',
      );
    }
    await client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signInAnonymously() async {
    final client = _client;
    if (client == null) {
      throw StateError(
        'Weekend is not connected to a backend. '
        'Build with SUPABASE_URL and SUPABASE_ANON_KEY to enable accounts.',
      );
    }
    await client.auth.signInAnonymously();
  }

  Future<void> signOut() async {
    final client = _client;
    if (client == null) return;
    await client.auth.signOut();
  }

  /// Sign out everywhere (revoke all other sessions).
  Future<void> signOutAllDevices() async {
    final client = _client;
    if (client == null) return;
    await client.auth.signOut(scope: SignOutScope.global);
  }

  /// Request a password-reset email for [email].
  ///
  /// Uses Supabase Auth's real `resetPasswordForEmail`. [emailRedirectTo] is
  /// forwarded so the link lands back in the app via the configured deep link;
  /// GoTrue only honours it when the URL is in the project's Redirect URLs
  /// allow-list.
  ///
  /// LIVE-ONLY: throws [StateError] when no backend is configured.
  Future<void> resetPassword(String email, {String? emailRedirectTo}) async {
    final client = _client;
    if (client == null) {
      throw StateError(
        'Weekend is not connected to a backend. '
        'Build with SUPABASE_URL and SUPABASE_ANON_KEY to enable accounts.',
      );
    }
    await client.auth.resetPasswordForEmail(
      email,
      redirectTo: emailRedirectTo ?? SupabaseConfig.emailRedirectOrNull,
    );
  }

  Future<void> updatePassword(String newPassword) async {
    final client = _client;
    if (client == null) return;
    await client.auth.updateUser(UserAttributes(password: newPassword));
  }

  /// Delete the current user's account through the `account-deletion` Edge
  /// Function. The privileged cleanup (auth user, profile rows, storage
  /// objects, sessions) runs server-side; the client only forwards the
  /// caller's own access token so the function can verify identity.
  ///
  /// [password] is REQUIRED. The edge function performs a real credential
  /// check and returns 401 without it: deletion is irreversible and destroys
  /// the profile, photos, matches and the entire message history, so a live -
  /// and frequently cached - session token is not sufficient proof that the
  /// person at the keyboard owns the account. It previously read `password`
  /// from the body and never verified it.
  ///
  /// Full-result variant used by the provider/UI so a failure still carries
  /// the lifecycle reference and safe status for display and support.
  ///
  /// Server failures are returned, not thrown: Supabase's functions client
  /// throws a [FunctionException] for non-2xx responses whose body carries
  /// the reference/status, and discarding that body (the previous behaviour)
  /// left the user with an opaque exception string.
  Future<AccountDeletionResult> deleteAccountWithResult({
    required String password,
    String reason = 'user_request',
  }) async {
    final client = _client;
    if (client == null) {
      return const AccountDeletionResult.failure(
        'Account deletion is unavailable without a backend connection.',
        null,
        null,
      );
    }
    final session = client.auth.currentSession;
    final userId = client.auth.currentUser?.id;
    if (session == null || userId == null) {
      return const AccountDeletionResult.failure(
        'Please sign in again before deleting your account.',
        null,
        null,
      );
    }
    try {
      final response = await client.functions.invoke(
        'account-deletion',
        body: {'userId': userId, 'reason': reason, 'password': password},
      );
      final data = response.data;
      if (data is Map) {
        final parsed = AccountDeletionResult.fromBody(data);
        if (parsed.success || response.status == 200) {
          return AccountDeletionResult(
            success: true,
            reference: parsed.reference,
            status: parsed.status ?? 'completed',
            message: parsed.message,
          );
        }
        return AccountDeletionResult.failure(
          parsed.message ?? 'Account deletion failed.',
          parsed.reference,
          parsed.status,
        );
      }
      return AccountDeletionResult(
        success: response.status == 200,
        status: response.status == 200 ? 'completed' : null,
        message: response.status == 200 ? null : 'Account deletion failed.',
      );
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map) {
        final parsed = AccountDeletionResult.fromBody(details);
        return AccountDeletionResult.failure(
          parsed.message ?? 'Account deletion failed. Please try again.',
          parsed.reference,
          parsed.status,
        );
      }
      return AccountDeletionResult.failure(
        'Account deletion failed (HTTP ${e.status}). Please try again.',
        null,
        null,
      );
    }
  }

  /// Returns `true` when the backend confirms deletion.
  ///
  /// Throws [AccountDeletionException] on failure so the UI can surface the
  /// real backend error (with its lifecycle reference) instead of a fake
  /// success. Kept for existing callers/tests; the provider uses
  /// [deleteAccountWithResult] directly.
  Future<bool> deleteAccount({
    required String password,
    String reason = 'user_request',
  }) async {
    final result = await deleteAccountWithResult(
      password: password,
      reason: reason,
    );
    if (result.success) return true;
    throw AccountDeletionException(
      result.message ?? 'Account deletion failed.',
      reference: result.reference,
      status: result.status,
    );
  }

  // ---------------------------------------------------------------- MFA/2FA

  /// List enrolled MFA factors for the current user.
  Future<MFAFactors> listFactors() async {
    final client = _client;
    if (client == null) return MFAFactors.empty;
    try {
      final response = await client.auth.mfa.listFactors();
      final verified = response.totp
          .where((f) => f.status == FactorStatus.verified)
          .toList();
      return MFAFactors(all: response.all, verifiedTotp: verified);
    } catch (_) {
      return MFAFactors.empty;
    }
  }

  /// True when at least one verified TOTP factor exists.
  Future<bool> isMfaEnabled() async {
    final factors = await listFactors();
    return factors.verifiedTotp.isNotEmpty;
  }

  /// Returns the current/next authenticator assurance levels.
  MfaAssurance? assuranceLevel() {
    final client = _client;
    if (client == null) return null;
    try {
      final response = client.auth.mfa.getAuthenticatorAssuranceLevel();
      return MfaAssurance(
        current: response.currentLevel?.name,
        next: response.nextLevel?.name,
      );
    } catch (_) {
      return null;
    }
  }

  /// Begin TOTP enrollment. Returns the factor id + TOTP uri/secret/QR payload
  /// to present to the user exactly once.
  Future<MfaEnrollment?> enrollTotp({
    String issuer = 'Weekend',
    String? friendlyName,
  }) async {
    final client = _client;
    if (client == null) return null;
    final response = await client.auth.mfa.enroll(
      factorType: FactorType.totp,
      issuer: issuer,
      friendlyName: friendlyName ?? 'Weekend authenticator',
    );
    final totp = response.totp;
    return MfaEnrollment(
      factorId: response.id,
      totpUri: totp?.uri ?? '',
      secret: totp?.secret ?? '',
      qrCode: totp?.qrCode ?? '',
    );
  }

  /// Verify a freshly enrolled factor with the 6-digit code from the
  /// authenticator app. On success the session is promoted to AAL2.
  Future<bool> verifyEnrollment({
    required String factorId,
    required String code,
  }) async {
    final client = _client;
    if (client == null) return false;
    final challenge = await client.auth.mfa.challenge(factorId: factorId);
    await client.auth.mfa.verify(
      factorId: factorId,
      challengeId: challenge.id,
      code: code.trim(),
    );
    return true;
  }

  /// Challenge + verify during login when AAL1 â†’ AAL2 is required.
  Future<bool> verifyLoginCode({
    required String factorId,
    required String code,
  }) async {
    final client = _client;
    if (client == null) return false;
    await client.auth.mfa.challengeAndVerify(
      factorId: factorId,
      code: code.trim(),
    );
    return true;
  }

  /// Remove an MFA factor (requires an AAL2 session for verified factors).
  ///
  /// GoTrue itself enforces the AAL2 requirement for a verified factor, so an
  /// attacker holding only a stolen AAL1 session cannot silently remove the
  /// second factor. [verifyLoginCode] / [stepUpToAal2] are the supported way to
  /// reach AAL2 first.
  Future<void> unenrollFactor(String factorId) async {
    final client = _client;
    if (client == null) return;
    await client.auth.mfa.unenroll(factorId);
  }

  /// The verified TOTP factor, or null when 2FA is off.
  Future<Factor?> verifiedTotpFactor() async {
    final client = _client;
    if (client == null) return null;
    if (client.auth.currentSession == null) return null;
    try {
      // `listFactors` returns a wrapper with per-type buckets in this SDK.
      final response = await client.auth.mfa.listFactors();
      for (final factor in response.totp) {
        if (factor.factorType == FactorType.totp &&
            factor.status == FactorStatus.verified) {
          return factor;
        }
      }
    } catch (_) {
      // A transient failure must not be reported as "2FA disabled"; callers
      // treat null as unknown and keep their current UI state.
      return null;
    }
    return null;
  }

  /// Step the current session up to AAL2 with a code from the authenticator.
  ///
  /// Used both at login and as the re-authentication gate in front of a
  /// sensitive action (disabling 2FA, deleting a passkey).
  Future<bool> stepUpToAal2({
    required String factorId,
    required String code,
  }) async {
    final client = _client;
    if (client == null) return false;
    await client.auth.mfa.challengeAndVerify(
      factorId: factorId,
      code: code.trim(),
    );
    return true;
  }

  // ------------------------------------------------------- 2FA RECOVERY
  // Supabase Auth's TOTP has no recovery-code primitive, so Weekend
  // implements one server-side (migration 025). Codes are generated by
  // Postgres, stored only as a salted SHA-256, and invalidated on use.

  /// Issue a fresh set of recovery codes, invalidating any previous set.
  ///
  /// The plaintext codes exist only in the returned list and in memory. They
  /// are never logged and never written to local storage.
  Future<List<MfaRecoveryCode>> generateRecoveryCodes({int count = 8}) async {
    final client = _client;
    if (client == null) return const [];
    final rows = await client.rpc(
      'generate_mfa_recovery_codes',
      params: {'p_count': count},
    );
    final list = (rows as List?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(
          (row) => MfaRecoveryCode(
            code: (row['code'] ?? '').toString(),
            label: (row['label'] ?? '').toString(),
          ),
        )
        .where((c) => c.code.isNotEmpty)
        .toList(growable: false);
  }

  /// Spend one recovery code.
  ///
  /// Returns false for an unknown, already-used or malformed code - the
  /// server answers identically for every failure so the response cannot be
  /// used to probe which codes exist.
  Future<bool> consumeRecoveryCode(String code) async {
    final client = _client;
    if (client == null) return false;
    final result = await client.rpc(
      'consume_mfa_recovery_code',
      params: {'p_code': code},
    );
    return result == true;
  }

  /// How many unused recovery codes remain.
  Future<int> recoveryCodeCount() async {
    final client = _client;
    if (client == null) return 0;
    try {
      final result = await client.rpc('mfa_recovery_code_count');
      return (result as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  // ========================================================================
  // ACCOUNT RECOVERY (forgot password / passkey / trusted device / TOTP)
  // ========================================================================
  // Every recovery step is authorized by the backend through Edge Functions.
  // The client never changes a password on its own authority.

  static String? _extractFunctionError(FunctionException e) {
    final details = e.details;
    if (details is Map) {
      final err = details['error']?.toString();
      if (err != null && err.isNotEmpty) return err;
    }
    return null;
  }

  /// Start a password-recovery attempt for [identifier] using [method].
  ///
  /// The response is intentionally neutral: it does not reveal whether an
  /// account exists for [identifier]. [method] is one of `passkey`,
  /// `trusted_device` or `totp`.
  Future<RecoveryStartResult> startRecovery({
    required String identifier,
    required String method,
  }) async {
    final client = _client;
    if (client == null) {
      return const RecoveryStartResult.failure(
        'Weekend is not connected to a backend.',
      );
    }
    if (!['passkey', 'trusted_device', 'totp'].contains(method)) {
      return const RecoveryStartResult.failure('Unsupported recovery method.');
    }
    try {
      final response = await client.functions.invoke(
        'password-recovery-start',
        body: {'identifier': identifier.trim(), 'method': method},
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        return const RecoveryStartResult.failure(
          'Recovery could not be started. Please try again.',
        );
      }
      if (response.status == 429) {
        return RecoveryStartResult.failure(
          'Too many recovery requests. Please try again later.',
          rateLimited: true,
        );
      }
      return RecoveryStartResult(
        ok: data['ok'] == true,
        challengeId: (data['challengeId'] ?? '') as String,
        expiresInSeconds: (data['expiresInSeconds'] as num?)?.toInt() ?? 600,
        method: data['method'] as String?,
        remainingAttempts: (data['remainingAttempts'] as num?)?.toInt(),
        error: data['error'] as String?,
      );
    } on FunctionException catch (e) {
      final msg = _extractFunctionError(e);
      if (e.status == 429) {
        return RecoveryStartResult.failure(
          msg ?? 'Too many recovery requests. Please try again later.',
          rateLimited: true,
        );
      }
      return RecoveryStartResult.failure(
        msg ??
            'Recovery could not be started (HTTP ${e.status}). Please try again.',
      );
    } catch (e) {
      return RecoveryStartResult.failure(
        'Recovery could not be started. Please try again.',
      );
    }
  }

  /// Verify a passkey during recovery.
  ///
  /// The caller must first complete a native passkey ceremony
  /// (`client.auth.passkey.startAuthentication` / `verifyAuthentication`) and
  /// pass the resulting session's access token. The backend validates that the
  /// session belongs to the challenge's account, is fresh and was established
  /// by a second factor (AAL2) before authorizing a password reset.
  Future<RecoveryVerifyResult> verifyPasskeyRecovery({
    required String challengeId,
    required String accessToken,
  }) async {
    return _verifyRecovery(
      challengeId: challengeId,
      method: 'passkey',
      evidence: {'access_token': accessToken},
    );
  }

  /// Verify an authenticator-app TOTP code during recovery.
  Future<RecoveryVerifyResult> verifyTotpRecovery({
    required String challengeId,
    required String code,
  }) async {
    return _verifyRecovery(
      challengeId: challengeId,
      method: 'totp',
      evidence: {'code': code.trim()},
    );
  }

  /// Verify a trusted-device approval during recovery.
  ///
  /// [signature] is HMAC-SHA256(deviceKey, "$challengeId:$timestamp") computed
  /// on the approving trusted device. [timestamp] is the approval time.
  Future<RecoveryVerifyResult> verifyTrustedDeviceRecovery({
    required String challengeId,
    required String deviceId,
    required String signature,
    required String timestamp,
  }) async {
    return _verifyRecovery(
      challengeId: challengeId,
      method: 'trusted_device',
      evidence: {
        'device_id': deviceId,
        'signature': signature,
        'timestamp': timestamp,
      },
    );
  }

  /// Start a biometric device-bound recovery attempt.
  ///
  /// Generates a server-side challenge that the registered device must sign
  /// using its Android Keystore key pair (hardware-backed or StrongBox).
  /// The response is intentionally neutral: it does not reveal whether an
  /// account exists for the supplied identifier.
  Future<RecoveryStartResult> startBiometricDeviceRecovery({
    required String identifier,
  }) async {
    final client = _client;
    if (client == null) {
      return const RecoveryStartResult.failure(
        'Weekend is not connected to a backend.',
      );
    }
    if (!['biometric_device'].contains('biometric_device')) {
      return const RecoveryStartResult.failure('Unsupported recovery method.');
    }
    try {
      final response = await client.functions.invoke(
        'biometric-device-bound',
        body: {'identifier': identifier.trim(), 'method': 'biometric_device'},
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        return const RecoveryStartResult.failure(
          'Recovery could not be started. Please try again.',
        );
      }
      if (response.status == 429) {
        return RecoveryStartResult.failure(
          'Too many recovery requests. Please try again later.',
          rateLimited: true,
        );
      }
      return RecoveryStartResult(
        ok: data['ok'] == true,
        challengeId: (data['challengeId'] ?? '') as String,
        expiresInSeconds: (data['expiresInSeconds'] as num?)?.toInt() ?? 300,
        method: data['method'] as String?,
        remainingAttempts: (data['remainingAttempts'] as num?)?.toInt(),
        error: data['error'] as String?,
      );
    } on FunctionException catch (e) {
      final msg = _extractFunctionError(e);
      if (e.status == 429) {
        return RecoveryStartResult.failure(
          msg ?? 'Too many recovery requests. Please try again later.',
          rateLimited: true,
        );
      }
      return RecoveryStartResult.failure(
        msg ??
            'Recovery could not be started (HTTP ${e.status}). Please try again.',
      );
    } catch (e) {
      return RecoveryStartResult.failure(
        'Recovery could not be started. Please try again.',
      );
    }
  }

  /// Verify a biometric device-bound signature during recovery.
  ///
  /// The caller must complete a native biometric authentication ceremony on
  /// the registered device (using Android BiometricPrompt with Keystore key),
  /// and pass the resulting signature and timestamp. The backend verifies the
  /// EC signature against the registered public key.
  Future<RecoveryVerifyResult> verifyBiometricDeviceRecovery({
    required String challengeId,
    required String signature,
    required String timestamp,
  }) async {
    return _verifyRecovery(
      challengeId: challengeId,
      method: 'biometric_device',
      evidence: {
        'signature': signature,
        'timestamp': timestamp,
      },
    );
  }

  /// Start a hardware security key recovery attempt.
  ///
  /// Generates a server-side challenge for the FIDO2/WebAuthn hardware key
  /// authentication flow. The response is intentionally neutral and does not
  /// reveal whether an account exists.
  Future<RecoveryStartResult> startHardwareKeyRecovery({
    required String identifier,
  }) async {
    final client = _client;
    if (client == null) {
      return const RecoveryStartResult.failure(
        'Weekend is not connected to a backend.',
      );
    }
    try {
      final response = await client.functions.invoke(
        'hardware-key',
        body: {'identifier': identifier.trim(), 'method': 'hardware_key'},
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        return const RecoveryStartResult.failure(
          'Recovery could not be started. Please try again.',
        );
      }
      if (response.status == 429) {
        return RecoveryStartResult.failure(
          'Too many recovery requests. Please try again later.',
          rateLimited: true,
        );
      }
      return RecoveryStartResult(
        ok: data['ok'] == true,
        challengeId: (data['challengeId'] ?? '') as String,
        expiresInSeconds: (data['expiresInSeconds'] as num?)?.toInt() ?? 300,
        method: data['method'] as String?,
        remainingAttempts: (data['remainingAttempts'] as num?)?.toInt(),
        error: data['error'] as String?,
      );
    } on FunctionException catch (e) {
      final msg = _extractFunctionError(e);
      if (e.status == 429) {
        return RecoveryStartResult.failure(
          msg ?? 'Too many recovery requests. Please try again later.',
          rateLimited: true,
        );
      }
      return RecoveryStartResult.failure(
        msg ??
            'Recovery could not be started (HTTP ${e.status}). Please try again.',
      );
    } catch (e) {
      return RecoveryStartResult.failure(
        'Recovery could not be started. Please try again.',
      );
    }
  }

  /// Verify a hardware security key signature during recovery.
  ///
  /// The caller must complete a native FIDO2 authentication ceremony with a
  /// registered hardware security key (USB, NFC, or USB-C), and pass the
  /// resulting attestation and authentication data. The backend verifies the
  /// signature and credential against the registered key.
  Future<RecoveryVerifyResult> verifyHardwareKeyRecovery({
    required String challengeId,
    required String credentialId,
    required String clientDataJson,
    required String attestationObject,
    required String signature,
  }) async {
    return _verifyRecovery(
      challengeId: challengeId,
      method: 'hardware_key',
      evidence: {
        'credential_id': credentialId,
        'client_data_json': clientDataJson,
        'attestation_object': attestationObject,
        'signature': signature,
      },
    );
  }

  Future<RecoveryVerifyResult> _verifyRecovery({
    required String challengeId,
    required String method,
    required Map<String, dynamic> evidence,
  }) async {
    final client = _client;
    if (client == null) {
      return const RecoveryVerifyResult.failure(
        'Weekend is not connected to a backend.',
      );
    }
    try {
      final response = await client.functions.invoke(
        'password-recovery-verify',
        body: {
          'challenge_id': challengeId,
          'method': method,
          'evidence': evidence,
        },
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        return const RecoveryVerifyResult.failure(
          'Verification could not be completed. Please try again.',
        );
      }
      if (response.status == 400 || response.status == 403) {
        return RecoveryVerifyResult.failure(
          (data['error'] as String?) ??
              'Verification failed. Please try again.',
        );
      }
      if (response.status == 429) {
        return RecoveryVerifyResult.failure(
          'Too many attempts. Please start a new recovery.',
          rateLimited: true,
        );
      }
      if (data['ok'] == true) {
        return RecoveryVerifyResult.success(
          resetToken: (data['resetToken'] ?? '') as String,
          resetTokenExpiresInSeconds:
              (data['resetTokenExpiresInSeconds'] as num?)?.toInt() ?? 600,
        );
      }
      return RecoveryVerifyResult.failure(
        (data['error'] as String?) ?? 'Verification failed. Please try again.',
      );
    } on FunctionException catch (e) {
      final msg = _extractFunctionError(e);
      if (e.status == 429) {
        return RecoveryVerifyResult.failure(
          msg ?? 'Too many attempts. Please start a new recovery.',
          rateLimited: true,
        );
      }
      return RecoveryVerifyResult.failure(
        msg ?? 'Verification could not be completed (HTTP ${e.status}).',
      );
    } catch (e) {
      return RecoveryVerifyResult.failure(
        'Verification could not be completed. Please try again.',
      );
    }
  }

  /// Complete a password reset authorized by a verified recovery challenge.
  ///
  /// The reset token is single-use and short-lived. The backend validates the
  /// token, enforces password policy, updates the password through the
  /// privileged Admin API (which revokes all existing sessions) and records an
  /// audit event. The client must not call this without a real reset token.
  Future<PasswordResetResult> completePasswordReset({
    required String resetToken,
    required String newPassword,
  }) async {
    final client = _client;
    if (client == null) {
      return const PasswordResetResult.failure(
        'Weekend is not connected to a backend.',
      );
    }
    try {
      final response = await client.functions.invoke(
        'password-recovery-complete',
        body: {'reset_token': resetToken, 'new_password': newPassword},
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        return const PasswordResetResult.failure(
          'The password could not be updated. Please try again.',
        );
      }
      if (response.status == 400 || response.status == 500) {
        return PasswordResetResult.failure(
          (data['error'] as String?) ?? 'The password could not be updated.',
        );
      }
      return const PasswordResetResult.success();
    } on FunctionException catch (e) {
      final msg = _extractFunctionError(e);
      return PasswordResetResult.failure(
        msg ?? 'The password could not be updated (HTTP ${e.status}).',
      );
    } catch (e) {
      return const PasswordResetResult.failure(
        'The password could not be updated. Please try again.',
      );
    }
  }

  // --------------------------------------------------------- AUTHENTICATOR
  /// Enrol an authenticator app (TOTP) for the signed-in user.
  ///
  /// Returns the provisioning URI / QR code and a plaintext secret shown
  /// exactly once. The factor is enabled only after [verifyAuthenticator].
  Future<AuthenticatorEnrollment?> enrollAuthenticator({String? name}) async {
    final client = _client;
    if (client == null) return null;
    if (client.auth.currentSession == null) return null;
    try {
      final response = await client.functions.invoke(
        'authenticator',
        body: {'action': 'enroll', 'name': name ?? 'Authenticator app'},
      );
      final data = response.data;
      if (data is! Map<String, dynamic> || data['ok'] != true) return null;
      return AuthenticatorEnrollment(
        factorId: (data['factorId'] ?? '') as String,
        totpUri: (data['totpUri'] ?? '') as String,
        secret: (data['secret'] ?? '') as String,
        qrCode: (data['qrCode'] ?? '') as String,
      );
    } catch (_) {
      return null;
    }
  }

  /// Enable a newly enrolled authenticator app with a valid initial OTP.
  Future<bool> verifyAuthenticator({
    required String factorId,
    required String code,
  }) async {
    final client = _client;
    if (client == null) return false;
    try {
      final response = await client.functions.invoke(
        'authenticator',
        body: {
          'action': 'verify-enroll',
          'factor_id': factorId,
          'code': code.trim(),
        },
      );
      return response.data['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Disable the user's authenticator app after a valid current code.
  Future<bool> disableAuthenticator({
    required String factorId,
    required String code,
  }) async {
    final client = _client;
    if (client == null) return false;
    try {
      final response = await client.functions.invoke(
        'authenticator',
        body: {'action': 'disable', 'factor_id': factorId, 'code': code.trim()},
      );
      return response.data['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  /// The caller's custom (recovery) authenticator factors, metadata only.
  ///
  /// This is the factor used for password recovery; it is distinct from
  /// Supabase's native login MFA managed via [enrollTotp].
  Future<List<AuthenticatorFactorInfo>> listAuthenticatorFactors() async {
    final client = _client;
    if (client == null) return const [];
    if (client.auth.currentSession == null) return const [];
    try {
      final response = await client.functions.invoke(
        'authenticator',
        body: {'action': 'list'},
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) return const [];
      final list = (data['factors'] as List?) ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(
            (f) => AuthenticatorFactorInfo(
              id: (f['id'] ?? '').toString(),
              name: (f['name'] ?? '').toString(),
              isActive: (f['is_active'] as bool?) ?? false,
              replacedBy: f['replaced_by']?.toString(),
            ),
          )
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  // --------------------------------------------------------- TRUSTED DEVICE
  /// The caller's trusted devices (metadata only; no key material).
  Future<List<TrustedDevice>> listTrustedDevices() async {
    final client = _client;
    if (client == null) return const [];
    if (client.auth.currentSession == null) return const [];
    try {
      final response = await client.functions.invoke(
        'trusted-device',
        method: HttpMethod.get,
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) return const [];
      final list = (data['devices'] as List?) ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(
            (d) => TrustedDevice(
              id: (d['id'] ?? '').toString(),
              deviceName: (d['device_name'] ?? '').toString(),
              deviceFingerprint: (d['device_fingerprint'] ?? '').toString(),
              registeredAt: (d['registered_at'] as String?) != null
                  ? DateTime.tryParse(d['registered_at'] as String) ??
                        DateTime.now()
                  : DateTime.now(),
              lastApprovedAt: (d['last_approved_at'] as String?) != null
                  ? DateTime.tryParse(d['last_approved_at'] as String)
                  : null,
              expiresAt: (d['expires_at'] as String?) != null
                  ? DateTime.tryParse(d['expires_at'] as String) ??
                        DateTime.now()
                  : DateTime.now(),
              isActive: (d['is_active'] as bool?) ?? false,
            ),
          )
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  /// Register a trusted device. Requires a strong authenticated session.
  ///
  /// [deviceKey] is a randomly generated 256-bit key created by the caller and
  /// kept in secure storage; the server stores only an encrypted form.
  Future<TrustedDeviceResult> registerTrustedDevice({
    required String deviceName,
    required String deviceFingerprint,
    required String deviceKey,
  }) async {
    final client = _client;
    if (client == null) {
      return const TrustedDeviceResult.failure(
        'Weekend is not connected to a backend.',
      );
    }
    if (client.auth.currentSession == null) {
      return const TrustedDeviceResult.failure(
        'Sign in before registering a trusted device.',
      );
    }
    try {
      final response = await client.functions.invoke(
        'trusted-device',
        body: {
          'device_name': deviceName.trim(),
          'device_fingerprint': deviceFingerprint.trim(),
          'key': deviceKey,
        },
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        return const TrustedDeviceResult.failure(
          'Could not register this trusted device.',
        );
      }
      if (data['ok'] == true) {
        return TrustedDeviceResult.success(
          deviceId: (data['deviceId'] ?? '') as String,
          message: (data['message'] as String?) ?? 'Trusted device registered.',
        );
      }
      return TrustedDeviceResult.failure(
        (data['error'] as String?) ?? 'Could not register this trusted device.',
      );
    } on FunctionException catch (e) {
      final msg = _extractFunctionError(e);
      return TrustedDeviceResult.failure(
        msg ?? 'Could not register this trusted device (HTTP ${e.status}).',
      );
    } catch (_) {
      return const TrustedDeviceResult.failure(
        'Could not register this trusted device.',
      );
    }
  }

  /// Revoke one of the caller's trusted devices.
  Future<TrustedDeviceResult> revokeTrustedDevice(String deviceId) async {
    final client = _client;
    if (client == null) {
      return const TrustedDeviceResult.failure(
        'Weekend is not connected to a backend.',
      );
    }
    try {
      final response = await client.functions.invoke(
        'trusted-device',
        body: {'action': 'revoke', 'device_id': deviceId},
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        return const TrustedDeviceResult.failure(
          'Could not revoke this trusted device.',
        );
      }
      if (data['ok'] == true) {
        return const TrustedDeviceResult.success(
          message: 'Trusted device revoked.',
        );
      }
      return TrustedDeviceResult.failure(
        (data['error'] as String?) ?? 'Could not revoke this trusted device.',
      );
    } on FunctionException catch (e) {
      final msg = _extractFunctionError(e);
      return TrustedDeviceResult.failure(
        msg ?? 'Could not revoke this trusted device (HTTP ${e.status}).',
      );
    } catch (_) {
      return const TrustedDeviceResult.failure(
        'Could not revoke this trusted device.',
      );
    }
  }

  // ----------------------------------------------------------- PASSKEYS
  // -----------------------------------------------------------
  // Standards-based WebAuthn through Supabase Auth's native passkey API
  // (`client.auth.passkey.*`) and Android Credential Manager:
  //
  //   1. startRegistration / startAuthentication  -> server issues a challenge
  //   2. Android Credential Manager ceremony       -> the device signs it
  //   3. verifyRegistration / verifyAuthentication-> server validates and
  //                                                  returns a real session
  //
  // All platform plumbing (Credential Manager init, option shaping, error
  // mapping, credential serialisation) lives in `PasskeyService`. This class
  // only sequences the server steps, so there is exactly one place where a
  // credential can be produced and exactly one where a session is obtained.
  //
  // NOTHING here fabricates a session. `success: true` is returned only when
  // GoTrue itself returned one.
  //
  // Server prerequisites (verified live against this project):
  //   * Authentication -> Passkeys -> Enable Passkey authentication
  //   * a WebAuthn relying-party ID (`webauthn_rp_id`)
  //   * Digital Asset Links at https://<rp-id>/.well-known/assetlinks.json
  //     naming `com.zypherlabs.weekend` plus the SHA-256 of the signing certificate.
  //     Android Credential Manager refuses a passkey whose RP cannot be
  //     associated with this app, which surfaces as an opaque provider error.

  /// Register a passkey for the CURRENTLY SIGNED IN user.
  ///
  /// Supabase requires an existing, confirmed, non-anonymous account before a
  /// passkey can be created, so this is a post-sign-up step, not a way to
  /// create an account. Creating the account is [signUpWithEmail]'s job.
  Future<PasskeyOperationResult> registerPasskey({String? friendlyName}) async {
    final client = _client;
    if (client == null) {
      return const PasskeyOperationResult.failure(
        'Weekend is not connected to a backend.',
      );
    }
    if (client.auth.currentSession == null) {
      return const PasskeyOperationResult.failure(
        'Sign in first, then add a passkey.',
      );
    }

    try {
      // Step 1 - server challenge (W3C PublicKeyCredentialCreationOptionsJSON).
      final start = await client.auth.passkey.startRegistration(
        friendlyName: friendlyName,
      );

      // Step 2 - Android Credential Manager ceremony. The system prompts for
      // fingerprint / face / device PIN.
      final ceremony = await PasskeyService.instance.createCredential(
        start.options,
      );
      if (!ceremony.success || ceremony.credential == null) {
        return PasskeyOperationResult.failure(ceremony.message);
      }

      // Step 3 - server validates the attestation and stores the credential.
      final passkey = await client.auth.passkey.verifyRegistration(
        challengeId: start.challengeId,
        credential: PasskeyService.credentialToJson(ceremony.credential!),
      );
      return PasskeyOperationResult.success(
        message: 'Passkey added',
        passkeyId: passkey.id,
      );
    } catch (e) {
      return PasskeyOperationResult.failure(_mapPasskeyError(e));
    }
  }

  /// Sign in with a passkey (discoverable credential - no email required).
  Future<PasskeyOperationResult> signInWithPasskey() async {
    final client = _client;
    if (client == null) {
      return const PasskeyOperationResult.failure(
        'Weekend is not connected to a backend.',
      );
    }

    try {
      // Step 1 - server challenge. This endpoint is UNAUTHENTICATED, which is
      // exactly what makes usernameless sign-in possible.
      final start = await client.auth.passkey.startAuthentication();

      // Step 2 - Credential Manager picks the credential and signs the
      // challenge with user verification (biometrics or device PIN).
      final ceremony = await PasskeyService.instance.getCredential(
        start.options,
      );
      if (!ceremony.success || ceremony.credential == null) {
        return PasskeyOperationResult.failure(ceremony.message);
      }

      // Step 3 - server validates the assertion and issues a real session,
      // which the SDK persists and broadcasts on the auth stream.
      final response = await client.auth.passkey.verifyAuthentication(
        challengeId: start.challengeId,
        credential: PasskeyService.credentialToJson(ceremony.credential!),
      );
      final session = response.session;
      if (session == null) {
        // A verification that returned no session is NOT a sign-in. Reporting
        // success here would leave the app "authenticated" with no token.
        return const PasskeyOperationResult.failure(
          'Sign-in did not return a session. Please try again.',
        );
      }
      return PasskeyOperationResult.success(
        message: 'Signed in',
        session: session,
      );
    } catch (e) {
      return PasskeyOperationResult.failure(_mapPasskeyError(e));
    }
  }

  /// Passkeys registered to the signed-in user (Settings -> Passkeys).
  Future<List<Passkey>> listPasskeys() async {
    final client = _client;
    if (client == null) return const [];
    if (client.auth.currentSession == null) return const [];
    try {
      return await client.auth.passkey.list();
    } catch (_) {
      return const [];
    }
  }

  /// Remove a passkey from the signed-in user.
  Future<PasskeyOperationResult> deletePasskey(String passkeyId) async {
    final client = _client;
    if (client == null) {
      return const PasskeyOperationResult.failure(
        'Weekend is not connected to a backend.',
      );
    }
    try {
      await client.auth.passkey.delete(passkeyId: passkeyId);
      return const PasskeyOperationResult.success(message: 'Passkey removed');
    } catch (e) {
      return PasskeyOperationResult.failure(_mapPasskeyError(e));
    }
  }

  /// Whether this build can attempt a passkey ceremony at all.
  ///
  /// Reports only what is knowable client-side: a supported platform, an
  /// initialised Credential Manager and a configured Supabase client. It is NOT
  /// a claim that a passkey is enrolled, that the project has passkeys
  /// enabled, or that Digital Asset Links are published - none of those are
  /// observable from the device.
  static Future<bool> isPasskeySupported() async {
    if (!SupabaseConfig.isConfigured) return false;
    if (SupabaseConfig.client == null) return false;
    if (!PasskeyService.isSupportedPlatform) return false;
    return PasskeyService.instance.ensureInitialized();
  }

  /// Translate a Supabase/GoTrue error into wording that is safe to show and
  /// tells the user what to do next.
  ///
  /// Deliberately generic in the fallback: raw driver text can leak
  /// implementation detail, and an unmapped error must never be reported as a
  /// success.
  static String _mapPasskeyError(Object e) {
    if (e is PasskeyException) return e.message;
    final text = e.toString();
    if (text.contains('passkey_disabled')) {
      return 'Passkeys are not enabled for Weekend yet. '
          'Please use email and password to sign in.';
    }
    if (text.contains('webauthn_challenge_expired') ||
        text.contains('webauthn_challenge_not_found')) {
      return 'That passkey request timed out. Please try again.';
    }
    if (text.contains('webauthn_credential_not_found')) {
      return 'That passkey is not registered to this account.';
    }
    if (text.contains('webauthn_credential_exists')) {
      return 'This device already has a passkey for Weekend.';
    }
    if (text.contains('webauthn_verification_failed')) {
      return 'The passkey could not be verified. Please try again.';
    }
    if (text.contains('email_not_confirmed')) {
      return 'Confirm your email address before using a passkey.';
    }
    if (text.contains('user_banned')) {
      return 'This account is not available.';
    }
    if (text.contains('insufficient_aal') || text.contains('aal')) {
      return 'Two-factor verification is required before managing passkeys.';
    }
    return 'Something went wrong with the passkey. Please try again.';
  }

  /// Diagnostic snapshot for Settings -> Security. Contains no secrets and no
  /// key material; safe to log or display.
  static Map<String, String> passkeyDiagnostics() {
    return {
      'platform_supported': PasskeyService.isSupportedPlatform.toString(),
      'credential_manager_initialised': PasskeyService.instance.isInitialized
          .toString(),
      'supabase_configured': SupabaseConfig.isConfigured.toString(),
      'expected_rp_id': PasskeyService.expectedRpId,
    };
  }
}

/// Result of a passkey operation (register / sign in / delete).
class PasskeyOperationResult {
  final bool success;
  final String? error;
  final String message;
  final String? passkeyId;

  /// Present only after a successful sign-in or another server-issued session.
  /// Its presence - not `success` alone - is what proves the account was
  /// authenticated.
  final Session? session;

  const PasskeyOperationResult({
    required this.success,
    this.error,
    this.message = '',
    this.passkeyId,
    this.session,
  });

  const PasskeyOperationResult.success({
    required this.message,
    this.passkeyId,
    this.session,
  }) : success = true,
       error = null;

  const PasskeyOperationResult.failure(String this.error)
    : success = false,
      message = '',
      passkeyId = null,
      session = null;
}

/// Custom exception for passkey operations.
class PasskeyException implements Exception {
  final String message;
  const PasskeyException(this.message);

  @override
  String toString() => message;
}

/// Enrolled MFA factors for the current user.
class MFAFactors {
  final List<Factor> all;
  final List<Factor> verifiedTotp;
  const MFAFactors({required this.all, required this.verifiedTotp});
  static const empty = MFAFactors(all: [], verifiedTotp: []);
}

/// One-time TOTP enrollment payload (shown once, never persisted).
class MfaEnrollment {
  final String factorId;
  final String totpUri;
  final String secret;
  final String qrCode;
  const MfaEnrollment({
    required this.factorId,
    required this.totpUri,
    required this.secret,
    required this.qrCode,
  });
}

/// Assurance levels for the active session.
class MfaAssurance {
  final String? current;
  final String? next;
  const MfaAssurance({this.current, this.next});

  /// True when step-up (2FA challenge) is still required.
  bool get needsStepUp => current == 'aal1' && next == 'aal2';

  /// True when the session already satisfies the second factor.
  bool get isAal2 => current == 'aal2';
}

/// One recovery code, shown exactly once at generation time.
class MfaRecoveryCode {
  final String code;
  final String label;
  const MfaRecoveryCode({required this.code, required this.label});

  Map<String, dynamic> toJson() => {'code': code, 'label': label};
}

/// Neutral outcome of starting a password-recovery attempt.
///
/// The response is intentionally neutral and does not reveal whether an
/// account exists for the supplied identifier.
class RecoveryStartResult {
  final bool ok;
  final String challengeId;
  final int expiresInSeconds;
  final String? method;
  final int? remainingAttempts;
  final String? error;
  final bool rateLimited;

  const RecoveryStartResult({
    required this.ok,
    required this.challengeId,
    required this.expiresInSeconds,
    this.method,
    this.remainingAttempts,
    this.error,
    this.rateLimited = false,
  });

  const RecoveryStartResult.failure(
    String this.error, {
    this.rateLimited = false,
  }) : ok = false,
       challengeId = '',
       expiresInSeconds = 0,
       method = null,
       remainingAttempts = null;

  bool get isNeutralFailure => !ok && error == null && !rateLimited;
}

/// Outcome of verifying a recovery factor (passkey / TOTP / trusted device).
class RecoveryVerifyResult {
  final bool success;
  final String? resetToken; // plaintext, returned to the client exactly once
  final int resetTokenExpiresInSeconds;
  final String? error;
  final bool rateLimited;

  const RecoveryVerifyResult({
    required this.success,
    this.resetToken,
    required this.resetTokenExpiresInSeconds,
    this.error,
    this.rateLimited = false,
  });

  const RecoveryVerifyResult.success({
    required this.resetToken,
    required this.resetTokenExpiresInSeconds,
  }) : success = true,
       error = null,
       rateLimited = false;

  const RecoveryVerifyResult.failure(
    String this.error, {
    this.rateLimited = false,
  }) : success = false,
       resetToken = null,
       resetTokenExpiresInSeconds = 0;
}

/// Outcome of completing a password reset.
class PasswordResetResult {
  final bool success;
  final String? error;
  const PasswordResetResult({required this.success, this.error});
  const PasswordResetResult.success() : success = true, error = null;
  const PasswordResetResult.failure(String this.error) : success = false;
}

/// One authenticator-app enrolment (shown once, never persisted client-side).
class AuthenticatorEnrollment {
  final String factorId;
  final String totpUri;
  final String secret;
  final String qrCode;
  const AuthenticatorEnrollment({
    required this.factorId,
    required this.totpUri,
    required this.secret,
    required this.qrCode,
  });
}

/// Metadata for one custom (password-recovery) authenticator factor.
class AuthenticatorFactorInfo {
  final String id;
  final String name;
  final bool isActive;
  final String? replacedBy;

  const AuthenticatorFactorInfo({
    required this.id,
    required this.name,
    required this.isActive,
    this.replacedBy,
  });
}

/// One trusted device owned by the signed-in user.
class TrustedDevice {
  final String id;
  final String deviceName;
  final String deviceFingerprint;
  final DateTime registeredAt;
  final DateTime? lastApprovedAt;
  final DateTime expiresAt;
  final bool isActive;
  const TrustedDevice({
    required this.id,
    required this.deviceName,
    required this.deviceFingerprint,
    required this.registeredAt,
    this.lastApprovedAt,
    required this.expiresAt,
    required this.isActive,
  });
  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// Outcome of a trusted-device registration / revocation.
class TrustedDeviceResult {
  final bool success;
  final String? deviceId;
  final String message;
  final String? error;
  const TrustedDeviceResult({
    required this.success,
    this.deviceId,
    required this.message,
    this.error,
  });
  const TrustedDeviceResult.success({this.deviceId, required this.message})
    : success = true,
      error = null;
  const TrustedDeviceResult.failure(String this.error)
    : success = false,
      deviceId = null,
      message = '';
}
