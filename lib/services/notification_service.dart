import 'dart:async';
import 'dart:convert' show utf8;
import 'dart:math' show Random;

import 'package:crypto/crypto.dart' show sha256;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:ui' show Color;

import '../config/supabase_config.dart';
import '../firebase_options.dart';
import 'android_settings_intents.dart';
import 'notification_preferences.dart';

// Firebase imports — used when a Firebase project is configured.
// The app works without Firebase (foreground notifications via Realtime);
// FCM adds background and closed-app delivery.
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Where a notification should take the user when tapped.
///
/// The route is resolved by [NotificationService], not by the server, so a
/// malformed or absent target falls back to a safe default instead of sending
/// the user somewhere unexpected.
@immutable
class NotificationDestination {
  const NotificationDestination({required this.route, this.category});

  final String route;
  final NotificationCategory? category;

  @override
  bool operator ==(Object other) =>
      other is NotificationDestination &&
      other.route == route &&
      other.category == category;

  @override
  int get hashCode => Object.hash(route, category);

  @override
  String toString() => 'NotificationDestination($route, $category)';
}

typedef NotificationTapHandler =
    void Function(NotificationDestination destination);

/// Weekend's notification delivery.
///
/// Three delivery paths converge here:
///   1. **Realtime** — a row inserted into `notifications` while the app is
///      open. Works today, with no Firebase project configured.
///   2. **FCM foreground** — a data message delivered by Firebase Cloud
///      Messaging. Only available once a Firebase project is configured.
///   3. **FCM background / terminated** — handled by the OS. A notification
///      payload still shows without the app running; a data-only payload needs
///      a native background handler, which is documented as a known limitation
///      in `docs/PRODUCTION_READINESS_AUDIT.md`.
///
/// The old implementation had a documented set of defects, all fixed here:
///   - `initialize()` was never called, so channels were never created and the
///     Realtime subscription never existed.
///   - five hardcoded channels were created with no way to disable any of them.
///   - `showNotification` ignored the user's preference entirely.
///   - every notification got a timestamp-based id, so two inserts in the same
///     second replaced each other instead of both displaying.
///   - a tap did nothing (`debugPrint` only) — the notification was a dead end.
///   - the FCM token was saved once and never refreshed, and never removed on
///     sign-out, so a signed-out device kept receiving the previous user's
///     alerts.
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  /// Lazily resolved on first use.
  ///
  /// `FirebaseMessaging.instance` throws `[core/no-app]` when Firebase has not
  /// been initialised, and constructing this service happens on every app
  /// start — including in a test that has never touched Firebase. Keeping it a
  /// getter means simply building [NotificationService] is safe; only the paths
  /// that genuinely need FCM reach for it, and each of those is inside
  /// [_initFirebase]'s try/catch.
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  bool _initialized = false;
  bool _firebaseInitialized = false;
  bool _firebaseDisabledByConfig = false;

  /// Channel ids, derived from the categories so a new category can never be
  /// delivered on a channel that does not exist.
  static String channelId(NotificationCategory category) => category.channelId;

  /// Importance is chosen per category and is the app's *request*: after the
  /// first create Android owns the channel and the user can change any of it in
  /// system settings.
  static Importance _importanceFor(NotificationCategory category) {
    switch (category) {
      case NotificationCategory.safety:
      case NotificationCategory.account:
        return Importance.max;
      case NotificationCategory.newMatches:
      case NotificationCategory.messages:
      case NotificationCategory.newLikes:
      case NotificationCategory.superLikes:
        return Importance.high;
      case NotificationCategory.messageLikes:
      case NotificationCategory.topPicks:
      case NotificationCategory.profileActivity:
      case NotificationCategory.weekendPlans:
        return Importance.defaultImportance;
      case NotificationCategory.general:
        return Importance.low;
    }
  }

  // ---------------------------------------------------------------------
  // Startup
  // ---------------------------------------------------------------------

  Future<void> initialize() async {
    if (_initialized) return;

    // A notification small icon must be a white silhouette on transparent;
    // the full-colour launcher plate renders as a white blob on Android.
    const androidSettings = AndroidInitializationSettings(
      '@drawable/weekend_notification_icon',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onTap,
      onDidReceiveBackgroundNotificationResponse: _onBackgroundTap,
    );

    // Preferences are read before channels are created so a category the user
    // disabled is not brought back by a fresh install of the channel.
    await NotificationPreferencesStore.instance.load();
    await _createChannels();

    _initFirebase();

    _initialized = true;
  }

  /// Opens the system's app-notification settings so the user can override
  /// anything Weekend cannot.
  Future<bool> openSystemNotificationSettings() =>
      AndroidSettingsIntents.instance.openNotificationSettings();

  /// Opens one channel's settings. API 26+ only; below that it returns false
  /// and the caller should fall back to [openSystemNotificationSettings].
  Future<bool> openChannelSettings(String channelId) =>
      AndroidSettingsIntents.instance.openChannelSettings(channelId);

  Future<bool> areNotificationsEnabled() =>
      AndroidSettingsIntents.instance.areNotificationsEnabled();

  Future<List<AndroidChannelState>> channelStates() =>
      AndroidSettingsIntents.instance.getChannelStates();

  // ---------------------------------------------------------------------
  // Channels
  // ---------------------------------------------------------------------

  Future<void> _createChannels() async {
    final android = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;

    final preferences = NotificationPreferencesStore.instance.current;

    for (final category in NotificationCategory.values) {
      final channel = AndroidNotificationChannel(
        category.channelId,
        category.label,
        description: category.subtitle,
        importance: _importanceFor(category),
        playSound: preferences.isEnabled(category) && !preferences.silent,
        enableVibration: preferences.isEnabled(category),
      );
      await android.createNotificationChannel(channel);
    }
  }

  // ---------------------------------------------------------------------
  // Permission
  // ---------------------------------------------------------------------

  Future<bool> requestPermission() async {
    if (!_initialized) await initialize();

    final androidImpl = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await androidImpl?.requestNotificationsPermission();

    final iosImpl = _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    await iosImpl?.requestPermissions(alert: true, badge: true, sound: true);

    // FCM permission — only meaningful when Firebase is configured.
    if (_firebaseInitialized) {
      await _messaging.requestPermission();
    }

    // A ON master switch must only be persisted once the OS has actually said
    // yes. Persisting a preference the OS refused is how a user ends up
    // believing alerts are on while nothing is delivered.
    final enabled = await areNotificationsEnabled();
    if (enabled) {
      await NotificationPreferencesStore.instance.setEnabled(true);
    }
    return granted ?? enabled;
  }

  // ---------------------------------------------------------------------
  // Firebase / FCM
  // ---------------------------------------------------------------------

  Future<void> _initFirebase() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _firebaseInitialized = true;

      await _messaging.requestPermission();

      FirebaseMessaging.onMessage.listen(_onForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen(_onNotificationOpenedApp);
      // Registered for both the terminated-launch and the background case.
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      // onTokenRefresh fires whenever FCM rotates the token — after an app
      // reinstall, a restore to a new device, or a server-side rotation. The
      // old code never listened, so a refreshed token went stale in
      // `device_tokens` and delivery silently stopped for that device.
      _messaging.onTokenRefresh.listen(_onTokenRefresh);

      await _saveDeviceToken();

      debugPrint('FCM initialized successfully');
    } catch (e) {
      // Expected and documented: no google-services.json and no dart-define
      // credentials means Firebase cannot initialise, and the app runs on
      // Realtime-only foreground delivery instead.
      _firebaseInitialized = false;
      _firebaseDisabledByConfig = true;
      debugPrint('FCM not configured (using local notifications only): $e');
    }
  }

  /// True when FCM is live, so the settings screen can say honestly whether
  /// background/terminated delivery is available.
  bool get isRemotePushAvailable => _firebaseInitialized;

  /// True when Firebase was attempted and could not start. Used to show the
  /// "background alerts unavailable" explanation rather than a blank row.
  bool get isRemotePushConfiguredButBroken => _firebaseDisabledByConfig;

  Future<void> _saveDeviceToken() async {
    if (!_firebaseInitialized) return;

    final token = await _messaging.getToken();
    if (token == null) return;
    await _upsertToken(token);
  }

  /// Register the current FCM token for the currently signed-in user.
  ///
  /// Called on every successful sign-in (not only at launch): a user who
  /// signs in after the app started previously never got a `device_tokens`
  /// row until the next restart, while the previous user's row lingered.
  Future<void> registerCurrentDevice() => _saveDeviceToken();

  Future<void> _onTokenRefresh(String token) async {
    await _upsertToken(token);
  }

  Future<void> _upsertToken(String token) async {
    final client = SupabaseConfig.client;
    if (client == null) return;
    final userId = SupabaseConfig.currentUserId;
    if (userId.isEmpty || userId == 'unauthenticated' || userId == 'me') return;

    final deviceId = await _getOrCreateDeviceId();
    if (deviceId == null) return;

    try {
      // One FCM token must map to one account at a time: drop any stale
      // row for this same token owned by the signed-in user (e.g. from
      // before a device-id scheme change) before writing the fresh one.
      // RLS scopes the delete to the caller's own rows.
      await client.from('device_tokens').delete().eq('token', token);
      await client.from('device_tokens').upsert({
        'user_id': userId,
        'device_id': deviceId,
        'token': token,
        'platform': 'android',
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id, device_id');
    } catch (e) {
      debugPrint('Failed to save FCM registration: $e');
    }
  }

  /// Removes this device's token from the backend.
  ///
  /// Called on sign-out and on account deletion: leaving a row behind means the
  /// next person who signs in on that phone inherits the previous account's
  /// alerts, which is both wrong and a privacy problem.
  Future<void> revokeDeviceToken() async {
    final client = SupabaseConfig.client;
    if (client == null) return;

    final deviceId = await _getOrCreateDeviceId();
    if (deviceId == null) return;

    try {
      await client.from('device_tokens').delete().eq('device_id', deviceId);
      if (_firebaseInitialized) {
        // Deleting the local token is the only way to stop FCM from handing it
        // to the backend again on the next launch.
        await _messaging.deleteToken();
        _persistentDeviceId = null;
      }
    } catch (e) {
      // Never echo the raw error here: it may carry the FCM device token,
      // which is personal identifier data and must not be logged.
      debugPrint('Device registration revocation failed.');
    }
  }

  static String? _persistentDeviceId;

  Future<String?> _getOrCreateDeviceId() async {
    if (_persistentDeviceId != null) return _persistentDeviceId;

    final token = await _messaging.getToken();
    if (token == null) return null;
    // Never persist a slice of the FCM credential itself as the lookup key:
    // `device_tokens.device_id` rows would carry 32 chars of a live push
    // secret. A truncated SHA-256 of the token is just as stable per
    // install and reveals nothing.
    _persistentDeviceId = sha256
        .convert(utf8.encode(token))
        .toString()
        .substring(0, 32);
    return _persistentDeviceId;
  }

  void _onForegroundMessage(RemoteMessage message) {
    final data = message.data;
    final type = NotificationCategory.fromWire(data['type'] as String?);

    // The notification block is optional on an FCM message: when it is present
    // the OS has already displayed it, and re-showing it here would duplicate.
    final notification = message.notification;
    if (notification != null) return;

    showNotification(
      type: type,
      title: data['title'] as String? ?? 'Weekend',
      body: data['body'] as String? ?? '',
      payload: _payloadFor(type, data),
      dedupeKey: data['dedupeKey'] as String? ?? message.messageId,
    );
  }

  void _onNotificationOpenedApp(RemoteMessage message) {
    final data = message.data;
    final type = NotificationCategory.fromWire(data['type'] as String?);
    _dispatchTap(
      NotificationDestination(
        route: _payloadFor(type, data) ?? '/home',
        category: type,
      ),
    );
  }

  static String? _payloadFor(
    NotificationCategory type,
    Map<String, dynamic> data,
  ) {
    switch (type) {
      case NotificationCategory.messages:
        final matchId = data['matchId'] as String?;
        return matchId == null ? null : '/chat/$matchId';
      case NotificationCategory.newMatches:
        final matchId = data['matchId'] as String?;
        return matchId == null ? null : '/chat/$matchId';
      case NotificationCategory.newLikes:
      case NotificationCategory.superLikes:
      case NotificationCategory.topPicks:
        return '/likes';
      case NotificationCategory.weekendPlans:
        return '/plans';
      case NotificationCategory.safety:
      case NotificationCategory.account:
        return '/safety-center';
      case NotificationCategory.messageLikes:
      case NotificationCategory.profileActivity:
      case NotificationCategory.general:
        return null;
    }
  }

  // ---------------------------------------------------------------------
  // Tap handling / deep links
  // ---------------------------------------------------------------------

  NotificationTapHandler? _tapHandler;

  /// Registers the navigation callback. Called once at startup; the handler is
  /// intentionally a plain callback rather than a GoRouter reference so the
  /// service stays testable and the router stays the single navigation owner.
  void setTapHandler(NotificationTapHandler handler) => _tapHandler = handler;

  void _onTap(NotificationResponse response) =>
      _dispatchTap(_destinationFromPayload(response.payload));

  /// Background taps arrive with no handler attached (the Dart handler is only
  /// registered from a running widget tree), so the destination is queued and
  /// replayed by the app once it registers one.
  static final List<NotificationDestination> _pendingTaps = [];

  static void _onBackgroundTap(NotificationResponse response) {
    // A tap from the tray with the app dead: the destination is queued and
    // replayed once the widget tree registers a handler.
    _pendingTaps.add(_destinationFromPayload(response.payload));
  }

  void _dispatchTap(NotificationDestination destination) {
    final handler = _tapHandler;
    if (handler == null) {
      _pendingTaps.add(destination);
      return;
    }
    handler(destination);
  }

  /// Drains taps that arrived before the widget tree was ready.
  ///
  /// A notification opened from the tray starts the activity before Flutter has
  /// registered a handler, so the destination is retained and replayed here.
  List<NotificationDestination> drainPendingTaps() {
    final drained = List<NotificationDestination>.from(_pendingTaps);
    _pendingTaps.clear();
    return drained;
  }

  static NotificationDestination _destinationFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) {
      return const NotificationDestination(route: '/home');
    }
    return NotificationDestination(route: payload);
  }

  // ---------------------------------------------------------------------
  // Display
  // ---------------------------------------------------------------------

  /// Notification ids already on screen, keyed by the dedupe key.
  ///
  /// A timestamp id (the previous implementation) collided whenever two
  /// notifications arrived in the same second, so the second one silently
  /// replaced the first. An FCM `messageId` / database row id is unique, so it
  /// is used when available and a random id otherwise.
  final Map<String, int> _activeIds = <String, int>{};

  int _nextId = 1000;

  int _idFor(String? dedupeKey) {
    if (dedupeKey == null || dedupeKey.isEmpty) {
      return _nextId++ + Random().nextInt(100000);
    }
    return _activeIds.putIfAbsent(dedupeKey, () => _nextId++);
  }

  /// Shows a notification if it is allowed.
  ///
  /// Returns false when a preference (or the OS permission) blocked it, so a
  /// caller can record "not delivered" rather than assuming it was.
  Future<bool> showNotification({
    required NotificationCategory type,
    required String title,
    required String body,
    String? payload,
    String? dedupeKey,
  }) async {
    if (!_initialized) await initialize();

    final preferences = NotificationPreferencesStore.instance.current;
    if (!preferences.isEnabled(type)) return false;

    final permissionGranted = await areNotificationsEnabled();
    if (!permissionGranted) return false;

    final id = _idFor(dedupeKey ?? '$type::$title::$body');

    final androidDetails = AndroidNotificationDetails(
      type.channelId,
      type.label,
      channelDescription: type.subtitle,
      importance: _importanceFor(type),
      priority: _priorityFor(_importanceFor(type)),
      playSound: preferences.sound && !preferences.silent,
      enableVibration: preferences.vibration,
      icon: '@drawable/weekend_notification_icon',
      color: const Color(0xFFFF4B72),
      colorized: true,
      // Messages carry private content; the rest is safe to show on a lock
      // screen. Android's own channel visibility setting can override this,
      // and the settings screen says so.
      visibility: type == NotificationCategory.messages
          ? NotificationVisibility.private
          : NotificationVisibility.public,
      groupKey: 'com.zypherlabs.weekend.${type.wireValue}',
      setAsGroupSummary: false,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(id, title, body, details, payload: payload);
    return true;
  }

  static Priority _priorityFor(Importance importance) {
    if (importance == Importance.max) return Priority.max;
    if (importance == Importance.high) return Priority.high;
    if (importance == Importance.defaultImportance) {
      return Priority.defaultPriority;
    }
    return Priority.low;
  }

  Future<void> cancelNotification(int id) => _notifications.cancel(id);

  Future<void> cancelAllNotifications() => _notifications.cancelAll();

  // ---------------------------------------------------------------------
  // Realtime (foreground) delivery
  // ---------------------------------------------------------------------

  RealtimeChannel? _notificationsChannel;
  StreamSubscription<AuthState>? _authSubscription;

  /// Subscribes to this device's user's `notifications` table.
  ///
  /// The previous version subscribed with `value: userId` where userId could be
  /// the literal string `'unauthenticated'`, which produced a channel nobody
  /// would ever fire on; and it was never cancelled, so every sign-out left a
  /// live subscription belonging to the previous account.
  Future<void> subscribeToNotifications() async {
    final client = SupabaseConfig.client;
    if (client == null) return;

    // Re-subscribe on every auth change: sign-out must stop the previous
    // user's stream, and sign-in must start the new one.
    _authSubscription?.cancel();
    _authSubscription = client.auth.onAuthStateChange.listen((state) {
      switch (state.event) {
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.tokenRefreshed:
          _resubscribe(state.session?.user.id);
          break;
        case AuthChangeEvent.signedOut:
          _teardownChannel();
          break;
        default:
          break;
      }
    });

    _resubscribe(client.auth.currentUser?.id);
  }

  void _resubscribe(String? userId) {
    if (userId == null || userId.isEmpty) {
      _teardownChannel();
      return;
    }
    final client = SupabaseConfig.client;
    if (client == null) return;

    _teardownChannel();
    _notificationsChannel = client
        .channel('notifications:$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: _handleRemoteNotification,
        )
        .subscribe();
  }

  void _teardownChannel() {
    _notificationsChannel?.unsubscribe();
    _notificationsChannel = null;
  }

  void _handleRemoteNotification(PostgresChangePayload payloadData) {
    final newRecord = payloadData.newRecord;
    final type = NotificationCategory.fromWire(newRecord['type'] as String?);
    final title = newRecord['title'] as String? ?? 'Weekend';
    final body = newRecord['body'] as String? ?? '';
    final data = newRecord['data'];
    final extra = data is Map
        ? Map<String, dynamic>.from(data)
        : const <String, dynamic>{};

    showNotification(
      type: type,
      title: title,
      body: body,
      payload: _payloadFor(type, extra) ?? extra['route'] as String?,
      // The row id is unique across inserts, so it is the correct dedupe key.
      dedupeKey: newRecord['id'] as String?,
    );
  }

  void dispose() {
    _teardownChannel();
    _authSubscription?.cancel();
    _authSubscription = null;
    _initialized = false;
  }
}

/// Background handler for FCM messages when the app is not in the foreground.
///
/// The OS displays a message that carries a `notification` block without any
/// Dart code running. A data-only message reaches this handler: nothing is
/// displayed here because `flutter_local_notifications` is not initialised in
/// the background isolate, which is a documented limitation — the server always
/// sends a notification block, so the tray is populated by Android itself.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Handling a background message: ${message.messageId}');
}
