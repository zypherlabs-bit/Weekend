import 'package:flutter_test/flutter_test.dart';
import 'package:weekend/services/android_settings_intents.dart';

void main() {
  // A MethodChannel cannot be invoked before the services binding exists.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AndroidChannelState', () {
    test('reads the fields the native side returns', () {
      final state = AndroidChannelState.fromMap({
        'id': 'weekend_newmatch',
        'name': 'New Matches',
        'importance': 4,
        'sound': true,
        'vibration': true,
        'showBadge': true,
        'lockScreenVisibility': 1,
      });

      expect(state.id, 'weekend_newmatch');
      expect(state.name, 'New Matches');
      expect(state.importance, 4);
      expect(state.sound, isTrue);
      expect(state.vibration, isTrue);
      expect(state.showBadge, isTrue);
      expect(state.lockScreenVisibility, 1);
    });

    test('a missing field does not throw and falls back to a safe default', () {
      final state = AndroidChannelState.fromMap(const {});

      expect(state.id, '');
      expect(state.name, isNull);
      expect(state.importance, 0);
      expect(state.sound, isFalse);
      expect(state.vibration, isFalse);
      expect(state.showBadge, isFalse);
      expect(state.lockScreenVisibility, 0);
    });

    test('numbers arriving as doubles are still read as ints', () {
      // Dart's json-ish decoding of a MethodChannel reply can hand back a
      // double for an integral value; a cast to int would throw here.
      final state = AndroidChannelState.fromMap({
        'id': 'x',
        'importance': 3.0,
        'lockScreenVisibility': 2.0,
      });

      expect(state.importance, 3);
      expect(state.lockScreenVisibility, 2);
    });

    test('an unknown value type falls back rather than crashing', () {
      final state = AndroidChannelState.fromMap({
        'id': 'x',
        'importance': 'high',
      });

      expect(state.importance, 0);
    });
  });

  group('AndroidSettingsIntents', () {
    test('opens nothing on a platform that is not Android', () async {
      // The test runner is not Android, so every call must report "not
      // available" instead of throwing a MissingPluginException. A screen that
      // cannot open must be reported as such.
      expect(
        await AndroidSettingsIntents.instance.openNotificationSettings(),
        isFalse,
      );
      expect(
        await AndroidSettingsIntents.instance.openChannelSettings('weekend_x'),
        isFalse,
      );
      expect(
        await AndroidSettingsIntents.instance.openAppDetailsSettings(),
        isFalse,
      );
      expect(
        await AndroidSettingsIntents.instance.openLocationSettings(),
        isFalse,
      );
      expect(
        await AndroidSettingsIntents.instance.openBatterySettings(),
        isFalse,
      );
      expect(
        await AndroidSettingsIntents.instance.openStorageSettings(),
        isFalse,
      );
    });

    test('channel state is empty rather than an error off Android', () async {
      expect(
        await AndroidSettingsIntents.instance.getChannelStates(),
        isEmpty,
      );
    });
  });
}