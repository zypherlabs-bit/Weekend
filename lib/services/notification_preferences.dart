import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The notification categories a user can control individually.
///
/// The identifiers are the wire values used by the `notifications` table
/// (`type` column) and by the FCM data payload (`type` key), so a value that
/// arrives from the server maps straight onto a preference without a lookup
/// table that can drift out of date.
enum NotificationCategory {
  newMatches('new_match', 'New Matches', 'Someone liked you back'),
  messages('new_message', 'Messages', 'New message from a match'),
  messageLikes('message_like', 'Message Likes', 'Someone liked your message'),
  newLikes('new_like', 'New Likes', 'Someone liked your profile'),
  superLikes('super_like', 'Super Likes', 'Someone super-liked you'),
  topPicks('top_pick', 'Top Picks', 'Daily curated picks for you'),
  profileActivity(
    'profile_activity',
    'Profile Activity',
    'Views and profile interactions',
  ),
  weekendPlans(
    'plan_invitation',
    'Weekend Plans',
    'Plan invitations and updates',
  ),
  safety(
    'safety_alert',
    'Safety & Security',
    'Blocks, reports and login alerts',
  ),
  account('account_alert', 'Account & Login', 'Sign-in and account changes'),
  general('general', 'General', 'Everything else');

  const NotificationCategory(this.wireValue, this.label, this.subtitle);

  /// The value stored in the backend `type` column.
  final String wireValue;

  /// User-facing name.
  final String label;

  /// One-line description of what the category covers.
  final String subtitle;

  /// The Android notification channel this category is delivered on.
  String get channelId => 'weekend_${wireValue.replaceAll('_', '')}';

  static NotificationCategory fromWire(String? value) {
    if (value == null) return NotificationCategory.general;
    for (final category in NotificationCategory.values) {
      if (category.wireValue == value) return category;
    }
    return NotificationCategory.general;
  }
}

/// Android notification-channel importance, mirrored from
/// `android.app.NotificationManager` so the UI can describe what a channel
/// actually does without reaching into the platform channel.
enum NotificationImportance {
  urgent('Urgent', 'Makes a sound and appears as a banner'),
  high('High', 'Makes a sound'),
  normal('Default', 'Silent, appears in the drawer'),
  low('Low', 'Silent, no banner');

  const NotificationImportance(this.label, this.description);

  final String label;
  final String description;
}

/// Device-local notification preferences.
///
/// These are the preferences the phone itself honours: whether a category is
/// delivered at all, and how it is presented. They are stored on the device
/// rather than in Supabase because they must be readable before the app can
/// talk to the backend, and because Android controls the final say over
/// channel sound, vibration and lock-screen visibility — the app can only ask,
/// never override.
class NotificationPreferences {
  const NotificationPreferences({
    this.enabled = true,
    this.categories = const {},
    this.silent = false,
    this.sound = true,
    this.vibration = true,
  });

  /// The master switch. When false, nothing is delivered.
  final bool enabled;

  /// Per-category switches. A category absent from the map is ON.
  final Map<NotificationCategory, bool> categories;

  /// Deliver without sound.
  final bool silent;

  /// Play the channel sound. Ignored by Android when the channel has been
  /// changed in system settings.
  final bool sound;

  /// Vibrate. Ignored by Android when the channel has been changed in system
  /// settings.
  final bool vibration;

  bool isEnabled(NotificationCategory category) =>
      enabled && (categories[category] ?? true);

  NotificationPreferences copyWith({
    bool? enabled,
    Map<NotificationCategory, bool>? categories,
    bool? silent,
    bool? sound,
    bool? vibration,
  }) {
    return NotificationPreferences(
      enabled: enabled ?? this.enabled,
      categories: categories ?? this.categories,
      silent: silent ?? this.silent,
      sound: sound ?? this.sound,
      vibration: vibration ?? this.vibration,
    );
  }

  /// True when no value has been changed from the default.
  ///
  /// Used to decide whether a value read from the backend should overwrite the
  /// local choice: if the user never touched a switch, the server's answer is
  /// the better default; if they did, their choice stands.
  bool get isDefault =>
      enabled && categories.isEmpty && !silent && sound && vibration;

  Map<String, Object> toStorage() => {
    'enabled': enabled,
    'silent': silent,
    'sound': sound,
    'vibration': vibration,
    for (final entry in categories.entries)
      'cat_${entry.key.wireValue}': entry.value,
  };

  static NotificationPreferences fromStorage(Map<String, Object?> raw) {
    final categories = <NotificationCategory, bool>{};
    for (final category in NotificationCategory.values) {
      final value = raw['cat_${category.wireValue}'];
      if (value is bool) categories[category] = value;
    }
    return NotificationPreferences(
      enabled: raw['enabled'] as bool? ?? true,
      silent: raw['silent'] as bool? ?? false,
      sound: raw['sound'] as bool? ?? true,
      vibration: raw['vibration'] as bool? ?? true,
      categories: categories,
    );
  }
}

/// Loads and saves [NotificationPreferences] through SharedPreferences.
///
/// A synchronous in-memory cache keeps the hot notification path free of an
/// await: a realtime insert arrives on a background isolate callback, and
/// stalling it on storage would delay delivery for no benefit.
class NotificationPreferencesStore {
  NotificationPreferencesStore._();
  static final NotificationPreferencesStore instance =
      NotificationPreferencesStore._();

  static const String _key = 'weekend.notification_preferences.v1';

  SharedPreferences? _prefs;
  NotificationPreferences _cached = const NotificationPreferences();
  bool _loaded = false;

  /// The current values. Safe to read before [load]; returns the defaults.
  NotificationPreferences get current => _cached;

  Future<void> load() async {
    if (_loaded) return;
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw != null) {
      try {
        final decoded = decodeStorageValue(raw);
        if (decoded != null) {
          _cached = NotificationPreferences.fromStorage(decoded);
        }
      } catch (e) {
        debugPrint(
          'Notification preferences were unreadable, using defaults: $e',
        );
      }
    }
    _loaded = true;
  }

  Future<void> save(NotificationPreferences preferences) async {
    _cached = preferences;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setString(_key, encodeStorageValue(preferences.toStorage()));
  }

  /// Set one category and persist. Returns the resulting preferences so the
  /// caller can rebuild from a single source of truth.
  Future<NotificationPreferences> setCategory(
    NotificationCategory category,
    bool value,
  ) async {
    final next = Map<NotificationCategory, bool>.from(_cached.categories);
    next[category] = value;
    final updated = _cached.copyWith(categories: next);
    await save(updated);
    return updated;
  }

  Future<void> setEnabled(bool value) async =>
      save(_cached.copyWith(enabled: value));

  Future<void> setSilent(bool value) async =>
      save(_cached.copyWith(silent: value));

  Future<void> setSound(bool value) async =>
      save(_cached.copyWith(sound: value));

  Future<void> setVibration(bool value) async =>
      save(_cached.copyWith(vibration: value));

  /// Test seam: clears the in-memory cache so a fresh [load] re-reads storage.
  @visibleForTesting
  void resetForTest() {
    _cached = const NotificationPreferences();
    _loaded = false;
    _prefs = null;
  }
}

/// Encodes the flat preference map for SharedPreferences.
///
/// A `key=bool` line per entry: it is human-readable in a debugger, has no
/// null-handling ambiguity, and cannot be confused with JSON.
@visibleForTesting
String encodeStorageValue(Map<String, Object> values) =>
    values.entries.map((e) => '${e.key}=${e.value}').join('\n');

/// Inverse of [encodeStorageValue]. Returns null when the value is not a
/// payload this version understands, so a malformed entry falls back to
/// defaults rather than throwing inside a notification callback.
@visibleForTesting
Map<String, Object?>? decodeStorageValue(String raw) {
  final out = <String, Object?>{};
  for (final line in raw.split('\n')) {
    if (line.isEmpty) continue;
    final separator = line.indexOf('=');
    if (separator <= 0) return null;
    final key = line.substring(0, separator);
    final value = line.substring(separator + 1);
    if (value == 'true') {
      out[key] = true;
    } else if (value == 'false') {
      out[key] = false;
    } else {
      return null;
    }
  }
  return out;
}
