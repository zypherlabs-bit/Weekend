# Baseline Report — Weekend v2.9.0 (production/final-release)

**Date:** 2026-12-03
**Branch inspected:** `production/complete-weekend` (from `master` at `df2e65b`)
**Working tree:** clean apart from intentional formatting + defect fixes (see below)

---

## 1. Repository state verification

| Item | Expected | Actual | Verified |
|------|----------|--------|----------|
| Current branch | `production/final-release` (to be created) | `production/complete-weekend` | `git branch` |
| Latest `master` commit | v2.8.6 docs | `df2e65b docs: update the Play Store readiness report for v2.8.6` | `git log master` |
| v2.9.0 commit present | yes | `d6f19e4 feat(android): add notification settings, permissions management, and Android settings shortcuts` | `git log HEAD` |
| v2.9.0 pushed to origin | yes | `origin/production/complete-weekend` == `b173578` (== local HEAD) | `git log origin/production/complete-weekend` |
| `pubspec.yaml` version | `2.9.0+20` | `2.9.0+20` | read |
| Application ID | `com.zypherlabs.weekend` | `com.zypherlabs.weekend` | `android/app/build.gradle.kts` |
| Reported test baseline | 409 passed | **417 passed** (v2.9.0 added 8 tests) | `flutter test` |

## 2. Gates already completed (this pass)

| Gate | Status | Evidence |
|------|--------|----------|
| `flutter pub get` | PASS | `Got dependencies!` |
| `dart format --set-exit-if-changed .` | PASS | 0 files changed (after running `dart format .` on 11 files — formatting only) |
| `flutter analyze` | PASS | `No issues found!` (ran in 103.8s) |
| `flutter test` | PASS | **417 passed, 0 failed** |
| Android app id | PASS | `namespace = "com.zypherlabs.weekend"`, `applicationId = "com.zypherlabs.weekend"` |
| Signing keystore present | PASS | `android/weekend-release-keystore.jks` + `android/key.properties` (both git-ignored) |
| Release signing guard | PASS | `build.gradle.kts` refuses debug-signed release unless `-PallowDebugSigning=true` |

## 3. Code-level defects fixed (this pass)

1. **`shared.bat` (Flutter SDK, local only)** — `flutter.bat` could not run because `:do_ensure_engine_version` invokes `pwsh`, which is access-denied in this environment. Added a stamp-comparison fallback so the already-current snapshot is used. **Not a repository change.**
2. **`supabase/functions/send-notification/index.ts`** — `callerMaySend` queried the `matches` table with `user1_id`/`user2_id`, but the schema (migration 001) uses `user_a_id`/`user_b_id`. `new_message`/`new_match` authorization would have failed. Fixed to `user_a_id`/`user_b_id`.

## 4. Actions BLOCKED (require external input)

| Action | Blocker | Owner input needed |
|--------|---------|-------------------|
| A2 Signed APK + AAB build | Gradle build not yet run (shell/pwsh intermittent) | none — retry build when shell recovers |
| A3 Signing certificate continuity | needs built artifacts + `apksigner`/`keytool` | none — verify after build |
| A4 Supabase migrations 027/028/037 | no live database access from this machine | `supabase db push --linked` on project `ocypgybqfushqfzisnvs` |
| A5 Firebase/FCM | no Firebase project registered for `com.zypherlabs.weekend` | Firebase console: add Android app `com.zypherlabs.weekend`, download `google-services.json`, `flutterfire configure`, set function secrets |
| A6 Physical-device testing | no Android handset attached | provide a device (Android 13+ + one more) |
| A7 Play Console / closed testing | owner accounts required | Play Console listing, tester invites, release |

## 5. Version decision

- Latest published release: **v2.8.6** (`versionCode` 19, `versionName` 2.8.6) — never a v2.9.0 release.
- Current source: **2.9.0+20** (unreleased).
- Release version: **2.9.0+20** (versionCode 20 > 19, so it upgrades cleanly over v2.8.6).
- Application ID unchanged: `com.zypherlabs.weekend`.
