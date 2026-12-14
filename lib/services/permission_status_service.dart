import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' as geolocator;
import 'package:permission_handler/permission_handler.dart';

import 'android_settings_intents.dart';

/// The Android screen to open when the OS will not show a permission dialog.
enum PermissionSettingsTarget { appSettings, locationSettings }

/// One permission Weekend needs and everything the settings screen shows.
///
/// Only permissions that back a shipped feature are listed. Adding a row
/// without a feature that consumes it would be the "request contacts because a
/// reference app shows it" mistake, and Android 11+ auto-revokes unused runtime
/// permissions anyway.
class AppPermission {
  const AppPermission({
    required this.id,
    required this.icon,
    required this.title,
    required this.rationale,
    required this.status,
    required this.isGranted,
    required this.canAskAgain,
    required this.isPermanentlyDenied,
    required this.isLimited,
    required this.settingsTarget,
    this.isLocationServiceOff = false,
  });

  /// Stable identifier used by the UI and the request route.
  final String id;
  final IconData icon;
  final String title;

  /// Why Weekend needs it, in plain language.
  final String rationale;

  /// The raw state Android reports. Never inferred from what the app asked.
  final PermissionStatus status;

  final bool isGranted;

  /// False when Android has recorded a refusal, so the only path forward is the
  /// app settings screen rather than a dialog the OS will not show again.
  final bool canAskAgain;

  final bool isPermanentlyDenied;

  /// True for Android 11+ "approximate"/one-time location access.
  final bool isLimited;

  final PermissionSettingsTarget settingsTarget;

  /// Location only: the device-level location switch is off, which blocks the
  /// permission from producing a fix even when it is granted.
  final bool isLocationServiceOff;

  /// The one-line status label shown in the list.
  String get statusLabel {
    if (isLocationServiceOff && isGranted) return 'Turn on device location';
    if (isGranted && isLimited) return 'Approximate only';
    if (isGranted) return 'Allowed';
    if (isPermanentlyDenied) return 'Blocked';
    return 'Denied';
  }
}

/// Declarative description of one permission row.
class _PermissionSpec {
  const _PermissionSpec({
    required this.id,
    required this.icon,
    required this.title,
    required this.rationale,
    required this.permission,
    this.isLocation = false,
  });

  final String id;
  final IconData icon;
  final String title;
  final String rationale;
  final Permission permission;
  final bool isLocation;

  Future<AppPermission> read() async {
    final status = await permission.status;
    final granted = status.isGranted || status.isLimited;
    return AppPermission(
      id: id,
      icon: icon,
      title: title,
      rationale: rationale,
      status: status,
      isGranted: granted,
      canAskAgain:
          granted || status.isProvisional || !status.isPermanentlyDenied,
      isPermanentlyDenied: status.isPermanentlyDenied || status.isRestricted,
      isLimited: status.isLimited,
      settingsTarget: isLocation
          ? PermissionSettingsTarget.locationSettings
          : PermissionSettingsTarget.appSettings,
      isLocationServiceOff: isLocation && !await _locationServicesEnabled(),
    );
  }
}

/// The single source of truth for which permissions Weekend requests.
///
/// Each entry names the feature that consumes it. Remove a feature and its
/// permission goes with it: that is what keeps the request surface honest.
const List<_PermissionSpec> _specs = [
  _PermissionSpec(
    id: 'location',
    icon: Icons.location_on_rounded,
    title: 'Location',
    rationale:
        'Weekend uses an approximate location to show people nearby and to '
        'compute distance on the server. Your exact coordinates are never '
        'shared with other users, and Weekend does not track you in the '
        'background.',
    permission: Permission.locationWhenInUse,
    isLocation: true,
  ),
  _PermissionSpec(
    id: 'notifications',
    icon: Icons.notifications_rounded,
    title: 'Notifications',
    rationale:
        'Delivers new matches, messages, likes and plan invitations. When it '
        'is off, you only see activity while the app is open.',
    permission: Permission.notification,
  ),
  _PermissionSpec(
    id: 'camera',
    icon: Icons.photo_camera_rounded,
    title: 'Camera',
    rationale:
        'Scans QR invitation codes and captures profile photos when you pick '
        'the camera option. The system photo picker needs no permission.',
    permission: Permission.camera,
  ),
  _PermissionSpec(
    id: 'microphone',
    icon: Icons.mic_rounded,
    title: 'Microphone',
    rationale:
        'Records your voice introduction. Nothing is recorded until you press '
        'record, and you can delete the recording at any time.',
    permission: Permission.microphone,
  ),
];

Future<bool> _locationServicesEnabled() async {
  try {
    return await geolocator.Geolocator.isLocationServiceEnabled();
  } catch (_) {
    // An unreachable provider must not be reported as "location services off",
    // which would send the user to settings for no reason.
    return true;
  }
}

/// Reads the real permission state for every permission Weekend uses.
///
/// Every value comes from Android's own permission APIs. Nothing is inferred
/// from what the app requested before, because Android can revoke a permission
/// without telling the app — most commonly when it hibernates an unused app
/// (Android 11+ auto-reset, Android 12+ unused-app restrictions).
class PermissionStatusService {
  PermissionStatusService._();
  static final PermissionStatusService instance = PermissionStatusService._();

  Future<List<AppPermission>> readAll() async {
    final results = <AppPermission>[];
    for (final spec in _specs) {
      results.add(await spec.read());
    }
    return results;
  }

  Future<AppPermission?> read(String id) async {
    for (final spec in _specs) {
      if (spec.id == id) return spec.read();
    }
    return null;
  }

  /// Asks Android for the permission and returns the resulting state.
  ///
  /// `request()` returns `permanentlyDenied` once Android has recorded a
  /// refusal, so the caller can offer the settings route instead of asking the
  /// OS for a dialog it will no longer show.
  Future<AppPermission?> request(String id) async {
    for (final spec in _specs) {
      if (spec.id != id) continue;
      await spec.permission.request();
      return spec.read();
    }
    return null;
  }

  /// Opens the Android surface where a blocked permission is re-enabled.
  Future<bool> openSettings(PermissionSettingsTarget target) {
    switch (target) {
      case PermissionSettingsTarget.appSettings:
        return AndroidSettingsIntents.instance.openAppDetailsSettings();
      case PermissionSettingsTarget.locationSettings:
        return AndroidSettingsIntents.instance.openLocationSettings();
    }
  }
}

/// Explanation of Android's unused-app permission reset, shown in the
/// permissions screen. Weekend cannot prevent the reset and must not pretend
/// otherwise; what it can do is detect the new state and re-ask.
String unusedAppResetExplanation() =>
    'Android removes permissions from apps that have not been used for a few '
    'months (unused-app permission reset). Weekend re-checks every permission '
    'each time this screen opens, so a reset permission shows here as not '
    'allowed — and Weekend asks for it again only when you use the feature '
    'that needs it.';
