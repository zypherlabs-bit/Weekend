import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/models/models.dart';
import 'package:weekend/models/profile_schema.dart';

/// Backend-independent validation of the profile schema constants and the
/// DiscoveryMode enum. These values mirror the live `profiles` table CHECK
/// constraints (migration 023 / 025), so a value picked here can never be
/// rejected by the database. No Supabase credentials or test accounts are
/// required — this runs in unconfigured mode.
void main() {
  group('ProfileSchema photo limits', () {
    test('minimum photos is four, matching the server rule', () {
      expect(ProfileSchema.minimumPhotos, 4);
    });

    test('maximum photos is six', () {
      expect(ProfileSchema.maximumPhotos, 6);
    });

    test('maximum prompts shown on the card is four', () {
      expect(ProfileSchema.maxPrompts, 4);
    });
  });

  group('ProfileSchema gender values', () {
    test('contains the four allowed genders', () {
      expect(
        ProfileSchema.genders,
        <String>['Man', 'Woman', 'Non-binary', 'Prefer not to say'],
      );
    });

    test('isValidGender accepts each catalogue value and rejects others', () {
      for (final g in ProfileSchema.genders) {
        expect(ProfileSchema.isValidGender(g), isTrue, reason: g);
      }
      expect(ProfileSchema.isValidGender('Alien'), isFalse);
      expect(ProfileSchema.isValidGender(''), isFalse);
    });
  });

  group('ProfileSchema relationship-intent values', () {
    test('contains the five allowed intents', () {
      expect(
        ProfileSchema.relationshipIntents,
        <String>[
          'Dating',
          'Long-term relationship',
          'New people & Friendships',
          'Dating & Weekend Plans',
        ],
      );
    });

    test('isValidRelationshipIntent accepts each catalogue value', () {
      for (final i in ProfileSchema.relationshipIntents) {
        expect(ProfileSchema.isValidRelationshipIntent(i), isTrue, reason: i);
      }
      expect(ProfileSchema.isValidRelationshipIntent('Marriage'), isFalse);
      expect(ProfileSchema.isValidRelationshipIntent(''), isFalse);
    });
  });

  group('ProfileSchema lifestyle values', () {
    test('isValidLifestyleValue accepts each option for its column', () {
      for (final field in ProfileSchema.lifestyleFields) {
        for (final option in field.options) {
          expect(
            ProfileSchema.isValidLifestyleValue(field.column, option.value),
            isTrue,
            reason: '${field.column}: ${option.value}',
          );
        }
      }
    });

    test('isValidLifestyleValue rejects values outside the column set', () {
      // 'Dog' is valid for pets but not for smoking.
      expect(
        ProfileSchema.isValidLifestyleValue('smoking', 'Dog'),
        isFalse,
      );
      // NULL is always allowed.
      expect(ProfileSchema.isValidLifestyleValue('smoking', null), isTrue);
    });
  });

  group('ProfileSchema interest catalogue', () {
    test('every interest appears in exactly one category', () {
      final seen = <String>{};
      for (final group in ProfileSchema.interestCategories.values) {
        for (final name in group) {
          expect(seen.contains(name), isFalse, reason: 'duplicate: $name');
          seen.add(name);
        }
      }
    });

    test('allInterests is de-duplicated and non-empty', () {
      final all = ProfileSchema.allInterests;
      expect(all, isNotEmpty);
      final set = all.toSet();
      expect(set.length, all.length);
    });

    test('promptById returns null for an unknown id', () {
      expect(ProfileSchema.promptById('does-not-exist'), isNull);
    });
  });

  group('DiscoveryMode enum', () {
    test('exposes every discovery mode with a title', () {
      expect(
        DiscoveryMode.values,
        <DiscoveryMode>[
          DiscoveryMode.forYou,
          DiscoveryMode.nearby,
          DiscoveryMode.aroundMe,
          DiscoveryMode.city,
          DiscoveryMode.global,
          DiscoveryMode.travelMode,
          DiscoveryMode.crossedPaths,
          DiscoveryMode.interests,
          DiscoveryMode.weekendPlans,
        ],
      );
      for (final mode in DiscoveryMode.values) {
        expect(mode.title, isNotEmpty, reason: mode.toString());
      }
    });

    test('mode titles are distinct', () {
      final titles = DiscoveryMode.values.map((m) => m.title).toSet();
      expect(titles.length, DiscoveryMode.values.length);
    });
  });
}
