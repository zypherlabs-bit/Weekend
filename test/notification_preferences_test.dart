import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weekend/services/notification_preferences.dart';

void main() {
  group('NotificationCategory', () {
    test('wire values are unique', () {
      final values = NotificationCategory.values
          .map((c) => c.wireValue)
          .toSet();
      expect(values.length, NotificationCategory.values.length);
    });

    test('channel ids are unique', () {
      final ids = NotificationCategory.values
          .map((c) => c.channelId)
          .toSet();
      expect(ids.length, NotificationCategory.values.length);
    });

    test('fromWire maps the exact server value', () {
      expect(
        NotificationCategory.fromWire('new_match'),
        NotificationCategory.newMatches,
      );
      expect(
        NotificationCategory.fromWire('super_like'),
        NotificationCategory.superLikes,
      );
      expect(
        NotificationCategory.fromWire('account_alert'),
        NotificationCategory.account,
      );
    });

    test('fromWire falls back to general for null or unknown values', () {
      expect(NotificationCategory.fromWire(null), NotificationCategory.general);
      expect(
        NotificationCategory.fromWire('not_a_real_type'),
        NotificationCategory.general,
      );
    });

    test('channel ids contain only characters valid in an Android channel', () {
      for (final category in NotificationCategory.values) {
        expect(
          category.channelId,
          matches(RegExp(r'^[a-z0-9_]+$')),
          reason: '${category.channelId} is not a valid Android channel id',
        );
      }
    });
  });

  group('NotificationPreferences', () {
    test('a category absent from the map is enabled', () {
      const prefs = NotificationPreferences();
      expect(prefs.isEnabled(NotificationCategory.messages), isTrue);
    });

    test('the master switch disables every category', () {
      const prefs = NotificationPreferences(enabled: false);
      for (final category in NotificationCategory.values) {
        expect(prefs.isEnabled(category), isFalse);
      }
    });

    test('a disabled category overrides the master switch', () {
      const prefs = NotificationPreferences(
        categories: {NotificationCategory.messages: false},
      );
      expect(prefs.isEnabled(NotificationCategory.messages), isFalse);
      expect(prefs.isEnabled(NotificationCategory.newMatches), isTrue);
    });

    test('isDefault is true only for the untouched default', () {
      expect(const NotificationPreferences().isDefault, isTrue);
      expect(
        const NotificationPreferences(enabled: false).isDefault,
        isFalse,
      );
      expect(
        const NotificationPreferences(
          categories: {NotificationCategory.messages: false},
        ).isDefault,
        isFalse,
      );
    });

    test('round-trips through the storage encoding', () {
      const original = NotificationPreferences(
        enabled: false,
        silent: true,
        sound: false,
        vibration: true,
        categories: {
          NotificationCategory.messages: false,
          NotificationCategory.safety: true,
        },
      );

      final encoded = encodeStorageValue(original.toStorage());
      final decoded = decodeStorageValue(encoded);

      expect(decoded, isNotNull);
      final restored = NotificationPreferences.fromStorage(decoded!);

      expect(restored.enabled, original.enabled);
      expect(restored.silent, original.silent);
      expect(restored.sound, original.sound);
      expect(restored.vibration, original.vibration);
      expect(restored.categories, original.categories);
    });

    test('a malformed payload decodes to null rather than throwing', () {
      expect(decodeStorageValue('enabled=maybe'), isNull);
      expect(decodeStorageValue('=true'), isNull);
      expect(decodeStorageValue('nonsense'), isNull);
    });

    test('an empty payload decodes to an empty map', () {
      expect(decodeStorageValue(''), const <String, Object?>{});
    });

    test('copyWith replaces only the named field', () {
      const original = NotificationPreferences(sound: false);
      final updated = original.copyWith(silent: true);
      expect(updated.sound, isFalse);
      expect(updated.silent, isTrue);
      expect(original.silent, isFalse, reason: 'copyWith must not mutate');
    });
  });

  group('NotificationPreferencesStore', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('current returns the defaults before load', () {
      NotificationPreferencesStore.instance.resetForTest();
      expect(NotificationPreferencesStore.instance.current.enabled, isTrue);
    });

    test('save and reload keep the values', () async {
      SharedPreferences.setMockInitialValues({});
      NotificationPreferencesStore.instance.resetForTest();
      final next = const NotificationPreferences(enabled: false).copyWith(
        categories: {NotificationCategory.messages: false},
      );
      await NotificationPreferencesStore.instance.save(next);

      NotificationPreferencesStore.instance.resetForTest();
      await NotificationPreferencesStore.instance.load();

      expect(NotificationPreferencesStore.instance.current.enabled, isFalse);
      expect(
        NotificationPreferencesStore.instance.current
            .isEnabled(NotificationCategory.messages),
        isFalse,
      );
    });

    test('a value stored by an older format is ignored, not fatal', () async {
      SharedPreferences.setMockInitialValues({
        'weekend.notification_preferences.v1': 'enabled=notabool',
      });
      NotificationPreferencesStore.instance.resetForTest();
      await NotificationPreferencesStore.instance.load();

      expect(NotificationPreferencesStore.instance.current.enabled, isTrue);
    });

    test('setCategory persists one category and leaves the rest', () async {
      SharedPreferences.setMockInitialValues({});
      NotificationPreferencesStore.instance.resetForTest();
      final updated = await NotificationPreferencesStore.instance
          .setCategory(NotificationCategory.newMatches, false);

      expect(updated.isEnabled(NotificationCategory.newMatches), isFalse);
      expect(updated.isEnabled(NotificationCategory.messages), isTrue);
      expect(updated.enabled, isTrue);

      // A fresh store reads the same value back from storage.
      NotificationPreferencesStore.instance.resetForTest();
      await NotificationPreferencesStore.instance.load();
      expect(
        NotificationPreferencesStore.instance.current
            .isEnabled(NotificationCategory.newMatches),
        isFalse,
      );
    });
  });
}