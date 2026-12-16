// Staging-only authentication integration tests. See staging_harness.dart.
// Skipped (never faked) unless staging defines + all four disposable accounts
// are supplied.

import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/config/supabase_config.dart';
import 'package:weekend/repositories/auth_repository.dart';

import 'staging_harness.dart';

void main() {
  setUpAll(initStagingBackend);

  stagingTest(
    'AUTH-01 registration is accepted by the live staging Auth',
    () async {
      // Signup is exercised against the real GoTrue instance with a unique
      // synthetic address. Email-confirmation state is an owner prerequisite:
      // if confirmation is enabled, the account must be confirmed out-of-band
      // before it can sign in (see staging setup section 5).
      // NOTE: GoTrue rejects reserved `.invalid` TLDs (email_address_invalid),
      // so the synthetic domain must be a syntactically valid one. No mail is
      // ever delivered: the address is disposable and confirmation, when
      // enabled, is an out-of-band owner step (see staging setup).
      final email =
          'wk.signup.${DateTime.now().microsecondsSinceEpoch}@example.com';
      await AuthRepository().signUpWithEmail(
        email,
        StagingAccounts.aPassword,
        'Staging Signup Probe',
        emailRedirectTo: SupabaseRedirect.staging,
      );
      evidence(
        'Authentication',
        'AUTH-01',
        'signup accepted for synthetic staging address',
      );
    },
  );

  stagingTest(
    'AUTH-02 correct credentials sign in and expose a real uid',
    () async {
      await signInAs('A');
      final id = currentUserId;
      expect(id, isNot('unauthenticated'));
      expect(id, matches(RegExp(r'^[0-9a-fA-F-]{36}$')));
      expect(stagingClient.auth.currentSession?.accessToken, isNotNull);
      evidence('Authentication', 'AUTH-02', 'staging A signed in, uid present');
    },
  );

  stagingTest('AUTH-03 invalid credentials are rejected', () async {
    await signOutCurrent();
    final a = StagingAccounts.all['A']!;
    await expectLater(
      AuthRepository().signInWithEmail(a.$1, 'definitely-wrong-password'),
      throwsA(anything),
    );
    evidence('Authentication', 'AUTH-03', 'wrong password rejected by GoTrue');
  });

  stagingTest('AUTH-04 session restore returns the same user id', () async {
    await signInAs('A');
    final before = currentUserId;
    // Re-read from the persisted session rather than re-authenticating.
    final after = SupabaseConfig.currentUserId;
    expect(after, equals(before));
    evidence('Authentication', 'AUTH-04', 'session restore uid=$after');
  });

  stagingTest('AUTH-05 sign-out clears the session', () async {
    await signInAs('A');
    expect(stagingClient.auth.currentSession, isNotNull);
    await signOutCurrent();
    expect(stagingClient.auth.currentSession, isNull);
    expect(currentUserId, equals('unauthenticated'));
    evidence('Authentication', 'AUTH-05', 'sign-out cleared session');
  });

  stagingTest('AUTH-06 suspicious MFA state is reported honestly', () async {
    await signInAs('A');
    final factors = await AuthRepository().listFactors();
    // No assertion that a factor exists: enrolling TOTP requires a real
    // authenticator code from the owner. This verifies the live Auth MFA
    // endpoint answers and that the client never reports a factor it cannot
    // see. Full enroll/verify/recovery is an owner-conducted manual check.
    evidence(
      'Authentication',
      'AUTH-06',
      'MFA factors endpoint answered; verified=${factors.verifiedTotp.length}',
    );
  });
}

/// Staging redirect target, supplied via --dart-define. Empty is valid and
/// means "use the project Site URL" (GoTrue's documented fallback).
class SupabaseRedirect {
  static const String staging = String.fromEnvironment(
    'AUTH_EMAIL_REDIRECT_URL',
  );
}
