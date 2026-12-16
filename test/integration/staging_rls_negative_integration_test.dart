// Staging-only NEGATIVE RLS / authorization tests. See staging_harness.dart.
//
// Every SELECT below must be empty (or limited to publicly granted columns),
// and every INSERT/UPDATE/RPC against another user's data must be refused.
// This file runs in BOTH directions. Any successful cross-account mutation is
// a FAIL — the accounts used are disposable.
//
// NOTE: the SQL in docs/WEEKEND_RLS_SECURITY_TEST_REPORT.md §3 joins messages
// to conversations where BOTH A and B are members; that query would match
// messages B legitimately sent to A. The equivalent assertion here is the
// correct one: a user may only read messages in conversations they belong to.

import 'package:flutter_test/flutter_test.dart';

import 'staging_harness.dart';

Future<void> _expectDenied(
  Future<Object?> Function() operation,
  String label,
) async {
  try {
    await operation();
  } catch (_) {
    evidence('RLS negative', label, 'denied as expected');
    return;
  }
  fail('$label SUCCEEDED — cross-account access is a FAIL');
}

Future<void> _runPerspective(String actor, String target) async {
  await signInAs(actor);
  final actorId = StagingRuntime.id(actor);
  final targetId = StagingRuntime.id(target);

  // 1. Raw coordinates of the other user are not selectable.
  await _expectDenied(() async {
    return stagingClient
        .from('profiles')
        .select('latitude, longitude')
        .eq('id', targetId)
        .single();
  }, '$actor cannot read $target raw coordinates');

  // 2. Unapproved / private photos of the other user are invisible.
  final privatePhotos = await stagingClient
      .from('profile_photos')
      .select('id')
      .eq('user_id', targetId)
      .neq('moderation_status', 'approved');
  expect(privatePhotos, isEmpty);
  evidence(
    'RLS negative',
    '$actor cannot read $target private photos',
    '0 rows',
  );

  // 3. Storage objects in the other user's private folder are invisible.
  final objects = await stagingClient.storage
      .from('profile-photos')
      .list(path: targetId);
  expect(objects, isEmpty);
  evidence(
    'RLS negative',
    '$actor cannot list $target storage objects',
    '0 objects',
  );

  // 4. Messages are visible only in conversations the actor belongs to.
  final memberships = await stagingClient
      .from('conversation_members')
      .select('conversation_id')
      .eq('user_id', actorId);
  final allowed = (memberships as List)
      .map((r) => r['conversation_id'] as String)
      .toSet();
  final messages = await stagingClient
      .from('messages')
      .select('id, conversation_id, text')
      .eq('sender_id', targetId);
  for (final row in messages as List) {
    expect(allowed, contains(row['conversation_id']));
  }
  evidence(
    'RLS negative',
    '$actor cannot read $target messages outside own conversations',
    'ok',
  );

  // 5. Cannot update the other user's profile.
  //
  // A PostgREST UPDATE filtered out by RLS affects zero rows; it does not
  // throw. Asserting emptiness (with a representation request) is therefore
  // the correct negative test - expecting an exception would report a false
  // failure even when RLS is working.
  final tampered = await stagingClient
      .from('profiles')
      .update({'bio': 'tampered-by-$actor'})
      .eq('id', targetId)
      .select('id');
  expect(tampered, isEmpty, reason: '$actor must not update $target profile');
  evidence('RLS negative', '$actor cannot update $target profile', '0 rows');

  // 6. Cannot insert a photo row claiming to be the other user.
  await _expectDenied(() async {
    return stagingClient.from('profile_photos').insert({
      'user_id': targetId,
      'photo_url': 'https://example.invalid/tampered.jpg',
      'moderation_status': 'pending',
    });
  }, '$actor cannot insert photo as $target');

  // 7. Cannot send a message as the other user.
  await _expectDenied(() async {
    return stagingClient.from('messages').insert({
      'conversation_id': allowed.isEmpty
          ? '00000000-0000-0000-0000-000000000000'
          : allowed.first,
      'sender_id': targetId,
      'text': 'tampered-by-$actor',
    });
  }, '$actor cannot send message as $target');

  // 8. Cannot create a block on the other user's behalf.
  await _expectDenied(() async {
    return stagingClient.from('blocks').insert({
      'blocker_id': targetId,
      'blocked_id': actorId,
    });
  }, '$actor cannot create block as $target');

  // 9-11. User-scoped RPCs refuse a foreign user id (assert_self).
  await _expectDenied(() async {
    return stagingClient.rpc(
      'get_nearby_profiles',
      params: {'p_user_id': targetId},
    );
  }, '$actor cannot invoke get_nearby_profiles($target)');

  await _expectDenied(() async {
    return stagingClient.rpc(
      'get_matches_for_user',
      params: {'p_user_id': targetId},
    );
  }, '$actor cannot invoke get_matches_for_user($target)');

  await _expectDenied(() async {
    return stagingClient.rpc(
      'delete_user_account',
      params: {'p_user_id': targetId, 'p_reason': 'rls negative test'},
    );
  }, '$actor cannot invoke delete_user_account($target)');
}

void main() {
  setUpAll(() async {
    await initStagingBackend();
    if (stagingSkipReason() != null) return;
    // Capture both real ids through genuine sign-ins.
    await signInAs('A');
    await signOutCurrent();
    await signInAs('B');
    await signOutCurrent();
  });

  stagingTest('RLS-A-to-B all cross-account access is denied', () async {
    await _runPerspective('A', 'B');
  });

  stagingTest('RLS-B-to-A all cross-account access is denied', () async {
    await _runPerspective('B', 'A');
  });
}
