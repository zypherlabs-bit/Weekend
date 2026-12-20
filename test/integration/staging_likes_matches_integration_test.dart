// Staging-only likes & matching integration tests. See staging_harness.dart.
// Tests run in declaration order; the match created in LIKES-02 is reused.

import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/repositories/match_repository.dart';

import 'staging_harness.dart';

String? _matchId;

void main() {
  setUpAll(() async {
    await initStagingBackend();
    if (stagingSkipReason() != null) return;
    // Runtime ids are only captured when an account signs in; LIKES-01
    // needs B's id before B's own test runs, so learn it up front.
    await signInAs('B');
    await signOutCurrent();

    // LIKES-02 is stateful across runs: a match left over from an earlier
    // run consumes the one-sided like into a match, so B no longer sees it
    // in received-likes (this was previously reported as a test-design
    // failure). Reset the A/B pair first: unmatch clears both like rows and
    // passes withdraw any remaining one-sided like.
    final repo = MatchRepository();
    await signInAs('A');
    final aMatches = await repo.fetchMatches(currentUserId);
    for (final match in aMatches.where(
      (m) => m.user.id == StagingRuntime.id('B'),
    )) {
      await repo.unmatchMatch(match.id);
    }
    await repo.recordPass(currentUserId, StagingRuntime.id('B'));
    await signOutCurrent();

    await signInAs('B');
    await repo.recordPass(currentUserId, StagingRuntime.id('A'));
    await signOutCurrent();
  });

  stagingTest('LIKES-01 A likes B and the like is recorded', () async {
    await signInAs('A');
    final outcome = await MatchRepository().recordLike(
      currentUserId,
      StagingRuntime.id('B'),
    );
    expect(outcome, isNot(LikeOutcome.failed));
    evidence('Likes & matching', 'LIKES-01', 'A->B outcome=$outcome');
  });

  stagingTest('LIKES-02 B sees the incoming like from A', () async {
    await signInAs('B');
    final received = await MatchRepository().fetchReceivedLikes();
    expect(
      received.map((like) => like.profile.id),
      contains(StagingRuntime.id('A')),
    );
    evidence('Likes & matching', 'LIKES-02', 'B sees inbound like from A');
  });

  stagingTest('LIKES-03 mutual like creates a match visible to both', () async {
    await signInAs('B');
    final outcome = await MatchRepository().recordLike(
      currentUserId,
      StagingRuntime.id('A'),
    );
    expect(outcome, equals(LikeOutcome.matched));

    final bMatches = await MatchRepository().fetchMatches(currentUserId);
    final bMatch = bMatches.firstWhere(
      (m) => m.user.id == StagingRuntime.id('A'),
    );
    _matchId = bMatch.id;
    expect(_matchId, isNotNull);
    expect(bMatch.conversationId, isNotEmpty);

    await signOutCurrent();
    await signInAs('A');
    final aMatches = await MatchRepository().fetchMatches(currentUserId);
    expect(aMatches.map((m) => m.id), contains(_matchId));
    evidence(
      'Likes & matching',
      'LIKES-03',
      'matchId=$_matchId visible to both',
    );
  });

  stagingTest('LIKES-04 duplicate like is absorbed, not duplicated', () async {
    await signInAs('A');
    final outcome = await MatchRepository().recordLike(
      currentUserId,
      StagingRuntime.id('B'),
    );
    expect(outcome, isNot(LikeOutcome.failed));
    final matches = await MatchRepository().fetchMatches(currentUserId);
    expect(
      matches.where((m) => m.user.id == StagingRuntime.id('B')).length,
      equals(1),
    );
    evidence(
      'Likes & matching',
      'LIKES-04',
      'duplicate like did not multiply match',
    );
  });

  stagingTest('LIKES-05 unmatch removes the match for both parties', () async {
    expect(_matchId, isNotNull);
    await signInAs('A');
    expect(await MatchRepository().unmatchMatch(_matchId!), isTrue);
    final aMatches = await MatchRepository().fetchMatches(currentUserId);
    expect(aMatches.map((m) => m.id), isNot(contains(_matchId)));

    await signOutCurrent();
    await signInAs('B');
    final bMatches = await MatchRepository().fetchMatches(currentUserId);
    expect(bMatches.map((m) => m.id), isNot(contains(_matchId)));
    evidence(
      'Likes & matching',
      'LIKES-05',
      'unmatch removed match for A and B',
    );
  });
}
