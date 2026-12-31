# Weekend — Signing Certificate Verification

**Execution date:** 2026-12-27  
**Keystore:** `android/weekend-release-keystore.jks` (gitignored, present, verified)  
**Alias:** `weekend-release-key`  
**Entry type:** PrivateKeyEntry  
**Key algorithm:** RSA, 4096 bits  
**Certificate validity:** Mon Oct 19 08:34:01 IST 2026 → Fri Mar 06 08:34:01 IST 2054  
**Subject:** CN=Weekend, OU=Weekend, O=ZypherLabs, L=Unknown, ST=Unknown, C=US

## Certificate fingerprint (SHA-256)

`15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594`

Formatted: `15:B2:F9:1A:EB:C8:5B:B2:6B:64:7E:94:F9:B3:22:36:89:41:0B:8E:CF:29:DD:E7:98:F9:C5:B0:CC:8C:25:94`

This matches the historically documented partial fingerprint `15b2f91a…c2594`. The certificate is the original Weekend release signing identity — no replacement keystore was generated.

## key.properties (gitignored, local only)

`storeFile=weekend-release-keystore.jks` (resolves to `android/weekend-release-keystore.jks`)  
`keyAlias=weekend-release-key`  
`storePassword` and `keyPassword` present (values not disclosed).

`android/key.properties`, `*.jks`, `*.keystore`, `.env`, `android/local.properties` are all gitignored and excluded from tracked source.

## Artifact signature verification

| Artifact | Path | Scheme verified | Signers | Cert SHA-256 | Tool |
|---|---|---|---|---|---|
| Release APK | `build/app/outputs/flutter-apk/app-release.apk` | v2 (APK Signature Scheme v2) | 1 | `15b2f91a…c2594` | `apksigner verify --print-certs --verbose` |
| Release AAB | `build/app/outputs/bundle/release/app-release.aab` | bundle valid | — | — | `bundletool validate` |

`jarsigner -verify` on the APK is not applicable (APK uses APK Signature Scheme v2/v3, not JAR signing); `apksigner` was used instead and confirmed v2 verification with a single signer whose certificate SHA-256 equals the keystore fingerprint.

Both artifacts were produced by `flutter build apk --release` and `flutter build appbundle --release` using the release `signingConfig` from `android/key.properties`. The Gradle release signing guard (refuses debug-key fallback unless `-PallowDebugSigning=true`) passed, so neither artifact is debug-signed.

## Integrity hashes

- APK SHA-256: `07AE71BA8753735CF67404EC8259D07071B28ADFB57D873AD90C9A6DCD14D9D0` (109,503,217 bytes)
- AAB SHA-256: `B6DE835F1CD561F1DD52366B438DF6430A14DFF20248BBB250AEE74662B79FBB` (87,631,540 bytes)

Artifacts are untracked (in `build/`, outside tracked source directories) and were not committed.
