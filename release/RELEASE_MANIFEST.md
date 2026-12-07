# Weekend Release Manifest — v2.9.1

## Release identification

| Field | Value |
|-------|-------|
| App name | Weekend |
| Package ID | `com.zypherlabs.weekend` |
| Version name | `2.9.1` |
| Version code | `21` |
| Git branch | `release/weekend-production-go` |
| Git commit hash | `e3a404ef88d5b1a20c3b7f65267e3bbb5d4e9c2d` |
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
| Android App Bundle (Google Play submission) | `release/Weekend-v2.9.1-release.aab` | `87279264` | 83.2 | `b6b9574daafcfe3250b3d601026a7e846492600a8c8b786802e6f248c38abd84` |
| Android APK (direct install) | `release/Weekend-v2.9.1-release.apk` | `108682463` | 103.6 | `e866cc016a5ff3bb2f378a9951da79cf6845a0cab3e425e622bbeb5a1e867fd6` |
| Checksums | `release/SHA256SUMS.txt` | — | — | — |

## Package / manifest verification (bundletool + apksigner + aapt2)

- Package name: `com.zypherlabs.weekend` ✓
- Version code: `21` ✓
- Version name: `2.9.1` ✓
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
