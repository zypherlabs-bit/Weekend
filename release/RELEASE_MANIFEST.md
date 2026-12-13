# Weekend Release Manifest — v2.10.0 (artifact build; not published)

## Release identification

| Field | Value |
|-------|-------|
| App name | Weekend |
| Package ID | `com.zypherlabs.weekend` |
| Version name | `2.10.0` |
| Version code | `24` |
| Previous version code | `23` (v2.9.3) |
| Git branch | `release/staging-live-verification-v2.10.0` |
| Git tag / GitHub release | **None** — no release was published |
| Version code note | `24` is the next code after `23`. No `v2.10.0` tag or GitHub release exists. The owner must confirm no Google Play upload has already consumed code `24` before publishing. |

## Toolchain

| Field | Value |
|-------|-------|
| Flutter SDK | 3.41.9 (stable) |
| Dart SDK | 3.11.5 |
| Android Gradle Plugin | 8.11.1 |
| Kotlin | 2.2.20 |
| compileSdk | 36 |
| minSdk | 24 (Android 7.0) |
| targetSdk | 36 |
| JDK | 17 |

## Signing

| Field | Value |
|-------|-------|
| Signing identity | Existing production release key (`android/weekend-release-keystore.jks`, alias `weekend-release-key`) — not regenerated, not replaced |
| Certificate SHA-256 | `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594` |
| Certificate SHA-1 | `A437062718FF6D7BE309D93518937797F933417D` |
| Certificate subject | `CN=Weekend, OU=Weekend, O=ZypherLabs, L=Unknown, ST=Unknown, C=US` |
| Matches v2.9.2/v2.9.3 release artifacts | Yes — identical certificate |
| Debug signing used? | No |
| Keystore committed? | No (git-ignored) |

## Artifacts

| Artifact | Path | SHA-256 |
|----------|------|---------|
| Android App Bundle | `release/Weekend-v2.10.0-release.aab` | `2126972496480B93A56D2E36308223D576FB13A128D130CB56746F8916D76303` |
| Android APK | `release/Weekend-v2.10.0-release.apk` | `B435F05F0CD0641D8B5890E4401C704CCBD07A1CA517EB53B03D61817BE1AD70` |
| Checksums | `release/SHA256SUMS.txt` | — |

## Verification

- `apksigner verify --print-certs`: APK signature **valid**, v2 scheme; certificate matches production identity.
- `jarsigner -verify`: AAB **jar verified**.
- `bundletool validate --bundle`: **exit 0**.
- `aapt2 dump badging`: package `com.zypherlabs.weekend`, versionCode `24`, versionName `2.10.0`, targetSdk `36`.
- WebAuthn RP ID in the final manifest: `ocypgybqfushqfzisnvs.supabase.co` (matches the Supabase project configuration).
- `allowBackup=false`, `usesCleartextTraffic=false`, network security config present.
- Installed and launched on an Android 16 emulator (`sdk_gphone64_x86_64`): `MainActivity` resumed, no fatal exception.
- **Not verified:** login/profile creation against a live backend. No staging project is available, and production must not be used for automated testing.

## Publication status

The artifacts are signed and verifiable but **not published**. A GitHub release
requires the staging, production-authorization and CI gates in
`docs/WEEKEND_STAGING_RELEASE_EXECUTION_PLAN.md`; those gates are not satisfied.
