# Weekend Release Manifest — v2.9.2

## Release identification

| Field | Value |
|-------|-------|
| App name | Weekend |
| Package ID | `com.zypherlabs.weekend` |
| Version name | `2.9.2` |
| Version code | `22` |
| Git branch | `release/weekend-production-go` |
| Git commit hash | `7399aabf043efaf8eb9bfa355036a564c4cc6056` |
| Build timestamp (UTC) | `2026-12-08T00:17:53Z` |
| Build environment | Windows 11, JDK 17 (Microsoft OpenJDK 17.0.21), Android Studio, Gradle 8.14 |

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
| Debug signing used? | No (Gradle release guard enforces production key.properties) |
| Keystore committed? | No (git-ignored: `*.jks`, `key.properties`) |

## Artifacts

| Artifact | Path | Size (bytes) | Size (MB) | SHA-256 |
|----------|------|--------------|-----------|---------|
| Android App Bundle (Google Play submission) | `release/Weekend-v2.9.2-release.aab` | `87279283` | 83.2 | `c7e8ff6592b87ad89d38ac0121640209bce3b5f7382009b1bf0acd80b7d4b8df` |
| Android APK (direct install) | `release/Weekend-v2.9.2-release.apk` | `108682463` | 103.6 | `7111304ece8a352a80d350166586bb0b185882ff34ad7ac1636c324f70973c1f` |
| Checksums | `release/SHA256SUMS.txt` | — | — | — |

## Package / manifest verification (bundletool + apksigner + aapt2)

- Package name: `com.zypherlabs.weekend` ✓
- Version code: `22` ✓
- Version name: `2.9.2` ✓
- minSdkVersion: `24` ✓
- targetSdkVersion: `36` ✓
- `allowBackup="false"` ✓
- `usesCleartextTraffic="false"` ✓
- `networkSecurityConfig` present ✓
- APK signature valid (apksigner) ✓
- Signature certificate matches production upload certificate ✓

## Native libraries

| ABI | Present |
|-----|---------|
| arm64-v8a | Yes (7 `.so`) |
| armeabi-v7a | Yes (7 `.so`) |
| x86_64 | Yes (7 `.so`) |

- `extractNativeLibs="false"` configured (16 KB page-size best practice)
- Device-level 16 KB page validation: NOT_TESTED (no 16 KB page-size physical device available)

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
- Version `2.9.2+22` chosen because `2.9.1+21` is already published (GitHub Release v2.9.1); version codes must not be reused.
