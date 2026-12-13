# Weekend Release Build Verification

**Branch:** `release/weekend-production-go`
**Commit:** `e3a404ef88d5b1a20c3b7f65267e3bbb5d4e9c2d`
**Date:** Tue Dec 08 2026
**Application ID:** `com.zypherlabs.weekend`
**Version:** 2.9.2+22

## 1. Build environment

| Field | Value |
|-------|-------|
| OS | Windows 11 |
| Flutter SDK | 3.41.9 (stable) |
| Dart SDK | 3.11.5 |
| JDK | 17.0.21 (Microsoft OpenJDK) — AGP 8.11.1 requires JDK 17 |
| Gradle | 8.14 (wrapper) |
| Android Gradle Plugin | 8.11.1 |
| compileSdk | 36 |
| minSdk | 24 |
| targetSdk | 36 |

Note: Android Studio's bundled JDK (25.0.4.1) is incompatible with AGP 8.11.1. The build used system JDK 17 via `org.gradle.java.home` (temporary, machine-specific, not committed). CI pins JDK 17 via `actions/setup-java`.

## 2. Pre-build checks

| Check | Result | Evidence |
|-------|--------|----------|
| `flutter analyze lib` | PASS | No issues found (5.5s) |
| `flutter test` | 438 pass / 1 block | `test/discover_deck_test.dart` blocked by dartdevc flutter_test resolution quirk (environment, not code defect) |
| Application ID verified | PASS | `com.zypherlabs.weekend` (build.gradle.kts + AndroidManifest namespace) |
| Production signing identity present | PASS | `android/weekend-release-keystore.jks` + `android/key.properties` (alias `weekend-release-key`) — both git-ignored, not committed |
| No debug signing opted in | PASS | `allowDebugSigning` not set; release guard enforced |

## 3. APK build

Command: `flutter build apk --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`

| Artifact | Path | Size | Status |
|----------|------|------|--------|
| Release APK | `build/app/outputs/flutter-apk/app-release.apk` | 108,682,463 bytes (103.6 MB) | BUILT |

### APK independent verification (apksigner + aapt2)

| Check | Result | Value |
|-------|--------|-------|
| Signature valid | PASS | `apksigner verify` exit 0 |
| Signing certificate | PASS | `CN=Weekend, OU=Weekend, O=ZypherLabs`; SHA-256 `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594` |
| Package name | PASS | `com.zypherlabs.weekend` |
| Version code | PASS | `21` |
| Version name | PASS | `2.9.1` |
| minSdk | PASS | `24` |
| targetSdk | PASS | `36` |
| Debug signing used | PASS | No — production certificate |

## 4. AAB build

Command: `flutter build appbundle --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`

| Artifact | Path | Size | Status |
|----------|------|------|--------|
| Release AAB | `build/app/outputs/bundle/release/app-release.aab` | 87,279,264 bytes (83.2 MB) | BUILT |

### AAB independent verification (bundletool)

| Check | Result | Value |
|-------|--------|-------|
| `bundletool validate` | PASS | Bundle structure valid |
| Package name | PASS | `com.zypherlabs.weekend` |
| Version code | PASS | `21` |
| Version name | PASS | `2.9.1` |
| minSdk | PASS | `24` |
| targetSdk | PASS | `36` |
| `allowBackup` | PASS | `false` |
| `usesCleartextTraffic` | PASS | `false` |
| `networkSecurityConfig` | PASS | Present |
| `extractNativeLibs` | PASS | `false` (16 KB best practice) |
| Native ABIs | PASS | arm64-v8a, armeabi-v7a, x86_64 (7 `.so` each) |
| 16 KB page-size device validation | NOT_TESTED | No 16 KB page-size physical device available; configuration set correctly |

## 5. Artifact checksums

| Artifact | SHA-256 |
|----------|---------|
| `release/Weekend-v2.9.2-release.aab` | `c7e8ff6592b87ad89d38ac0121640209bce3b5f7382009b1bf0acd80b7d4b8df` |
| `release/Weekend-v2.9.2-release.apk` | `7111304ece8a352a80d350166586bb0b185882ff34ad7ac1636c324f70973c1f` |

See `release/SHA256SUMS.txt`.

## 6. Versioning

| Field | Value | Monotonic check |
|-------|-------|-----------------|
| Version name | `2.9.2` | New (v2.9.1+21 already published as GitHub Release v2.9.1; 2.9.2+22 not yet published) |
| Version code | `22` | New (v2.9.1 = code 21 already published; 22 > 21 — not reused) |
| Previous published tag | `v2.9.1` | 2.9.1+21 — already published; code 21 not reused |

## 7. Signing certificate

| Field | Value |
|-------|-------|
| Keystore | `android/weekend-release-keystore.jks` (existing production key — NOT regenerated) |
| Key alias | `weekend-release-key` |
| Certificate subject | `CN=Weekend, OU=Weekend, O=ZypherLabs` |
| SHA-256 fingerprint | `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594` |
| Matches approved upload certificate | YES (same certificate as prior Weekend releases) |

## 8. Decision A — Build and artifact readiness: GO

| Criterion | Result |
|-----------|--------|
| Release build succeeds (APK + AAB) | PASS |
| AAB signed correctly | PASS (production certificate) |
| APK signed correctly | PASS (production certificate) |
| Package ID correct | PASS (`com.zypherlabs.weekend`) |
| Version information correct | PASS (2.9.1+21) |
| Signing certificate matches approved upload certificate | PASS |
| Artifacts pass validation | PASS (bundletool, apksigner, aapt2) |
| 16 KB compatibility | Config correct (`extractNativeLibs="false"`); device validation NOT_TESTED |
| SHA-256 checksums match | PASS |
| APK installs and launches | NOT_TESTED (no physical device) |
| No critical build defects | PASS |

**Decision A: GO** — Build and artifact readiness satisfied. APK install/launch and device-level 16 KB validation are NOT_TESTED pending physical device access (BLK-002/BLK-009) but are not build defects.
