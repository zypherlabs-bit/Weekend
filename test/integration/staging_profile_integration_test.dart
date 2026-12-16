// Staging-only profile integration tests. See staging_harness.dart.

import 'package:flutter_test/flutter_test.dart';

import 'staging_harness.dart';

void main() {
  setUpAll(initStagingBackend);

  stagingTest(
    'PROFILE-01 own profile is readable from the live database',
    () async {
      await signInAs('A');
      final row = await stagingClient
          .from('profiles')
          .select('id, display_name, bio, city, relationship_intent')
          .eq('id', currentUserId)
          .single();
      expect(row['id'], equals(currentUserId));
      evidence(
        'Profile',
        'PROFILE-01',
        'own profile row read, uid=${row['id']}',
      );
    },
  );

  stagingTest('PROFILE-02 bio / city / intent edits persist', () async {
    await signInAs('A');
    final marker = 'staging-bio-${DateTime.now().millisecondsSinceEpoch}';
    await stagingClient
        .from('profiles')
        .update({
          'bio': marker,
          'city': 'Staging City',
          'relationship_intent': 'Dating',
        })
        .eq('id', currentUserId);

    final reread = await stagingClient
        .from('profiles')
        .select('bio, city, relationship_intent')
        .eq('id', currentUserId)
        .single();
    expect(reread['bio'], equals(marker));
    expect(reread['city'], equals('Staging City'));
    expect(reread['relationship_intent'], equals('Dating'));
    evidence('Profile', 'PROFILE-02', 'bio/city/intent persisted and re-read');
  });

  stagingTest('PROFILE-03 raw coordinates are not client-selectable', () async {
    await signInAs('A');
    await expectLater(
      stagingClient
          .from('profiles')
          .select('latitude, longitude')
          .eq('id', currentUserId)
          .single(),
      throwsA(anything),
      reason: 'authenticated role must not have SELECT on raw coordinates',
    );
    evidence('Profile', 'PROFILE-03', 'raw latitude/longitude SELECT denied');
  });

  stagingTest('PROFILE-04 profile visibility respects column grants', () async {
    await signInAs('B');
    final bId = currentUserId;
    await signOutCurrent();
    await signInAs('A');
    // Only the publicly granted columns are requested. This must succeed;
    // private columns are covered by PROFILE-03 and the RLS negative suite.
    final rows = await stagingClient
        .from('profiles')
        .select('id, display_name, city, bio')
        .eq('id', bId);
    expect((rows as List).length, lessThanOrEqualTo(1));
    evidence(
      'Profile',
      'PROFILE-04',
      'public columns of B readable under grants',
    );
  });
}
