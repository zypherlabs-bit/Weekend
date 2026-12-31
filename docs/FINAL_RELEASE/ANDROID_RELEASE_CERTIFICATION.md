# Weekend — Android Release Certification

**Execution date:** 2026-12-27  
**Package ID:** `com.zypherlabs.weekend`  
**Version:** 2.10.1 (versionCode 25)  
**Branch:** `remediation/backend-verification-account-deletion`  
**HEAD:** `291039d7b9104090390964f4c4cb84935903eac6`  
**Min SDK:** 24 / **Target SDK:** Flutter targetSdk  
**Compile SDK:** Flutter compileSdk

## Build configuration verified

- applicationId = `com.zypherlabs.weekend` (android/app/build.gradle.kts `defaultConfig`)
- versionCode = 25, versionName = 2.10.1 (from `flutter.versionCode`/`versionName` in pubspec)
- Release build type: `isMinifyEnabled = true`, `isShrinkResources = true`, ProGuard configured
- Signing: release `signingConfig` from gitignored `android/key.properties` → `android/weekend-release-keystore.jks`, alias `weekend-release-key`
- No debug signing fallback: the Gradle release signing guard throws unless key.properties is complete or `-PallowDebugSigning=true` is explicitly passed (not used)
- Supabase URL passed as both `--dart-define` and Gradle `-PSUPABASE_URL`; `-PPASSKEY_REQUIRE_RP_ID=true` (passkey RP ID derived from SUPABASE_URL host)
- No placeholder Supabase configuration in release; `SupabaseConfig.assertLiveConfigured()` throws in release mode if unconfigured/placeholder/loopback
- Firebase configured: `google-services.json` present (project `weekend-713ed`, package `com.zypherlabs.weekend`); `com.google.gms.google-services` Gradle plugin applied; all `WEEKEND_FIREBASE_*` values passed via `--dart-define` at build time (CI secrets + `.env`); never hardcoded in source
- Firebase Dart options read via `String.fromEnvironment('WEEKEND_FIREBASE_*')`; absent values throw at Firebase init (fail-closed)

## Artifacts produced

| Artifact | Path | Size | SHA-256 | Signed |
|---|---|---|---|---|
| Release APK | `build/app/outputs/flutter-apk/app-release.apk` | 109,505,729 B | `D55EE88A463DEDD3614D75A4FD8443361E26819144D3BCEA2FABDF774B310780` | Yes (v2, cert `15b2f91a…c2594`; built with Firebase defines) |
| Release AAB | `build/app/outputs/bundle/release/app-release.aab` | 87,632,678 B | `0F5338B46566E356E54088370B9B0E0782C4BDFC9582BF3A5350E4390F2FCFC6` | Yes (release keystore); `bundletool validate` OK; FCM included |

Artifacts are untracked, outside tracked source directories, and not committed. No upload to Google Play has been performed (separate authorization gate).

## Android release certification decision: GO (artifact)

The signed APK and AAB build successfully, are signed with the original release keystore identity, pass signature verification, and carry correct package/version metadata. Release-only configuration holds; no debug fallback.

**Note:** This certifies the *artifact* only. Physical-device smoke testing of the signed APK (Phase 10) is BLOCKED — no physical Android devices are connected (BLK-09).
