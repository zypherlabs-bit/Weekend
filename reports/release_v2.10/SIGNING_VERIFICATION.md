# Release signing verification — Weekend v2.10.0 (24)

**Date:** 2026-12-14
**Branch:** `release/staging-live-verification-v2.10.0`
**Artifacts:**
- `release/Weekend-v2.10.0-release.aab`
- `release/Weekend-v2.10.0-release.apk`

## Signing identity

| Check | Result |
|---|---|
| Keystore | `android/weekend-release-keystore.jks` (git-ignored), alias `weekend-release-key` |
| Certificate subject | `CN=Weekend, OU=Weekend, O=ZypherLabs, L=Unknown, ST=Unknown, C=US` |
| SHA-256 | `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594` |
| SHA-1 | `A437062718FF6D7BE309D93518937797F933417D` |
| Same identity as v2.9.3 APK | Yes (`apksigner --print-certs` on `release/Weekend-v2.9.3-release.apk`) |
| Debug key used | No |

## Commands and results

| Check | Command | Result |
|---|---|---|
| APK signature | `apksigner verify --verbose --print-certs app-release.apk` | **Verifies**; v2 scheme true; cert SHA-256 matches |
| AAB signature | `jarsigner -verify app-release.aab` | **jar verified** |
| AAB validation | `bundletool validate --bundle app-release.aab` | **exit 0** |
| AAB manifest | `bundletool dump manifest --bundle ...` | `com.zypherlabs.weekend`, `versionCode=24`, `versionName=2.10.0`, minSdk 24, targetSdk 36 |
| APK metadata | `aapt2 dump badging app-release.apk` | package `com.zypherlabs.weekend`, code `24`, name `2.10.0` |
| WebAuthn RP ID | `aapt2 dump xmltree --file AndroidManifest.xml` | `ocypgybqfushqfzisnvs.supabase.co` |
| Backup | same | `allowBackup=false` |
| Cleartext | same | `usesCleartextTraffic=false`, network security config present |
| Install | `adb install -r` on Android 16 emulator | Success |
| Launch | `adb shell monkey -p com.zypherlabs.weekend ...` | `MainActivity` top-resumed; no fatal exception in the crash buffer |

## SHA-256

```
2126972496480B93A56D2E36308223D576FB13A128D130CB56746F8916D76303  Weekend-v2.10.0-release.aab
B435F05F0CD0641D8B5890E4401C704CCBD07A1CA517EB53B03D61817BE1AD70  Weekend-v2.10.0-release.apk
```

## Not verified

- Login, profile creation or any mutating backend flow against a live
  environment. Staging is unavailable and production must not be used for
  automated testing.
- Google Play upload (no Play credentials, no authorization).
- Physical-device validation (no device connected; emulator used).
