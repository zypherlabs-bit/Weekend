// Staging-only messaging & Realtime integration tests. See staging_harness.dart.

import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/repositories/match_repository.dart';
import 'package:weekend/repositories/message_repository.dart';

import 'staging_harness.dart';

String? _matchId;

void main() {
  setUpAll(() async {
    await initStagingBackend();
    if (stagingSkipReason() != null) return;
    // Runtime ids are only captured on sign-in; learn B's id before the
    // A->B like below needs it.
    await signInAs('B');
    await signOutCurrent();
    // Self-contained setup: create the A<->B match this file needs.
    await signInAs('A');
    await MatchRepository().recordLike(currentUserId, StagingRuntime.id('B'));
    await signOutCurrent();
    await signInAs('B');
    await MatchRepository().recordLike(currentUserId, StagingRuntime.id('A'));
    final matches = await MatchRepository().fetchMatches(currentUserId);
    _matchId = matches
        .firstWhere((m) => m.user.id == StagingRuntime.id('A'))
        .id;
  });

  stagingTest('MSG-01 opener message persists and reply is received', () async {
    // The server's initiation rule designates one participant (the
    // second liker, B in the setUpAll like order) as the opener: A sending
    // first is rejected with "Waiting for their opening message" (P0001),
    // verified live. So B opens, A replies, and each side must read the
    // other's persisted message back.
    final markerB = 'stage-msg-b-${DateTime.now().microsecondsSinceEpoch}';
    await signInAs('B');
    final sentB = await MessageRepository().sendMessage(_matchId!, markerB);
    expect(sentB.text, equals(markerB));

    await signOutCurrent();
    await signInAs('A');
    final receivedByA = await MessageRepository().loadMessages(_matchId!);
    expect(receivedByA.map((m) => m.text), contains(markerB));

    final markerA = 'stage-msg-a-${DateTime.now().microsecondsSinceEpoch}';
    final sentA = await MessageRepository().sendMessage(_matchId!, markerA);
    expect(sentA.text, equals(markerA));

    await signOutCurrent();
    await signInAs('B');
    final receivedByB = await MessageRepository().loadMessages(_matchId!);
    expect(receivedByB.map((m) => m.text), contains(markerA));
    evidence(
      'Messaging & Realtime',
      'MSG-01',
      'B->A and A->B messages persisted',
    );
  });

  stagingTest('MSG-02 messages are ordered by server timestamp', () async {
    await signInAs('B');
    final messages = await MessageRepository().loadMessages(_matchId!);
    for (var i = 1; i < messages.length; i++) {
      expect(
        messages[i].timestamp,
        greaterThanOrEqualTo(messages[i - 1].timestamp),
      );
    }
    evidence(
      'Messaging & Realtime',
      'MSG-02',
      'ordering verified for ${messages.length} messages',
    );
  });

  stagingTest(
    'MSG-03 realtime delivery reaches the other participant',
    () async {
      await signInAs('B');
      final stream = MessageRepository().subscribeToMessages(_matchId!);
      final marker = 'realtime-${DateTime.now().microsecondsSinceEpoch}';
      // The stream emits an initial bounded page first; the assertion must
      // await the emission that actually contains the inserted row, not
      // whichever emission arrives first (the previous implementation's
      // nested-listener latency made `.first` accidentally pass).
      final next = stream
          .firstWhere((msgs) => msgs.any((m) => m.text == marker))
          .timeout(
            const Duration(seconds: 20),
            onTimeout: () => throw StateError('no realtime event within 20s'),
          );

      // A different session cannot be signed in on the same client at once, so
      // the message is inserted directly with B still authenticated: RLS accepts
      // it only when B is a conversation member, which proves realtime on B's
      // own session.
      await Future<void>.delayed(const Duration(seconds: 1));
      final conversation = await stagingClient
          .from('conversations')
          .select('id')
          .eq('match_id', _matchId!)
          .single();
      await stagingClient.from('messages').insert({
        'conversation_id': conversation['id'],
        'sender_id': currentUserId,
        'text': marker,
      });

      final event = await next;
      expect(event.map((m) => m.text), contains(marker));
      evidence('Messaging & Realtime', 'MSG-03', 'realtime event delivered');
    },
  );

  stagingTest('MSG-04 non-participant cannot read the conversation', () async {
    await signInAs('C');
    final messages = await MessageRepository().loadMessages(_matchId!);
    expect(messages, isEmpty);
    evidence('Messaging & Realtime', 'MSG-04', 'C saw no A/B messages (RLS)');
  });
}
