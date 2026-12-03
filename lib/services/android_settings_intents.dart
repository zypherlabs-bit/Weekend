import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What Android currently holds for one notification channel.
///
/// Every field is read from the OS, not from what the app asked for.  A channel
/// the user muted in system settings reports `importance: none`, and the UI must
/// show that — otherwise Weekend would claim an alert is on when the phone has
/// already said otherwise.
class AndroidChannelState {
  const AndroidChannelState({
    required this.id,
    required this.name,
    required this.importance,
    required this.sound,
    required this.vibration,
    required this.showBadge,
    required this.lockScreenVisibility,
  });

  final String id;
  final String? name;
  final int importance;
  final bool sound;
  final bool vibration;
  final bool showBadge;

  /// One of Android's `Notification.VISIBILITY_*` values: 0 secret,
  /// 1 private (contents hidden on the lock screen), 2 public.
  final int lockScreenVisibility;

  static AndroidChannelState fromMap(Map<dynamic, dynamic> map) {
    int readInt(String key) => switch (map[key]) {
      final int value => value,
      final num value => value.toInt(),
      _ => 0,
    };
    return AndroidChannelState(
      id: map['id'] as String? ?? '',
      name: map['name'] as String?,
      importance: readInt('importance'),
      sound: map['sound'] as bool? ?? false,
      vibration: map['vibration'] as bool? ?? false,
      showBadge: map['showBadge'] as bool? ?? false,
      lockScreenVisibility: readInt('lockScreenVisibility'),
    );
  }
}

/// Reads and opens Android's own settings screens.
///
/// Every method that opens a screen returns a bool, because a launch can fail:
/// the action may not resolve on a stripped OEM build, or the activity may
/// refuse to start.  Returning `true` unconditionally would let the UI report
/// "settings opened" when nothing happened, so a `false` is surfaced as an
/// explicit "not available on this device" message instead.
class AndroidSettingsIntents {
  AndroidSettingsIntents._();

  static final AndroidSettingsIntents instance = AndroidSettingsIntents._();

  static const MethodChannel _channel = MethodChannel(
    'com.zypherlabs.weekend/android_settings',
  );

  /// True when the platform channel answered, so unit tests and unsupported
  /// platforms can take the same code path without a native plugin.
  static bool get isSupported =>
      defaultTargetPlatform == TargetPlatform.android;

  /// Weekend's notification settings, including the master switch and the
  /// channel list.
  Future<bool> openNotificationSettings() =>
      _invoke('openAppNotificationSettings');

  /// Settings for one channel. Requires Android 8.0; below that the call
  /// falls back on the app-level screen and reports true only if it opened.
  Future<bool> openChannelSettings(String channelId) =>
      _invoke('openChannelSettings', {'channelId': channelId});

  /// The application details page: permissions, notifications, storage, battery.
  Future<bool> openAppDetailsSettings() => _invoke('openAppDetailsSettings');

  /// The Android 13+ per-app language screen, where supported.
  Future<bool> openAppLocaleSettings() => _invoke('openAppLocaleSettings');

  /// Device location settings (the device-level accuracy switch).
  Future<bool> openLocationSettings() => _invoke('openLocationSettings');

  /// Battery optimisation settings, so the user can allow background activity.
  Future<bool> openBatterySettings() => _invoke('openBatterySettings');

  /// App storage settings.
  Future<bool> openStorageSettings() => _invoke('openStorageSettings');

  /// The OS's own answer to "may this app post notifications?".
  ///
  /// `flutter_local_notifications` can also ask, but this reads the system flag
  /// without a permission prompt and does not depend on the plugin being
  /// initialised, so the notification screen can show the real state on open.
  Future<bool> areNotificationsEnabled() async {
    if (!isSupported) return true;
    try {
      return await _channel.invokeMethod<bool>('areNotificationsEnabled') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      debugPrint('areNotificationsEnabled failed: ${e.message}');
      return false;
    }
  }

  /// Every channel the OS currently holds for Weekend, newest state first.
  ///
  /// An empty list is not an error: on Android 7 there are no channels, and
  /// before [initialize] runs there are none yet either.
  Future<List<AndroidChannelState>> getChannelStates() async {
    if (!isSupported) return const [];
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getChannelStates',
      );
      final channels = result?['channels'];
      if (channels is! List) return const [];
      return [
        for (final entry in channels)
          if (entry is Map) AndroidChannelState.fromMap(entry),
      ];
    } on MissingPluginException {
      return const [];
    } on PlatformException catch (e) {
      debugPrint('getChannelStates failed: ${e.message}');
      return const [];
    }
  }

  Future<bool> _invoke(String method, [Map<String, Object?>? args]) async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>(method, args) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      debugPrint('$method failed: ${e.message}');
      return false;
    }
  }
}
