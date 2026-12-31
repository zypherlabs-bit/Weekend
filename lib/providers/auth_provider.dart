import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

import '../models/models.dart';
import '../repositories/auth_repository.dart';
import '../services/notification_service.dart';
import '../services/secure_storage_service.dart';

final supabaseProvider = Provider<SupabaseClient?>((ref) {
  return SupabaseConfig.client;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

/// Short-lived in-memory rate limiter for MFA verification attempts.
/// 5 attempts per factor per 5 minutes, then the UI must cool down.
class MfaAttemptLimiter {
  static const int maxAttempts = 5;
  static const Duration window = Duration(minutes: 5);
  static const Duration lockout = Duration(minutes: 5);
  final Map<String, List<DateTime>> _attempts = {};
  final Map<String, DateTime> _lockedUntil = {};

  bool isLockedOut(String factorId) {
    final until = _lockedUntil[factorId];
    if (until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _lockedUntil.remove(factorId);
      return false;
    }
    return true;
  }

  DateTime? lockedUntil(String factorId) => _lockedUntil[factorId];

  bool registerAttempt(String factorId) {
    final now = DateTime.now();
    final list = _attempts.putIfAbsent(factorId, () => []);
    list.removeWhere((t) => now.difference(t) > window);
    list.add(now);
    if (list.length >= maxAttempts) {
      _lockedUntil[factorId] = now.add(lockout);
      list.clear();
      return false;
    }
    return true;
  }

  int remainingAttempts(String factorId) {
    final list = _attempts[factorId] ?? [];
    list.removeWhere((t) => DateTime.now().difference(t) > window);
    return (maxAttempts - list.length).clamp(0, maxAttempts);
  }

  void reset(String factorId) {
    _attempts.remove(factorId);
    _lockedUntil.remove(factorId);
  }
}

final authStateProvider = StateNotifierProvider<AuthNotifier, WeekendAuthState>(
  (ref) {
    return AuthNotifier(ref.watch(authRepositoryProvider));
  },
);

class AuthNotifier extends StateNotifier<WeekendAuthState> {
  final AuthRepository _repo;
  final MfaAttemptLimiter attemptLimiter = MfaAttemptLimiter();

  /// Lifecycle details of the most recent account-deletion attempt.
  ///
  /// Held on the notifier (not in [WeekendAuthState]) because a successful
  /// deletion resets the auth state to unauthenticated - and the router
  /// reacts to that reset - before the settings UI gets to read the
  /// reference it must show the user. Cleared at the start of each attempt.
  String? lastDeletionReference;
  String? lastDeletionStatus;
  String? lastDeletionMessage;

  AuthNotifier(this._repo) : super(const WeekendAuthState(isLoading: true)) {
    _listenToAuthChanges();
    _checkSession();
  }

  SupabaseClient? get _client => SupabaseConfig.client;

  StreamSubscription<AuthState>? _authSubscription;

  /// Sign-up wizard answers (birthday / gender / goal) waiting for a session
  /// to write them to `profiles`, plus the account they belong to.
  Map<String, String>? _pendingSignupDetails;
  String? _pendingSignupUserId;

  /// Mirror Supabase's own session stream.
  ///
  /// A session can appear outside this widget tree — the user confirms their
  /// address in a browser and returns to the app, a token is refreshed, or the
  /// account is revoked on another device. Listening to the SDK keeps the app
  /// state in step with the real session instead of guessing.
  void _listenToAuthChanges() {
    final client = _client;
    if (client == null) return;
    _authSubscription = client.auth.onAuthStateChange.listen(
      _handleAuthStateChange,
      onError: (Object _, StackTrace __) {},
    );
  }

  /// True when the persisted session is AAL1 but the account has a verified
  /// factor (so AAL2 is required). This is the cold-start twin of the
  /// step-up check in [signInWithEmail]: without it, killing the app on the
  /// MFA screen and relaunching adopted the half-authenticated session as
  /// fully signed in, bypassing the challenge entirely.
  bool get _sessionNeedsMfaStepUp {
    try {
      final assurance = _repo.assuranceLevel();
      return assurance != null && assurance.needsStepUp;
    } catch (_) {
      return false;
    }
  }

  /// Best-effort FCM device-token upkeep around auth transitions: register
  /// the token for the NEW user on sign-in, revoke it for the OLD user on
  /// sign-out/deletion. Swallows failures - push registration must never
  /// break authentication itself.
  Future<void> _syncDeviceToken({required bool register}) async {
    try {
      if (register) {
        await NotificationService().registerCurrentDevice();
      } else {
        await NotificationService().revokeDeviceToken();
      }
    } catch (_) {
      // Best effort only.
    }
  }

  Future<void> _handleAuthStateChange(AuthState data) async {
    final session = data.session;
    final user = session?.user;

    // Sign-out always clears local state, even mid-MFA-challenge: the old
    // early return below swallowed signedOut events while a challenge was
    // pending, leaving a half-session marked authenticated.
    if (data.event == AuthChangeEvent.signedOut || user == null) {
      if (state.isAuthenticated ||
          state.awaitingEmailConfirmation ||
          state.needsMfaChallenge) {
        state = const WeekendAuthState(isLoading: false);
      }
      return;
    }

    // A primary (aal1) session must never satisfy a pending 2FA step-up.
    if (state.needsMfaChallenge) return;

    // Password-recovery link established a session: route the user to set a
    // new password instead of treating them as fully signed in.
    if (data.event == AuthChangeEvent.passwordRecovery) {
      state = state.copyWith(
        isAuthenticated: true,
        isLoading: false,
        user: _profileFromAuth(user, 'User'),
        session: session!.accessToken,
        emailVerified: user.emailConfirmedAt != null,
        isPasswordRecovery: true,
        clearError: true,
      );
      return;
    }

    final confirmed = user.emailConfirmedAt != null;

    // First time this app instance sees the session: adopt it, then let the
    // router decide between Personal Details and home. A persisted AAL1
    // session for an account with a verified factor must step up to the MFA
    // challenge instead of being adopted as fully authenticated.
    if (!state.isAuthenticated) {
      final needsSetup = await _profileNeedsSetup(user.id);
      final needsStepUp = _sessionNeedsMfaStepUp;
      state = state.copyWith(
        isAuthenticated: !needsStepUp,
        isLoading: false,
        user: _profileFromAuth(user, 'User'),
        session: session!.accessToken,
        emailVerified: confirmed,
        awaitingEmailConfirmation: false,
        clearPendingEmail: true,
        needsProfileSetup: needsSetup,
        needsMfaChallenge: needsStepUp,
        mfaEnabled: needsStepUp ? true : state.mfaEnabled,
        clearError: true,
      );
      if (needsStepUp) return;
      await _applyPendingSignupDetails(user.id);
      await _refreshMfaFlag();
      await _loadLocationPreferences(user.id);
      await _syncDeviceToken(register: true);
      return;
    }

    if (confirmed && !state.emailVerified) {
      state = state.copyWith(emailVerified: true);
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _authSubscription = null;
    super.dispose();
  }

  UserProfile _profileFromAuth(User user, String fallbackName) {
    return UserProfile(
      id: user.id,
      name: user.userMetadata?['full_name'] ?? fallbackName,
      age: user.userMetadata?['age'] as int? ?? 18,
      gender: user.userMetadata?['gender'] as String? ?? 'Prefer not to say',
      photos: const [],
      city: '',
    );
  }

  Future<void> _checkSession() async {
    try {
      final client = _client;

      if (client == null) {
        // Unconfigured mode: no persisted session, so the user starts
        // unauthenticated and proceeds through onboarding → auth.
        state = const WeekendAuthState(
          isLoading: false,
          isAuthenticated: false,
        );
        return;
      }
      final session = client.auth.currentSession;

      final user = client.auth.currentUser;

      if (user != null && session != null) {
        final needsSetup = await _profileNeedsSetup(user.id);
        final needsStepUp = _sessionNeedsMfaStepUp;
        state = WeekendAuthState(
          isAuthenticated: !needsStepUp,
          isLoading: false,
          needsMfaChallenge: needsStepUp,
          mfaEnabled: needsStepUp,

          user: _profileFromAuth(user, 'User'),
          session: session.accessToken,
          emailVerified: user.emailConfirmedAt != null,
          needsProfileSetup: needsSetup,
        );
        if (!needsStepUp) await _syncDeviceToken(register: true);
      } else {
        state = const WeekendAuthState(
          isLoading: false,
          isAuthenticated: false,
        );
      }
    } catch (e) {
      state = WeekendAuthState(
        isLoading: false,
        isAuthenticated: false,
        error: 'Could not restore session. Please sign in again.',
      );
    }
  }

  Future<void> _refreshMfaFlag() async {
    try {
      final enabled = await _repo.isMfaEnabled();
      state = state.copyWith(mfaEnabled: enabled);
    } catch (_) {
      // Best effort; MFA flag stays as-is.
    }
  }

  Future<void> signUpWithEmail(
    String email,
    String password,
    String fullName, {
    DateTime? dateOfBirth,
    String? gender,
    String? relationshipIntent,
  }) async {
    // A fresh attempt always owns the wizard-answer stash from here on.
    _pendingSignupDetails = null;
    _pendingSignupUserId = null;
    final client = _client;
    if (client == null) {
      state = state.copyWith(
        isLoading: false,
        error:
            'Weekend is not connected to a backend. '
            'Build with SUPABASE_URL and SUPABASE_ANON_KEY to enable accounts.',
      );
      return;
    }
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      awaitingEmailConfirmation: false,
      clearPendingEmail: true,
      clearPendingPassword: true,
    );

    try {
      // Wizard answers ride along in the signup metadata so the
      // handle_new_user trigger (migration 015) persists them even if the app
      // is killed before the confirmation link is opened. The goal is safe to
      // include now too: 015 corrected the relationship-intent CHECK typo
      // that used to abort the trigger's profile insert.
      final metadata = <String, String>{'full_name': fullName};
      if (dateOfBirth != null) {
        metadata['date_of_birth'] = _dateOnly(dateOfBirth);
      }
      if (gender != null) metadata['gender'] = gender;
      if (relationshipIntent != null && relationshipIntent.isNotEmpty) {
        metadata['relationship_intent'] = relationshipIntent;
      }
      final response = await client.auth.signUp(
        email: email,
        password: password,
        data: metadata,
        emailRedirectTo: SupabaseConfig.emailRedirectOrNull,
      );

      if (response.user == null) {
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: false,
          error: 'Signup could not be completed. Please try again.',
        );
        return;
      }

      // The wizard's answers are held until a session exists to write them
      // with (immediately below, or after the confirmation link later).
      final pending = <String, String>{
        if (dateOfBirth != null) 'date_of_birth': _dateOnly(dateOfBirth),
        if (gender != null) 'gender': gender,
        if (relationshipIntent != null)
          'relationship_intent': relationshipIntent,
      };
      _pendingSignupDetails = pending.isEmpty ? null : pending;
      _pendingSignupUserId = pending.isEmpty ? null : response.user!.id;

      // The SDK returns a session only when Supabase actually issued one. With
      // email confirmation enabled (mailer_autoconfirm = false) the account is
      // created but no session exists until the user confirms.
      final session = response.session;
      if (session == null) {
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: false,
          needsProfileSetup: false,
          emailVerified: false,
          awaitingEmailConfirmation: true,
          pendingEmail: email,
          // Held in memory only so `completeSignupAndSignIn` can finish the
          // sign-in the moment the user confirms, instead of dumping them back
          // on the sign-in screen to retype the password they just chose.
          pendingPassword: password,
          user: _profileFromAuth(response.user!, fullName),
          clearError: true,
        );
        return;
      }

      final needsSetup = await _profileNeedsSetup(response.user!.id);
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: true,
        needsProfileSetup: needsSetup,
        emailVerified: response.user!.emailConfirmedAt != null,
        awaitingEmailConfirmation: false,
        clearPendingEmail: true,
        clearPendingPassword: true,
        user: _profileFromAuth(response.user!, fullName),
        session: session.accessToken,
        clearError: true,
      );
      if (response.user != null) {
        await _applyPendingSignupDetails(response.user!.id);
      }
      await _refreshMfaFlag();
      await _loadLocationPreferences(response.user!.id);
    } catch (e) {
      // The account was never created — drop any wizard answers so they can
      // not leak into a later sign-in of a different account.
      _pendingSignupDetails = null;
      _pendingSignupUserId = null;
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: false,
        error: _readableAuthError(e),
      );
    }
  }

  /// Re-send the confirmation mail for the pending signup.
  ///
  /// Supabase's built-in mailer is rate limited, so a successful call is not a
  /// delivery guarantee; the returned string is what the UI should tell the
  /// user.
  Future<String> resendConfirmationEmail() async {
    final client = _client;
    final email = state.pendingEmail;
    if (client == null || email == null || email.isEmpty) {
      return 'No pending signup to resend.';
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repo.resendSignupConfirmation(
        email,
        emailRedirectTo: SupabaseConfig.emailRedirectOrNull,
      );
      state = state.copyWith(isLoading: false);
      return 'Confirmation email requested for $email.';
    } catch (e) {
      final message = _readableAuthError(e);
      state = state.copyWith(isLoading: false, error: message);
      return message;
    }
  }

  /// Write wizard answers captured during sign-up to `profiles` once the
  /// user id has a session. Retried on the next session adoption on failure.
  Future<void> _applyPendingSignupDetails(String userId) async {
    final details = _pendingSignupDetails;
    final client = _client;
    if (details == null || details.isEmpty || client == null) return;
    if (_pendingSignupUserId != userId) {
      // The stash belongs to a different account (or a stale attempt): the
      // signup metadata written at signUpWithEmail time is its fallback.
      _pendingSignupDetails = null;
      _pendingSignupUserId = null;
      return;
    }
    try {
      await client.from('profiles').update(details).eq('id', userId);
      _pendingSignupDetails = null;
      _pendingSignupUserId = null;
    } catch (_) {
      // Keep the stash; the next session adoption retries.
    }
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Clear a displayed error (e.g. when the user switches forms).
  void dismissError() {
    if (state.error == null) return;
    state = state.clearError();
  }

  /// Turn SDK errors into user-facing text without leaking credentials.
  String _readableAuthError(Object e) {
    if (e is AuthException) {
      final code = e.code ?? '';
      if (code == 'email_not_confirmed') {
        return 'This email is not confirmed yet. Open the link we emailed you.';
      }
      if (code == 'invalid_credentials') {
        return 'Incorrect email or password.';
      }
      if (code == 'user_already_exists' || code == 'email_exists') {
        return 'An account with this email already exists. Try signing in.';
      }
      if (code == 'over_email_send_rate_limit' ||
          code == 'over_request_rate_limit') {
        return 'Too many emails requested. Please wait a few minutes.';
      }
      if (code == 'email_address_invalid') {
        return 'That email address was rejected. Please use a different one.';
      }
      if (code == 'signup_disabled') {
        return 'New signups are currently disabled.';
      }
      return e.message;
    }
    if (e is AuthRetryableFetchException) {
      return 'Could not reach Weekend. Check your connection and try again.';
    }
    return e.toString().replaceAll('Exception: ', '');
  }

  /// Explains a passkey failure without dumping a raw SDK error at the user.
  ///
  /// The repository already maps GoTrue error codes to safe wording; this is
  /// the last-resort net for anything that escapes it.
  String _readablePasskeyError(Object e, String action) {
    final text = e.toString();
    if (text.contains('passkey_disabled')) {
      return 'Passkeys are not enabled for Weekend yet. '
          'Please sign in with your email and password instead.';
    }
    if (text.contains('404') ||
        text.contains('FunctionsHttpError') ||
        text.contains('not found') ||
        text.contains('not deployed')) {
      return 'Passkey $action is not available right now. '
          'Please sign in with your email and password instead.';
    }
    if (text.contains('401') || text.contains('Unauthorized')) {
      return 'That passkey could not be verified. Please try again.';
    }
    return _readableAuthError(e);
  }

  Future<void> signInWithEmail(String email, String password) async {
    final client = _client;
    if (client == null) {
      state = state.copyWith(
        isLoading: false,
        error:
            'Weekend is not connected to a backend. '
            'Build with SUPABASE_URL and SUPABASE_ANON_KEY to enable accounts.',
      );
      return;
    }
    // Start clean: no stale MFA gate or error from a previous attempt.
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      needsMfaChallenge: false,
      awaitingEmailConfirmation: false,
      clearPendingEmail: true,
      clearPendingPassword: true,
    );

    try {
      final response = await client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.user != null) {
        // Step-up check: AAL1 session with verified factors → 2FA challenge.
        final assurance = _repo.assuranceLevel();
        if (assurance != null && assurance.needsStepUp) {
          state = state.copyWith(
            isLoading: false,
            isAuthenticated: false,
            needsMfaChallenge: true,
            mfaEnabled: true,
            user: _profileFromAuth(response.user!, 'User'),
            session: response.session?.accessToken,
            emailVerified: response.user!.emailConfirmedAt != null,
          );
          return;
        }
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: true,

          user: _profileFromAuth(response.user!, 'User'),
          session: response.session?.accessToken,
          emailVerified: response.user!.emailConfirmedAt != null,
          needsMfaChallenge: false,
          needsProfileSetup: await _profileNeedsSetup(response.user!.id),
          clearError: true,
        );

        await _refreshMfaFlag();
        await _loadLocationPreferences(response.user!.id);
        await _syncDeviceToken(register: true);
      } else {
        state = state.copyWith(isLoading: false, isAuthenticated: false);
      }
    } catch (e) {
      // An account that exists but was never confirmed is not a credential
      // failure: route the user to the confirmation step instead of showing a
      // dead-end error.
      if (e is AuthException && e.code == 'email_not_confirmed') {
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: false,
          needsMfaChallenge: false,
          awaitingEmailConfirmation: true,
          pendingEmail: email,
          clearError: true,
        );
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: false,
        needsMfaChallenge: false,
        error: _readableAuthError(e),
      );
    }
  }

  /// Finish a signup that is waiting on email confirmation.
  ///
  /// The user has just proved they own the mailbox by clicking the link, so
  /// the only thing standing between them and the app is a session. This signs
  /// in with the credentials captured during the wizard rather than sending
  /// them to `/auth` to type the same email and password a second time.
  ///
  /// Returns `true` once a session exists. On failure the state carries a
  /// user-readable [WeekendAuthState.error] and this returns `false` so the
  /// caller can stay put rather than navigating into an unauthenticated screen.
  Future<bool> completeSignupAndSignIn() async {
    final email = state.pendingEmail;
    final password = state.pendingPassword;

    if (email == null || email.isEmpty || password == null) {
      // The in-memory stash is gone (app restart, or the user already signed
      // in). Only a real sign-in can recover from here.
      state = state.copyWith(
        isAuthenticated: false,
        error: 'Please sign in to continue.',
      );
      return false;
    }

    // The password is consumed by this call: drop it from state first so it
    // cannot linger if the sign-in throws.
    state = state.copyWith(clearPendingPassword: true);

    await signInWithEmail(email, password);

    if (state.isAuthenticated) {
      state = state.copyWith(
        awaitingEmailConfirmation: false,
        clearPendingEmail: true,
        clearPendingPassword: true,
      );
      return true;
    }

    // `signInWithEmail` already puts a readable message on the state. If the
    // address is genuinely unconfirmed, keep the confirmation step current so
    // the user can resend instead of being stranded.
    if (!state.awaitingEmailConfirmation) {
      state = state.copyWith(clearPendingEmail: true);
    }
    return false;
  }

  /// Verify the pending MFA challenge after primary sign-in.
  /// Returns true on success (caller navigates to /home).
  Future<bool> verifyMfaChallenge(String code) async {
    final client = _client;
    if (client == null) return false;
    final factors = await _repo.listFactors();
    if (factors.verifiedTotp.isEmpty) {
      state = state.copyWith(error: 'No two-factor method is enrolled.');
      return false;
    }
    final factorId = factors.verifiedTotp.first.id;
    if (attemptLimiter.isLockedOut(factorId)) {
      final until = attemptLimiter.lockedUntil(factorId);
      state = state.copyWith(
        error:
            'Too many attempts. Try again after ${until != null ? '${until.difference(DateTime.now()).inMinutes + 1} min' : 'a few minutes'}.',
      );
      return false;
    }
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _repo.verifyLoginCode(factorId: factorId, code: code);
      attemptLimiter.reset(factorId);
      final user = client.auth.currentUser;
      final session = client.auth.currentSession;
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: true,
        needsMfaChallenge: false,
        mfaEnabled: true,
        user: user != null ? _profileFromAuth(user, 'User') : state.user,
        session: session?.accessToken ?? state.session,
        emailVerified: user?.emailConfirmedAt != null || state.emailVerified,
        needsProfileSetup: user != null
            ? await _profileNeedsSetup(user.id)
            : false,
      );
      if (user != null) await _loadLocationPreferences(user.id);
      await _syncDeviceToken(register: true);
      return true;
    } catch (e) {
      final allowed = attemptLimiter.registerAttempt(factorId);
      final remaining = attemptLimiter.remainingAttempts(factorId);
      state = state.copyWith(
        isLoading: false,
        error: allowed
            ? 'Incorrect or expired code. $remaining attempt(s) left before a short lockout.'
            : 'Too many incorrect attempts. Two-factor verification is locked for 5 minutes.',
      );
      return false;
    }
  }

  Future<void> signInAnonymously() async {
    final client = _client;
    if (client == null) {
      state = state.copyWith(
        isLoading: false,
        error:
            'Weekend is not connected to a backend. '
            'Build with SUPABASE_URL and SUPABASE_ANON_KEY to enable accounts.',
      );
      return;
    }
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await client.auth.signInAnonymously();

      if (response.user != null) {
        final needsSetup = await _profileNeedsSetup(response.user!.id);
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: true,

          user: _profileFromAuth(response.user!, 'User'),
          session: response.session?.accessToken,
          emailVerified: true,
          needsProfileSetup: needsSetup,
        );
      } else {
        state = state.copyWith(isLoading: false, isAuthenticated: false);
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: false,
        error: e.toString(),
      );
    }
  }

  /// Register a passkey for the signed-in user (Settings -> Passkeys).
  ///
  /// Supabase only allows passkey registration for an existing, confirmed,
  /// non-anonymous account, so this runs after sign-in and is deliberately NOT
  /// part of sign-up.
  Future<bool> registerPasskey({String? friendlyName}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await _repo.registerPasskey(friendlyName: friendlyName);
      if (result.success) {
        state = state.copyWith(isLoading: false);
        return true;
      }
      state = state.copyWith(
        isLoading: false,
        error: result.error ?? 'Passkey registration failed.',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _readablePasskeyError(e, 'registration'),
      );
      return false;
    }
  }

  /// Sign in with a passkey (discoverable credential, no email required).
  ///
  /// On success the user goes STRAIGHT to the app - never back to sign-in.
  Future<void> signInWithPasskey() async {
    final client = _client;
    if (client == null) {
      state = state.copyWith(
        isLoading: false,
        error:
            'Weekend is not connected to a backend. '
            'Build with SUPABASE_URL and SUPABASE_ANON_KEY to enable accounts.',
      );
      return;
    }
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      needsMfaChallenge: false,
    );

    try {
      final result = await _repo.signInWithPasskey();

      if (result.success) {
        // verifyAuthentication persists the session and fires the SDK's
        // signedIn event, so read the user from the client rather than
        // assuming anything. A success flag with no user/session is NOT a
        // sign-in: reporting isAuthenticated here retained the previous
        // user via copyWith and let a stale identity ride along.
        final user = client.auth.currentUser;
        if (user == null || result.session == null) {
          state = state.copyWith(
            isLoading: false,
            isAuthenticated: false,
            needsMfaChallenge: false,
            error:
                'Passkey sign-in did not establish a session. '
                'Please try again.',
          );
          return;
        }
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: true,
          user: _profileFromAuth(user, 'User'),
          session: result.session?.accessToken,
          emailVerified: user.emailConfirmedAt != null,
          needsMfaChallenge: false,
          needsProfileSetup: await _profileNeedsSetup(user.id),
          clearError: true,
        );
        await _loadLocationPreferences(user.id);
        await _syncDeviceToken(register: true);
        return;
      }

      state = state.copyWith(
        isLoading: false,
        isAuthenticated: false,
        needsMfaChallenge: false,
        error: result.error ?? 'Passkey sign-in failed.',
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: false,
        needsMfaChallenge: false,
        error: _readablePasskeyError(e, 'sign-in'),
      );
    }
  }

  Future<void> signOut() async {
    final client = _client;

    // Revoke this device's push registration while the session is still
    // alive (RLS delete is owner-scoped); otherwise the next person to sign
    // in on this phone inherits the previous account's notifications.
    await _syncDeviceToken(register: false);
    if (client != null) {
      try {
        await client.auth.signOut();
      } catch (e) {
        // ignore - best effort
      }
    }
    state = const WeekendAuthState(isAuthenticated: false, isLoading: false);
  }

  /// Sign out on all devices (revoke every session server-side).
  Future<void> signOutAllDevices() async {
    await _syncDeviceToken(register: false);
    try {
      await _repo.signOutAllDevices();
    } catch (_) {
      // Best effort; still clear local state below.
    }
    state = const WeekendAuthState(isAuthenticated: false, isLoading: false);
  }

  /// Request a password-reset email. Returns after the provider accepts the
  /// request; the caller should always show a neutral confirmation that does
  /// not reveal whether an account exists.
  Future<void> requestPasswordReset(String email) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repo.resetPassword(
        email,
        emailRedirectTo: SupabaseConfig.emailRedirectOrNull,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _readableAuthError(e));
      rethrow;
    }
    state = state.copyWith(isLoading: false, clearError: true);
  }

  Future<void> resetPassword(String email) async {
    try {
      await requestPasswordReset(email);
    } catch (_) {
      // Preserve the legacy void contract; state.error already populated.
    }
  }

  Future<void> updatePassword(String newPassword) async {
    try {
      await _repo.updatePassword(newPassword);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      rethrow;
    }
  }

  /// Delete the current account via the server-side `account-deletion`
  /// function, then clear local auth state. Returns `true` when deleted.
  ///
  /// [password] is required: the edge function performs a real credential check
  /// and returns 401 without it. See [AuthRepository.deleteAccount] for why a
  /// session token alone is not accepted for an irreversible action.
  Future<bool> deleteAccount({
    required String password,
    String reason = 'user_request',
  }) async {
    lastDeletionReference = null;
    lastDeletionStatus = null;
    lastDeletionMessage = null;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final result = await _repo.deleteAccountWithResult(
        password: password,
        reason: reason,
      );
      lastDeletionReference = result.reference;
      lastDeletionStatus = result.status;
      lastDeletionMessage = result.message;
      if (!result.success) {
        state = state.copyWith(
          isLoading: false,
          error: _deletionFailureMessage(result),
        );
        return false;
      }
      // The account is gone server-side. Clear every local trace before
      // dropping to the unauthenticated state:
      //   1. this device's push row (best effort; the backend cascade also
      //      removes device_tokens with the auth user),
      //   2. the local Supabase session (tokens must not survive to be
      //      replayed against a future account on this device),
      //   3. all secure-storage entries (session token, biometric flags,
      //      device/encryption ids),
      //   4. in-memory and on-disk cached profile images.
      await _syncDeviceToken(register: false);
      try {
        await _client?.auth.signOut();
      } catch (_) {
        // The server-side identity is already gone; a local sign-out failure
        // here must not resurrect a "successful deletion" into a failure.
      }
      try {
        await SecureStorageService.clearAll();
      } catch (_) {
        // Best effort: secure storage can be unavailable on some devices.
      }
      try {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
      } catch (_) {
        // PaintingBinding is always present in the app; defensive only.
      }
      try {
        await DefaultCacheManager().emptyCache();
      } catch (_) {
        // Disk image cache is best-effort; signed URLs expire regardless.
      }
      state = const WeekendAuthState(isAuthenticated: false, isLoading: false);
      return true;
    } on AccountDeletionException catch (e) {
      lastDeletionReference = e.reference;
      lastDeletionStatus = e.status;
      lastDeletionMessage = e.message;
      state = state.copyWith(isLoading: false, error: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  /// User-facing failure text for a deletion that did not complete. Includes
  /// the lifecycle reference/status when the backend supplied them so the
  /// user (and support) can identify the exact request.
  String _deletionFailureMessage(AccountDeletionResult result) {
    final buffer = StringBuffer(
      result.message ?? 'Account deletion did not complete. Please try again.',
    );
    final details = <String>[
      if (result.status != null) 'Status: ${result.status}',
      if (result.reference != null) 'Reference: ${result.reference}',
    ];
    if (details.isNotEmpty) {
      buffer.write(' (${details.join(' · ')})');
    }
    return buffer.toString();
  }

  /// Cancel a pending MFA challenge (back to the sign-in screen).
  Future<void> cancelMfaChallenge() async {
    final client = _client;
    await _syncDeviceToken(register: false);
    try {
      client?.auth.signOut();
    } catch (_) {}
    state = const WeekendAuthState(isAuthenticated: false, isLoading: false);
  }

  Future<void> _loadLocationPreferences(String userId) async {
    final client = _client;

    if (client == null) return;

    try {
      final data = await client
          .from('user_settings')
          .select('max_distance_km, show_me_in_search')
          .eq('user_id', userId)
          .maybeSingle();

      if (data != null) {
        state = state.copyWith(
          user: state.user!.copyWith(
            distanceKm: data['max_distance_km'] as int? ?? 25,
          ),
        );
      }
    } catch (e) {
      // ignore
    }
  }

  /// True when the authenticated user's profile still needs Personal Details.
  ///
  /// A missing profile row (trigger not yet applied), an empty display name,
  /// or an empty city all count as incomplete. A failed lookup is treated as
  /// incomplete rather than silently letting an un-onboarded user into home.
  /// Anonymous guest sessions skip onboarding entirely.
  Future<bool> _profileNeedsSetup(String userId) async {
    final client = _client;
    if (client == null) return false;
    final user = client.auth.currentUser;
    if (user != null && user.isAnonymous) return false;
    try {
      final row = await client
          .from('profiles')
          .select('id, display_name, city')
          .eq('id', userId)
          .maybeSingle();
      if (row == null) return true;
      final name = (row['display_name'] as String?)?.trim() ?? '';
      final city = (row['city'] as String?)?.trim() ?? '';
      return name.isEmpty || city.isEmpty;
    } catch (_) {
      return true;
    }
  }

  /// Re-check profile completeness (called after Personal Details is saved).
  Future<void> refreshProfileSetup() async {
    final client = _client;
    final userId = client?.auth.currentUser?.id;
    if (userId == null) return;
    final needsSetup = await _profileNeedsSetup(userId);
    state = state.copyWith(needsProfileSetup: needsSetup);
  }
}
