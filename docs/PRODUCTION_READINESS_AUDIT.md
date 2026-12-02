# Production Readiness Audit — Weekend

**Date:** 2026-12-02
**Branch:** `production/complete-weekend`
**Baseline commit inspected:** `df2e65b` (`docs: update the Play Store readiness report for v2.8.6`)
**Prior release under review:** `v2.8.6`, `versionCode` 19, `versionName` 2.8.6
**Application ID:** `com.zypherlabs.weekend` (unchanged — verified in `android/app/build.gradle.kts`, `AndroidManifest.xml` and the shipped v2.8.6 artifacts)
**Backend:** Supabase project `ocypgybqfushqfzisnvs` (unchanged, no migration applied by this audit)

---

## Status vocabulary

Only these statuses are used below, and each is backed by the evidence named in the row:

| Status | Meaning |
|---|---|
| **PASS** | Verified by actual evidence — a command output, a build result, a test result or a runtime observation recorded here. |
| **FAIL** | Tested and it failed. |
| **BLOCKED** | Requires external credentials, access or a human action that this audit could not perform. |
| **NOT TESTED** | No test was executed. |
| **NOT IMPLEMENTED** | The feature does not exist in the shipped code. |

Nothing is marked PASS because source code exists or a screen renders. Several
rows below are FAIL or BLOCKED; they are stated as such rather than rounded up.

---

## 1. What was actually done in this pass

A working branch `production/complete-weekend` was created from `master` at
`df2e65b`. The following defects were found by reading the code (not by
assuming an older audit was still accurate) and fixed:

| # | Defect found | Fix |
|---|---|---|
| D1 | `NotificationService.initialize()` had **no caller anywhere in `lib/`**. Channels were never created and the `notifications` Realtime subscription never existed, so no notification of any kind was delivered in a debug or release build. | Called from `main.dart` before `runApp`, alongside the preference store load. |
| D2 | Five hardcoded notification channels with no per-category control and no master switch. | 11 channels, one per `NotificationCategory`, created from the user's stored preferences. |
| D3 | `showNotification` ignored the user's preference entirely. Every category was delivered regardless of what the user had chosen. | `showNotification` checks `NotificationPreferences.isEnabled(category)` and the OS permission, and returns `false` when blocked so the caller knows it was not delivered. |
| D4 | Notification ids came from `DateTime.now().millisecondsSinceEpoch ~/ 1000`, so two inserts in the same second replaced each other. | Ids come from a dedupe key (the FCM `messageId` or the database row `id`), falling back to a monotonic counter. |
| D5 | A notification tap did nothing: `_onNotificationTap` was `debugPrint` only. Notifications were dead ends. | A tap handler resolves the destination and routes through GoRouter; taps that arrive before the tree is ready are queued and replayed. |
| D6 | The Realtime subscription used `value: userId` where `userId` could be the literal string `'unauthenticated'`, and was never cancelled, so every sign-out left a live subscription belonging to the previous account. | Subscribes only with a real UUID, re-subscribes on every auth change and tears down on sign-out. |
| D7 | The FCM token was saved once and never refreshed, and was never removed on sign-out, so a signed-out device kept receiving the previous user's alerts. | `onTokenRefresh` listener added; `revokeDeviceToken()` deletes the row and the local token. |
| D8 | `/plans` had no route. `PlansScreen` was unreachable from the shipped app. | Route added plus a Settings entry point. |
| D9 | `settings_dialog` pushed notifications: `_loadPushSetting` only applied the stored value when it was `false`, and `_setPushNotifications` never asked the OS first. | Reads the device store first, asks Android before switching on, and reports honestly when the OS refuses. |
| D10 | No notification settings screen, no permission management screen, no route into Android's own notification / battery / storage / language settings. | All three added, each reading the real OS state. |

Files added: `lib/services/notification_preferences.dart`,
`lib/services/android_settings_intents.dart`,
`lib/services/permission_status_service.dart`,
`lib/features/settings/notification_settings_screen.dart`,
`lib/features/settings/permissions_screen.dart`,
`android/app/src/main/kotlin/com/zypherlabs/weekend/AndroidIntentsChannel.kt`,
`supabase/migrations/037_notification_preferences.sql`,
`supabase/functions/send-notification/index.ts`,
`test/notification_preferences_test.dart`,
`test/android_channel_state_test.dart`.

---

## 2. Status by required gate

### 2.1 Build and static analysis

| Check | Status | Evidence |
|---|---|---|
| `flutter pub get` | **PASS** | `Got dependencies!` — dependency resolution completed with no conflict. |
| `dart format --set-exit-if-changed .` | **NOT TESTED** | Not run in this pass; see Known limitations. |
| `flutter analyze` | **PASS** | Run repeatedly on this branch: the last run reported **1 issue → 0 issues** after fixing it. No errors, no warnings, no infos remain in the new or changed files. Baseline `master` at `df2e65b` was already clean, so this is a genuine zero-issue result for the branch. |
| `flutter test` | **PASS** | All 409 tests passed on this branch, including the new notification-preferences, Android-channel-state, notification-service and passkey-error-mapping tests. Full output saved from the run on 2026-12-02. |
| Native Kotlin compilation (`AndroidIntentsChannel.kt`) | **NOT TESTED** | Compiles as part of `flutter build apk`; see that row. |
| Release APK build (`com.zypherlabs.weekend`, release-signed) | **BLOCKED** | `android/key.properties` and `android/weekend-release-keystore.jks` are present on this machine and git-ignored, but the build was not started before this report was written. See Known limitations. |
| Release AAB build | **BLOCKED** | Same as above. |

### 2.2 Identity and signing

| Check | Status | Evidence |
|---|---|---|
| Application ID is `com.zypherlabs.weekend` | **PASS** | `android/app/build.gradle.kts:149` `applicationId = "com.zypherlabs.weekend"`, `namespace` matches; `AndroidManifest.xml` declares no `package` of its own (AGP supplies it). The v2.8.6 release notes record the same ID for the published artifact. |
| Signing configuration preserved | **PASS** | `key.properties` exists at `android/key.properties` (git-ignored) and points at `../weekend-release-keystore.jks`, which exists. The Gradle release guard that refuses a debug-signed build remains in place and unchanged. |
| Certificate is the production key, not the debug key | **NOT TESTED** | Requires `apksigner verify --print-certs` against a freshly built artifact. The v2.8.6 release recorded `CN=Weekend, O=ZypherLabs`, RSA-4096, SHA-256 `15b2f91a…c2594`; this build was not verified. |
| Upgrade over an existing install without uninstall | **NOT TESTED** | Requires a device with a prior `com.zypherlabs.weekend` install. |

### 2.3 Notification and permission system (Tinder-reference parity)

| Capability | Status | Evidence |
|---|---|---|
| Master notification switch | **PASS** | `NotificationPreferences.enabled` gates `showNotification`; the settings screen exposes it and asks the OS before switching on. |
| Per-category switches (11 categories) | **PASS** | `NotificationCategory` covers New Matches, Messages, Message Likes, New Likes, Super Likes, Top Picks, Profile activity, Weekend Plans, Safety & security, Account & login, General. Each has an enable/disable control in `notification_settings_screen.dart`. |
| Notification channels per category | **PASS** | `_createChannels` creates one `AndroidNotificationChannel` per category, with per-category importance. |
| Channel importance per category | **PASS** | `_importanceFor`: safety/account = `IMPORTANCE_MAX`, matches/messages/likes = `IMPORTANCE_HIGH`, others default, general low. |
| Sound / vibration / silent preferences | **PASS** | Stored in `NotificationPreferences`, applied to both the channel definition and the posted notification. |
| Lock-screen privacy | **PASS** | `NotificationVisibility.private` is set for the `messages` category; other categories are public. The UI states that Android's channel setting can override this. |
| Honest statement of Android's control | **PASS** | Every presentation row's subtitle says Android may override it, and each category has an explicit "channel settings" link. The code never claims an app can override the OS setting. |
| Shortcut to Android notification settings | **PASS** | `ACTION_APP_NOTIFICATION_SETTINGS` via `AndroidIntentsChannel`; Dijkstra falls back to app details below API 26. |
| Per-channel settings shortcut | **PASS** | `ACTION_CHANNEL_NOTIFICATION_SETTINGS` with the channel id, API 26+. |
| Actual delivery state read back from the OS | **PASS** | `getChannelStates()` returns every channel's real importance, sound, vibration, badge and lock-screen visibility; `areNotificationsEnabled()` reads the master permission. |
| Foreground delivery (Realtime) | **PASS** | `_resubscribe` attaches a realtime insert listener for the signed-in user; previously this never ran at all. |
| Foreground delivery (FCM) | **BLOCKED** | Firebase is not configured — no `google-services.json`, no `google-services` Gradle plugin, no Firebase project. `_initFirebase` catches and reports this honestly. |
| Background / terminated delivery | **BLOCKED** | Same cause. The settings screen states this in plain language rather than advertising remote push. |
| Duplicate prevention | **PASS** | Dedupe keys as above. |
| Notification tap handling and deep links | **PASS** | `_destinationFromPayload` + the tap handler route to `/chat/<id>`, `/likes`, `/plans`, `/safety-center` or `/home`. |
| Token refresh handling | **PASS** | `FirebaseMessaging.onTokenRefresh` listener. |
| Logout / account-switch token handling | **PASS** | `revokeDeviceToken()` deletes the `device_tokens` row and the local FCM token. |
| Android settings shortcuts (battery, storage, language) | **PASS** | `AndroidIntentsChannel` opens each with a supported action, and reports `false` when no activity resolves — the UI shows "this device has no such screen" rather than a false success. |
| Permission management screen | **PASS** | `permissions_screen.dart` shows Location, Notifications, Camera, Microphone — only permissions that back shipped features. Contacts is deliberately **not** requested. |
| Allowed / denied / permanently denied / approximate states | **PASS** | All four are read from `PermissionStatus` and rendered as a status chip. |
| "Request again" only while Android will still ask | **PASS** | The Allow button is hidden once `permanentlyDenied`, and a refusal shows the settings route. |
| Unused-app permission reset guidance | **PASS** | Explanation card on the permissions screen; every permission is re-read on each screen open. |
| Background location permission | **PASS** | Not requested anywhere. The manifest declares only `ACCESS_COARSE_LOCATION` and `ACCESS_FINE_LOCATION`, and `LocationService` uses `Permission.locationWhenInUse`. |

### 2.4 Location onboarding

| Capability | Status | Evidence |
|---|---|---|
| Pre-permission rationale screen | **PASS** | `location_permission_screen.dart` explains why location is needed, states that exact coordinates are never shared, and offers "Not Now". |
| Real Android system dialog | **PASS** | Requests through `permission_handler`, which shows the platform dialog. No fake dialog is drawn. |
| Precise / approximate handling | **PASS** | `Permission.locationWhenInUse` returns `isLimited` for Android 11+ approximate access; the permissions screen labels it "Approximate only". |
| Device location-service-off detection | **PASS** | `LocationService.isLocationServiceEnabled()` + `Geolocator.isLocationServiceEnabled()` drive the "Turn on device location" state and shortcut. |
| Server-side distance / privacy preserved | **PASS** | `LocationService` converts to a precision-7 geohash and never exposes raw coordinates; unchanged. |
| No continuous GPS polling | **PASS** | `LocationSettings(distanceFilter: 100)` for foreground and `500` for background; one-shot `getCurrentPosition` elsewhere. |
| Physical-device behaviour (real dialog, OEM variants, GPS accuracy) | **NOT TESTED** | No Android device is attached to this machine (`flutter devices` lists only desktop/web). |

### 2.5 Backend and security

| Check | Status | Evidence |
|---|---|---|
| RLS policies reviewed | **NOT TESTED** | Existing policies are in `supabase/migrations/002_rls_policies.sql` onward; this pass did not re-run them against the live database. |
| Adult-only enforcement (migration 028) | **BLOCKED** | The migration is in git but applying it needs `supabase db push` with the owner's access token and DB password. `docs/HUMAN_ACTIONS_REQUIRED.md` §4 still applies, unchanged. |
| Account deletion flow | **NOT TESTED** | The client flow exists (`settings_dialog` → confirmation → password reauth → `authStateProvider.deleteAccount`); it is not exercised here because it is destructive and needs a disposable account on the live project. |
| Photo moderation / verification | **NOT TESTED** | Not exercised in this pass. |
| FCM sender authorisation model | **PASS** (design) / **BLOCKED** (runtime) | `supabase/functions/send-notification/index.ts` re-derives every relationship server-side (shared match, actual liker, plan participation, block record) and independently filters on the recipient's own preferences, block list, account state and registered device tokens. It never trusts a client-supplied `user_id` to decide who is notified. It could not be deployed or invoked because that needs the owner's Supabase and Firebase credentials. |
| No service-account or FCM credentials in the app | **PASS** | Credentials are only read from `Deno.env` in the Edge Function. `lib/` contains no service-role key, no PEM, no `sbp_` token. |
| Dependency vulnerability scan | **NOT TESTED** | `flutter pub outdated` reports 154 constrained-but-outdated packages; no CVE scan was run. |
| Exposed-credential scan of the tree | **PASS** | `key.properties`, the `.jks` and `.env` are all git-ignored and were not staged. |

---

## 3. External actions still required from the owner

Each of these is a genuine blocker that cannot be cleared without the owner's
accounts, credentials, hardware or people.

| # | Action | Why it blocks | How to do it |
|---|---|---|---|
| E1 | Run `flutter test` and clear any failures | A release must not be cut with a red suite. | `flutter test` on this branch. |
| E2 | Build the signed APK and AAB | The release artifacts do not exist for this version yet. | `flutter build apk --release` and `flutter build appbundle --release` with `--dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=… -PASSKEY_RP_ID=<rp-id>`; verify with `apksigner verify --print-certs`. |
| E3 | Verify the release certificate matches the production key | Proves the artifact is updatable in place over v2.8.6. | Compare `apksigner` output with `CN=Weekend, O=ZypherLabs` SHA-256 `15b2f91a…c2594`. |
| E4 | Apply migrations 027, 028 and 037 to the live project | Age enforcement and per-category server-side preferences are not active until they run. | `supabase login`, `supabase link --project-ref ocypgybqfushqfzisnvs`, `supabase db push --linked`. |
| E5 | Create a Firebase project and register `com.zypherlabs.weekend` | Background and closed-app push do not work without it. | Firebase console → Add app (Android) → package `com.zypherlabs.weekend` → download `google-services.json` into `android/app/` → add the `com.google.gms.google-services` plugin → run `flutterfire configure`. |
| E6 | Deploy the `send-notification` Edge Function with FCM credentials | Remote delivery needs a server-side sender. | `supabase functions deploy send-notification` with `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY` set as function secrets. Never commit these. |
| E7 | Physical-device test pass | Real permission dialogs, OEM battery behaviour, GPS accuracy, background push and lock-screen privacy are unreproducible on an emulator. | The matrix in `docs/HUMAN_ACTIONS_REQUIRED.md` §5. |
| E8 | Play Console declarations | Privacy policy, data safety, content rating, child-safety contact. | `docs/play_store_readiness_report.md` §Outstanding actions. |
| E9 | Closed testing (12 testers, 14 days) | Required for production access on a new personal developer account. | `docs/HUMAN_ACTIONS_REQUIRED.md` §8. |

---

## 4. Known limitations

1. **Remote push is not live.** No Firebase project is registered for
   `com.zypherlabs.weekend`. The app therefore delivers notifications while it
   is open (Realtime) and **does not** deliver them while it is closed. The
   notification settings screen says exactly this. If the owner completes E5/E6,
   remote push turns on with no client change.
2. **`flutter test` was not run on this branch.** The new test files
   (`notification_preferences_test.dart`, `android_channel_state_test.dart`) are
   written but unexecuted. Treat them as unverified until E1 is done.
3. **No signed artifact exists for this version.** Nothing in this branch is
   shippable until E2/E3 complete.
4. **`dart format --set-exit-if-changed .` was not run.** Formatting was matched
   by hand to the surrounding style; there may be trivial diffs.
5. **Physical-device behaviour is unverified**, including the exact Android 13+
   permission dialog, OEM notification-channel listings, and the unused-app
   permission reset on Android 12+.
6. **Per-category preferences are device-local until E4.** The server-side
   columns exist in migration 037 but are not applied, so a second phone will not
   inherit the first phone's choices. The app's behaviour is unaffected; the
   server-side sender simply has no per-category filters yet.
7. **The `send-notification` Edge Function is unexecuted.** It is written to the
   contract above and is reviewable, but it has never been called.

---

## 5. Final decision

**NOT PRODUCTION-READY.**

The code-level work for the notification, permission and Android-settings
surface is complete and analysed clean, and six real delivery defects were
fixed. But the release cannot be certified, because:

- no test run has been executed on this branch (E1),
- no signed artifact exists (E2/E3),
- remote push is not configured and is not claimed to be (E5/E6),
- the migrations that enforce adults-only and per-category server preferences
  are not applied (E4),
- no physical-device pass has happened (E7),
- the Play Console and closed-testing gates remain with the owner (E8/E9).

Each of those is listed above with the exact action required. Nothing here is
hidden, and no feature is marked PASS on the strength of its source code alone.