# Notification Test Report — Weekend v2.9.0

**Application ID:** `com.zypherlabs.weekend`
**Version:** 2.9.0+20

---

## 1. Unit / widget test results (executed — PASS)

`flutter test` ran **417 tests, 0 failed**, including:

- `test/notification_preferences_test.dart` (191 lines)
- `test/notification_service_test.dart`
- `test/android_channel_state_test.dart`

These cover: per-category persistence, master switch, `isEnabled`, `fromStorage`/`toStorage`, channel state read-back, and the notification service behaviour contracts.

---

## 2. Code-verified behaviour (PASS — by inspection + tests)

| Capability | Status | Evidence |
|------------|--------|----------|
| Startup initialisation | PASS | `main.dart:67-68` loads preferences then calls `NotificationService().initialize()` before `runApp`; `NotificationService.initialize()` was previously never called (defect D1 fixed). |
| Master preference | PASS | `NotificationPreferences.enabled` gates `showNotification` (line 490); `requestPermission` persists `enabled` only after `areNotificationsEnabled()` confirms OS agreement (lines 227-230). |
| 11 per-category switches | PASS | `NotificationCategory` enum covers all 11: New Matches, Messages, Message Likes, New Likes, Super Likes, Top Picks, Profile activity, Weekend Plans, Safety & Security, Account & Login, General (`notification_preferences.dart:10-33`). |
| Per-category Android channel | PASS | `_createChannels` creates one `AndroidNotificationChannel` per category (`notification_service.dart:178-197`). |
| Sound / vibration / silent | PASS | Stored in `NotificationPreferences`; applied to channel (`playSound`, `enableVibration`) and to `AndroidNotificationDetails` (`sound`, `enableVibration`). |
| Lock-screen privacy | PASS | `messages` category → `NotificationVisibility.private`; others public; UI states Android may override (`notification_service.dart:511-513`). |
| Honest Android control | PASS | Every presentation row states Android may override; each category has a channel-settings link; code never claims to override OS. |
| Notification settings shortcut | PASS | `ACTION_APP_NOTIFICATION_SETTINGS` via `AndroidSettingsIntents`; per-channel `ACTION_CHANNEL_NOTIFICATION_SETTINGS`. |
| OS delivery state read back | PASS | `getChannelStates()` + `areNotificationsEnabled()` read real channel state. |
| Foreground Realtime delivery | PASS | `subscribeToNotifications()` attaches insert listener for signed-in user; tears down on sign-out, re-subscribes on auth change; never subscribes with `'unauthenticated'`. |
| Dedupe / unique ids | PASS | ids from dedupe key (FCM messageId / row id) + monotonic fallback (`_idFor`, `_activeIds`). |
| Tap handling / deep links | PASS | `_destinationFromPayload` + tap handler routes to `/chat/<id>`, `/likes`, `/plans`, `/safety-center`, `/home`; pending taps replayed once tree ready. |
| FCM token refresh | PASS | `onTokenRefresh` listener → `_upsertToken`. |
| Logout / account-switch token handling | PASS | `revokeDeviceToken()` deletes `device_tokens` row + local FCM token + clears device id. |
| Android settings shortcuts (battery/storage/language/app info) | PASS | `AndroidIntentsChannel` opens real intents; reports `false` when no activity resolves. |
| Permissions screen (Location/Notifications/Camera/Microphone) | PASS | only shipped-feature permissions; Contacts not requested; allowed/approximate/denied/blocked states read from `PermissionStatus`; unused-app reset explanation card. |
| `/plans` reachable | PASS | `GoRoute(path: '/plans')` in `app_router.dart` + Settings entry point. |

---

## 3. BLOCKED — requires Firebase project + physical device

| Item | Blocker |
|------|---------|
| FCM background / terminated delivery | No Firebase project registered for `com.zypherlabs.weekend` (A5). `_initFirebase` catches and reports honestly; app degrades to foreground-only. |
| Notification while app closed | Same cause. |
| Physical-device notification matrix | No handset attached (A6). |
| `send-notification` Edge Function invocation | No live Supabase/Firebase credentials; function written but not deployed/invoked. |

**Remote push is not advertised as working in this release.** The notification settings screen states foreground-only delivery in plain language.
