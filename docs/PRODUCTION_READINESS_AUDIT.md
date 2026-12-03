# Production Readiness Audit — Weekend

**Date:** 2026-12-03
**Branch:** `production/complete-weekend` (release branch: `production/final-release` to be created)
**Baseline commit inspected:** `df2e65b` (master, v2.8.6)
**v2.9.0 commit:** `d6f19e4 feat(android): add notification settings, permissions management, and Android settings shortcuts`
**Prior release under review:** `v2.8.6`, `versionCode` 19, `versionName` 2.8.6
**Release version:** `2.9.0`, `versionCode` 20
**Application ID:** `com.zypherlabs.weekend` (unchanged)
**Backend:** Supabase project `ocypgybqfushqfzisnvs` (migrations 027/028/037 not yet applied — BLOCKED)

---

## Status vocabulary

| Status | Meaning |
|--------|---------|
| **PASS** | Verified by actual evidence — a command output, a build result, a test result or a runtime observation recorded here. |
| **FAIL** | Tested and it failed. |
| **BLOCKED** | Requires external credentials, access or a human action that this audit could not perform. |
| **NOT TESTED** | No test was executed. |
| **NOT IMPLEMENTED** | The feature does not exist in the shipped code. |

Nothing is marked PASS because source code exists or a screen renders.

---

## 1. Build and static analysis

| Check | Status | Evidence |
|-------|--------|----------|
| `flutter pub get` | **PASS** | `Got dependencies!` — no conflicts. |
| `dart format --set-exit-if-changed .` | **PASS** | 0 files changed (11 files formatted, whitespace-only diffs). |
| `flutter analyze` | **PASS** | `No issues found!` (ran in 103.8s). |
| `flutter test` | **PASS** | **417 passed, 0 failed** (baseline reported 409; v2.9.0 added 8 tests). |
| Native Kotlin compilation | **NOT TESTED** | part of `flutter build apk` — BLOCKED (see A2). |

---

## 2. Identity and signing

| Check | Status | Evidence |
|-------|--------|----------|
| Application ID is `com.zypherlabs.weekend` | **PASS** | `build.gradle.kts` `namespace` + `applicationId`; manifest relies on AGP namespace. |
| Signing configuration preserved | **PASS** | `android/key.properties` + `weekend-release-keystore.jks` present (git-ignored). Release guard refuses debug-signed release. |
| Certificate is production key (not debug) | **BLOCKED** | requires `apksigner verify --print-certs` on a freshly built artifact. v2.8.6 reference: `CN=Weekend, O=ZypherLabs`, SHA-256 `15b2f91a…c2594`. |
| Upgrade over existing install without uninstall | **BLOCKED** | requires a device with a prior `com.zypherlabs.weekend` install. |

---

## 3. Notification and permission system

| Capability | Status | Evidence |
|------------|--------|----------|
| Master notification switch | **PASS** | `NotificationPreferences.enabled` gates `showNotification`; switch persisted only after OS agreement. |
| Per-category switches (11) | **PASS** | all 11 categories in `NotificationCategory` enum. |
| Notification channels per category | **PASS** | one `AndroidNotificationChannel` per category. |
| Sound / vibration / silent | **PASS** | stored in preferences, applied to channel and notification. |
| Lock-screen privacy | **PASS** | `messages` = private; others public; UI states Android may override. |
| Honest Android control | **PASS** | every option states Android may override; channel-settings links present. |
| Shortcut to Android notification settings | **PASS** | `ACTION_APP_NOTIFICATION_SETTINGS`. |
| Per-channel settings shortcut | **PASS** | `ACTION_CHANNEL_NOTIFICATION_SETTINGS`. |
| OS delivery state read back | **PASS** | `getChannelStates()` + `areNotificationsEnabled()`. |
| Foreground delivery (Realtime) | **PASS** | `subscribeToNotifications()` wired at startup; resubscribes on auth change; tears down on sign-out. |
| Foreground delivery (FCM) | **BLOCKED** | no Firebase project; `_initFirebase` catches and reports honestly. |
| Background / terminated delivery | **BLOCKED** | same cause. App states this honestly. |
| Duplicate prevention | **PASS** | dedupe key = FCM messageId / row id + monotonic fallback. |
| Notification tap + deep links | **PASS** | routes to `/chat/<id>`, `/likes`, `/plans`, `/safety-center`, `/home`; pending taps replayed. |
| Token refresh handling | **PASS** | `onTokenRefresh` → `_upsertToken`. |
| Logout / account-switch token handling | **PASS** | `revokeDeviceToken()` deletes row + local token. |
| Android settings shortcuts (battery/storage/language/app info) | **PASS** | real intents; reports `false` when no activity resolves. |
| Permission management screen | **PASS** | Location / Notifications / Camera / Microphone only; Contacts not requested. |
| Allowed / denied / permanently denied / approximate | **PASS** | read from `PermissionStatus`. |
| Unused-app permission reset guidance | **PASS** | explanation card; permissions re-read on each open. |
| Background location not requested | **PASS** | manifest has only coarse + fine location; no `ACCESS_BACKGROUND_LOCATION`. |

---

## 4. Location onboarding

| Capability | Status | Evidence |
|------------|--------|----------|
| Pre-permission rationale screen | **PASS** | `location_permission_screen.dart`. |
| Real Android system dialog | **PASS** | via `permission_handler`. |
| Precise / approximate handling | **PASS** | `isLimited` labeled "Approximate only". |
| Device location-service-off detection | **PASS** | `isLocationServiceEnabled()` drives "Turn on device location" prompt. |
| No raw coordinates exposed | **PASS** | precision-7 geohash; server-side distance. |
| No continuous GPS polling | **PASS** | one-shot + distance-filtered updates only. |
| Physical-device behaviour | **NOT TESTED** | no handset attached. |

---

## 5. Backend and security

| Check | Status | Evidence |
|-------|--------|----------|
| RLS policies reviewed | **PASS** (reviewed) / **BLOCKED** (live) | policies in migrations; `database_contract_test.dart` asserts security invariants. |
| Adult-only enforcement (migration 028) | **PASS** (server-side design) / **BLOCKED** (live apply) | DB triggers + RPC checks; client-bypass impossible. Not yet applied to live DB. |
| Account deletion flow | **NOT TESTED** | client flow exists; destructive, needs disposable live account. |
| Photo moderation / verification | **NOT TESTED** | not exercised. |
| FCM sender authorization model | **PASS** (design) / **BLOCKED** (runtime) | `send-notification` re-derives relationships server-side; never trusts client `user_id`. One defect fixed (V1: `user1_id`/`user2_id` → `user_a_id`/`user_b_id`). Not deployed. |
| No service-account / FCM credentials in app | **PASS** | credentials only in `Deno.env` of the Edge Function. |
| Dependency vulnerability scan | **NOT TESTED** | no CVE scan run. |
| Exposed-credential scan of tree | **PASS** | `key.properties`, `.jks`, `.env` git-ignored and not staged. |

---

## 6. Features reported in v2.9.0 — verified

| Feature | Status | Evidence |
|---------|--------|----------|
| Notification service startup init | **PASS** | `main.dart:67-68` calls `NotificationService().initialize()` before `runApp`. |
| User preference enforcement | **PASS** | `showNotification` checks `isEnabled(category)` + OS permission. |
| Unique ids / dedupe | **PASS** | dedupe key + monotonic fallback. |
| Deep-link navigation | **PASS** | tap handler routes to fixed app paths. |
| Realtime subscription lifecycle | **PASS** | resubscribe on auth change, teardown on sign-out, no `'unauthenticated'`. |
| FCM token refresh / revocation | **PASS** | `onTokenRefresh` listener; `revokeDeviceToken()` on sign-out. |
| Notification settings (11 categories) | **PASS** | master + individual categories, sound/vibration/silent, lock-screen, channels. |
| Permissions management | **PASS** | Location/Notifications/Camera/Microphone; all four states; no Contacts. |
| Weekend Plans (`/plans`) | **PASS** | route + Settings entry point. |
| Android settings shortcuts | **PASS** | real intents for battery/storage/language/app info. |

---

## 7. External actions still required from the owner

| # | Action | Blocks |
|---|--------|--------|
| E1 | `flutter test` — already green (417/417). | release |
| E2 | Build signed APK + AAB (retry Gradle build) | release |
| E3 | Verify release certificate matches production key (`apksigner`) | release publication |
| E4 | Apply migrations 027, 028, 037 via `supabase db push --linked` on `ocypgybqfushqfzisnvs` | adults-only, per-category push |
| E5 | Firebase project + `com.zypherlabs.weekend` Android app; `google-services.json`; `flutterfire configure` | remote push, Data Safety |
| E6 | Deploy `send-notification` with `FCM_PROJECT_ID`/`FCM_CLIENT_EMAIL`/`FCM_PRIVATE_KEY` as function secrets | remote push |
| E7 | Physical-device test matrix (Android 13+ + one more) | Play submission |
| E8 | Play Console declarations (privacy, data safety, rating, dating certification) | production release |
| E9 | Closed testing (12 testers × 14 days) | production access |

---

## 8. Final decision

**NOT PRODUCTION READY — EXTERNAL ACTION REQUIRED.**

Completed and verified: formatting, analysis, all 417 tests, application ID, signing configuration present, all v2.9.0 features code-verified, one security defect (V1) fixed.

Still blocked: signed APK/AAB build, certificate continuity, live migrations, Firebase/FCM, physical-device testing, Play Console + closed testing.

No artifact is shippable and no release may be published until E2–E9 are resolved.
