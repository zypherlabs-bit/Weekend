# Weekend Release Manifest — v2.9.3

## Release identification

| Field | Value |
|-------|-------|
| App name | Weekend |
| Package ID | `com.zypherlabs.weekend` |
| Version name | `2.9.3` |
| Version code | `23` |
| Git branch | `fix/weekend-final-production-readiness` |
| Git base branch | `release/weekend-production-go` |
| Version code note | `23` — code `22` (v2.9.2) is never reused |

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

## Signing

| Field | Value |
|-------|-------|
| Signing identity | Existing production release key (keystore `weekend-release-keystore.jks`, alias `weekend-release-key`) — NOT regenerated, NOT replaced |
| Signing certificate SHA-256 fingerprint | `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594` |
| Certificate subject | `CN=Weekend, OU=Weekend, O=ZypherLabs, L=Unknown, ST=Unknown, C=US` |
| Fingerprint matches approved production certificate | Yes — exact match |
| Debug signing used? | No (Gradle release guard enforces production key.properties) |
| Keystore committed? | No (git-ignored: `*.jks`, `key.properties`) |
| Temporary local build aid | `org.gradle.java.home` set to JDK 17 in `android/gradle.properties` for this local build only (CI pins JDK 17 via setup-java); reverted before commit |

## Artifacts

| Artifact | Path | SHA-256 |
|----------|------|---------|
| Android App Bundle (Google Play submission) | `release/Weekend-v2.9.3-release.aab` | `CDA43372F69A7806C45A278D947598029EF761CE1905DBE3E2CA0BE6166B30A1` |
| Android APK (direct install) | `release/Weekend-v2.9.3-release.apk` | `8CA031AEF808F03B9CEE824A991C4103091E550D9B4C4BFD5DEEFB046C5B83E6` |
| Checksums | `release/SHA256SUMS.txt` | — |

## Package / manifest verification (bundletool + apksigner + aapt2)

- Package name: `com.zypherlabs.weekend` ✓
- Version code: `23` ✓
- Version name: `2.9.3` ✓
- minSdkVersion: `24` ✓
- targetSdkVersion: `36` ✓
- `allowBackup="false"` ✓
- `usesCleartextTraffic="false"` ✓
- `networkSecurityConfig` present ✓
- `extractNativeLibs="false"` configured (16 KB page-size best practice) ✓
- APK signature valid (apksigner verify) ✓
- Signature certificate matches production upload certificate ✓
- AAB valid (bundletool validate, exit 0) ✓
- 16 KB page-size device validation: NOT_TESTED (no 16 KB page-size physical device available)

## Native libraries

| ABI | Present |
|-----|---------|
| arm64-v8a | Yes |
| armeabi-v7a | Yes |
| x86_64 | Yes |

## Checksums

See `release/SHA256SUMS.txt`. Verify with:

```
sha256sum -c SHA256SUMS.txt
```

## Notes

- The AAB is the Google Play Play App Signing submission artifact (delivers per-device split APKs).
- The APK is the universal direct-install artifact (all ABIs, densities, languages).
- Neither artifact embeds secrets, signing credentials, or debug-only configuration.
- No production user data, photographs, or credentials are included in this release.
- This build (v2.9.3+23) is produced on the remediation branch `fix/weekend-final-production-readiness`.
- **Decision B (Google Play production readiness) remains NO-GO** pending owner-dependent gates (staging backend integration, physical-device testing, public privacy policy confirmation, account deletion on staging, live RLS negative authorization, Play Console declarations). See `docs/WEEKEND_FINAL_BLOCKER_REGISTER.md` and `docs/WEEKEND_FINAL_PRODUCTION_GO_CERTIFICATION.md`.
