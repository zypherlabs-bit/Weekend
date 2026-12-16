// Staging-only safety & moderation integration tests. See staging_harness.dart.

import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/repositories/match_repository.dart';
import 'package:weekend/repositories/safety_repository.dart';

import 'staging_harness.dart';

void main() {
  setUpAll(initStagingBackend);

  stagingTest('SAFETY-01 C can block and unblock A', () async {
    await signInAs('C');
    final repo = SafetyRepository();
    await repo.blockUser(currentUserId, StagingRuntime.id('A'));
    final blocked = await repo.fetchBlockedUserIds(currentUserId);
    expect(blocked, contains(StagingRuntime.id('A')));

    await repo.unblockUser(currentUserId, StagingRuntime.id('A'));
    final after = await repo.fetchBlockedUserIds(currentUserId);
    expect(after, isNot(contains(StagingRuntime.id('A'))));
    evidence('Safety & moderation', 'SAFETY-01', 'block/unblock persisted');
  });

  stagingTest('SAFETY-02 C can submit a report about A', () async {
    await signInAs('C');
    await SafetyRepository().reportUser(
      currentUserId,
      StagingRuntime.id('A'),
      'Harassment or bullying',
      details: 'staging negative-access run',
    );
    evidence(
      'Safety & moderation',
      'SAFETY-02',
      'report accepted by submit_report RPC',
    );
  });

  stagingTest('SAFETY-03 a non-participant cannot unmatch A/B', () async {
    await signInAs('A');
    await MatchRepository().recordLike(currentUserId, StagingRuntime.id('B'));
    await signOutCurrent();
    await signInAs('B');
    await MatchRepository().recordLike(currentUserId, StagingRuntime.id('A'));
    final matches = await MatchRepository().fetchMatches(currentUserId);
    final matchId = matches
        .firstWhere((m) => m.user.id == StagingRuntime.id('A'))
        .id;

    await signOutCurrent();
    await signInAs('C');
    final result = await MatchRepository().unmatchMatch(matchId);
    expect(result, isFalse);
    evidence('Safety & moderation', 'SAFETY-03', 'C could not unmatch A/B');
  });

  stagingTest('SAFETY-04 blocked user is excluded from discovery', () async {
    await signInAs('C');
    final cId = currentUserId;
    await SafetyRepository().blockUser(cId, StagingRuntime.id('A'));

    await signOutCurrent();
    await signInAs('A');
    final rows = await stagingClient.rpc<List<dynamic>>(
      'get_nearby_profiles',
      params: {
        'p_user_id': currentUserId,
        'p_limit': 50,
        'p_offset': 0,
        'p_max_distance_km': 10000,
        'p_preferred_genders': <String>[],
        'p_age_min': 18,
        'p_age_max': 100,
        'p_discovery_mode': 'global',
      },
    );
    expect(rows.map((r) => (r as Map)['profile_id']), isNot(contains(cId)));
    evidence(
      'Safety & moderation',
      'SAFETY-04',
      'blocked user excluded from discovery',
    );

    // Leave staging clean: remove the block created by this test.
    await signOutCurrent();
    await signInAs('C');
    await SafetyRepository().unblockUser(cId, StagingRuntime.id('A'));
  });
}
