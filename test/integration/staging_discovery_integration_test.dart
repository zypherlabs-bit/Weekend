// Staging-only discovery integration tests. See staging_harness.dart.

import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/models/models.dart';
import 'package:weekend/repositories/discovery_repository.dart';

import 'staging_harness.dart';

void main() {
  setUpAll(initStagingBackend);

  stagingTest('DISCOVERY-01 nearby RPC returns privacy-safe rows', () async {
    await signInAs('A');
    final rows = await stagingClient.rpc<List<dynamic>>(
      'get_nearby_profiles',
      params: {
        'p_user_id': currentUserId,
        'p_limit': 20,
        'p_offset': 0,
        'p_max_distance_km': 10000,
        'p_preferred_genders': <String>[],
        'p_age_min': 18,
        'p_age_max': 100,
        'p_discovery_mode': 'global',
      },
    );
    for (final row in rows) {
      final map = row as Map<String, dynamic>;
      expect(map.containsKey('latitude'), isFalse);
      expect(map.containsKey('longitude'), isFalse);
      expect(map['profile_id'], isNot(currentUserId));
      expect(map['distance_km'], isA<num>());
    }
    evidence('Discovery', 'DISCOVERY-01', 'rows=${rows.length}, no raw coords');
  });

  stagingTest(
    'DISCOVERY-02 hard age filter excludes out-of-range profiles',
    () async {
      await signInAs('A');
      final results = await DiscoveryRepository().searchProfiles(
        SearchFilters(ageMin: 18, ageMax: 18),
        userId: currentUserId,
        limit: 20,
      );
      for (final profile in results.profiles) {
        expect(profile.age, inInclusiveRange(18, 18));
      }
      evidence('Discovery', 'DISCOVERY-02', 'age filter applied server-side');
    },
  );

  stagingTest('DISCOVERY-03 empty result is honest, not fabricated', () async {
    await signInAs('A');
    final results = await DiscoveryRepository().searchProfiles(
      SearchFilters(
        ageMin: 18,
        ageMax: 18,
        genders: const ['NoSuchGenderValue'],
      ),
      userId: currentUserId,
      limit: 20,
    );
    expect(results.profiles, isEmpty);
    evidence(
      'Discovery',
      'DISCOVERY-03',
      'impossible filter returned no profiles',
    );
  });

  stagingTest(
    'DISCOVERY-04 pagination uses distinct server-side pages',
    () async {
      await signInAs('A');
      Future<List<dynamic>> page(int offset) async {
        final rows = await stagingClient.rpc<List<dynamic>>(
          'get_nearby_profiles',
          params: {
            'p_user_id': currentUserId,
            'p_limit': 1,
            'p_offset': offset,
            'p_max_distance_km': 10000,
            'p_preferred_genders': <String>[],
            'p_age_min': 18,
            'p_age_max': 100,
            'p_discovery_mode': 'global',
          },
        );
        return rows;
      }

      final first = await page(0);
      final second = await page(1);
      if (first.isNotEmpty && second.isNotEmpty) {
        expect(
          (first.first as Map)['profile_id'],
          isNot((second.first as Map)['profile_id']),
        );
      }
      evidence(
        'Discovery',
        'DISCOVERY-04',
        'offset pages differ when data exists',
      );
    },
  );
}
