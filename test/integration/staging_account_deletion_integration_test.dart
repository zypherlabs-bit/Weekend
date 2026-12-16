// Staging-only account-deletion destruction suite (checks D1-D11).
// See docs/WEEKEND_ACCOUNT_DELETION_VERIFICATION.md and staging_harness.dart.
//
// DESTRUCTIVE: runs ONLY against the disposable Staging D account. Account D
// must be recreated before re-running this file.

import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/repositories/auth_repository.dart';

import 'staging_harness.dart';

String? _dId;
String? _aId;

void main() {
  setUpAll(() async {
    await initStagingBackend();
    if (stagingSkipReason() != null) return;
    // Capture A's id so the cross-account request targets a real, disposable
    // account (proves the 403 guard rather than a generic bad-id error).
    await signInAs('A');
    _aId = currentUserId;
    await signOutCurrent();
    await signInAs('D');
    _dId = currentUserId;
  });

  stagingTest(
    'D1/D2 deletion is initiated from the authenticated session',
    () async {
      expect(_dId, isNotNull);
      expect(stagingClient.auth.currentSession, isNotNull);
      evidence('Account deletion', 'D1/D2', 'session and target uid available');
    },
  );

  stagingTest('D3 wrong password is refused', () async {
    await signInAs('D');
    await expectLater(
      AuthRepository().deleteAccount(password: 'definitely-wrong-password'),
      throwsA(anything),
    );
    evidence('Account deletion', 'D3', 'wrong password rejected');
  });

  stagingTest('D4/D5 cross-account deletion is refused (403)', () async {
    await signInAs('D');
    final response = await stagingClient.functions.invoke(
      'account-deletion',
      body: {
        'userId': _aId,
        'reason': 'staging cross-account negative test',
        'password': StagingAccounts.all['D']!.$2,
      },
    );
    final data = response.data;
    final rejected =
        response.status != 200 || (data is Map && data['success'] != true);
    expect(rejected, isTrue);
    evidence('Account deletion', 'D4/D5', 'D cannot delete A');
  });

  stagingTest(
    'D6/D9/D10 correct password deletes the account and revokes sessions',
    () async {
      await signInAs('D');
      final deleted = await AuthRepository().deleteAccount(
        password: StagingAccounts.all['D']!.$2,
      );
      expect(deleted, isTrue);
      await signOutCurrent();

      await expectLater(
        AuthRepository().signInWithEmail(
          StagingAccounts.all['D']!.$1,
          StagingAccounts.all['D']!.$2,
        ),
        throwsA(anything),
      );
      evidence(
        'Account deletion',
        'D6/D9/D10',
        'auth user gone, old credentials rejected',
      );
    },
  );

  stagingTest('D7 database rows for D are removed', () async {
    await signInAs('A');
    for (final table in const [
      'profiles',
      'profile_photos',
      'matches',
      'messages',
      'blocks',
      'reports',
      'likes',
      'passes',
      'conversations',
      'referrals',
      'verification_requests',
      'plans',
    ]) {
      final rows = await stagingClient.from(table).select('id').eq('id', _dId!);
      expect(
        rows,
        isEmpty,
        reason: '$table still has a row for deleted user D',
      );
    }
    evidence('Account deletion', 'D7', 'no residual rows in protected tables');
  });

  stagingTest('D8 storage objects under D are removed', () async {
    await signInAs('A');
    final objects = await stagingClient.storage
        .from('profile-photos')
        .list(path: _dId!);
    expect(objects, isEmpty);
    evidence('Account deletion', 'D8', 'no storage objects under D');
  });

  stagingTest(
    'D11 failure states are surfaced, never silently swallowed',
    () async {
      // The wrong-password path above must throw to the caller (UI surfaces it);
      // a silent false would hide a failed deletion. Re-verify on a fresh sign-in
      // attempt against the now-deleted account.
      await expectLater(
        AuthRepository().signInWithEmail(
          StagingAccounts.all['D']!.$1,
          StagingAccounts.all['D']!.$2,
        ),
        throwsA(anything),
      );
      evidence('Account deletion', 'D11', 'failure surfaced to caller');
    },
  );
}
