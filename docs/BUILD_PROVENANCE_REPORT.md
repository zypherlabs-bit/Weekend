# Build Provenance Report — Weekend 2.10.1+25

## Scope
Evidence for the fresh release APK and AAB produced for Google Play closed
testing. Covers repository state, toolchain, build inputs, signing identity,
output verification and dependency versions. No secret value is reproduced.

## Checks performed
- Verified repository, branch and commit immediately before and after the build.
- Read signing identity from the untracked keystore without printing passwords.
- Built release APK and AAB with live (non-placeholder) Supabase dart defines.
- Verified package id, version name/code, SDK levels, signature, and backend
  identity inside both artifacts.
- Computed SHA-256 hashes and copied artifacts into `play_store_submission/`.

## Actual results

| Item | Value |
|---|---|
| Repository | `https://github.com/zypherlabs-bit/Weekend.git` |
| Branch | `release/closed-testing-preparation` |
| Base commit (audited) | `9fc0375c61d1531199042c80346534d8a6d3260f` |
| Build-tree commit | `61e064bf09bd7e600288562ac3a4f5586f186c9f` |
| Recovery tag | `backup/pre-closed-testing-audit-9fc0375` |
| Build date | 2026-12-16 (completed ~07:13 UTC) |
| Version name / code | `2.10.1` / `25` |
| Application id / namespace | `com.zypherlabs.weekend` |
| minSdk / targetSdk / compileSdk | 24 / 36 / 36 |
| Flutter / Dart | 3.41.9 (stable) / 3.11.5 |
| Java | OpenJDK 17.0.21 LTS |
| Gradle wrapper | 8.14 (SHA-256 pinned in wrapper properties) |
| Android Gradle Plugin | 8.11.1 |
| Kotlin Gradle plugin | 2.2.20 |
| R8 / resource shrinking | enabled / enabled |
| Signing alias | `weekend-release-key` |
| Certificate owner | `CN=Weekend, OU=Weekend, O=ZypherLabs, L=Unknown, ST=Unknown, C=US` |
| Certificate SHA-256 | `15:B2:F9:1A:EB:C8:5B:B2:6B:64:7E:94:F9:B3:22:36:89:41:0B:8E:CF:29:DD:E7:98:F9:C5:B0:CC:8C:25:94` |
| Certificate validity | 2026-10-19 → 2054-03-06 |
| Backend project (non-secret host) | `ocypgybqfushqfzisnvs.supabase.co` |

### Artifacts

| Artifact | Bytes | SHA-256 |
|---|---|---|
| `play_store_submission/Weekend-v2.10.1-release.apk` | 108,912,821 | `0504da62a8c3c091a97e73e9900e47eb3d48c7f8b227bd85edcbcc539dd7fed5` |
| `play_store_submission/Weekend-v2.10.1-release.aab` | 87,375,726 | `c35dcfc13cb15042bcfd9214cd246132940233ccf1d0f8d58cd1b95607fcdb31` |

`SHA256SUMS.txt` in the same folder contains both hashes.

## Evidence
- `aapt dump badging` (SDK build-tools 36.0.0):
  `package: name='com.zypherlabs.weekend' versionCode='25' versionName='2.10.1'`
  and `<uses-sdk android:minSdkVersion="24" android:targetSdkVersion="36"/>`.
- `apksigner verify --verbose`: `Verifies`, v2 scheme, 1 signer; certificate
  digest matches the established release key above.
- `keytool -printcert -jarfile` on the AAB: same owner and SHA-256 fingerprint.
- `aapt dump xmltree`: `android:debuggable` is **not** set;
  `allowBackup=0`, `usesCleartextTraffic=0`; WebAuthn relying-party id and
  app-link host are `ocypgybqfushqfzisnvs.supabase.co`.
- Raw-byte search: the live Supabase host is present in the APK and in
  `base/lib/{arm64-v8a,armeabi-v7a,x86_64}/libapp.so` and
  `base/manifest/AndroidManifest.xml` inside the AAB. This also evidences
  64-bit native libraries (arm64-v8a, x86_64).
- Secret scan: no JWT-like string found in `audit_artifacts/` or
  `play_store_submission/`; `.env`, `android/key.properties` and the `.jks`
  are all confirmed git-ignored and untracked.
- Gate evidence: `audit_artifacts/format_gate.txt`, `analyze_gate.txt`,
  `flutter_test_gate.txt`, `playaudit_pytest_final.txt`,
  `admin_typecheck.txt`, `admin_test.txt`, `admin_audit.txt`,
  `backend_guard_tests.txt`, `build_apk_final.txt`, `build_aab_final.txt`.

### Key dependency versions (resolved in `pubspec.lock`)
`supabase_flutter 2.17.2`, `flutter_riverpod 2.6.1`, `go_router 14.8.1`,
`firebase_core 3.15.2`, `firebase_messaging 15.2.10`, `geolocator 13.0.4`,
`flutter_local_notifications 18.0.1`, `flutter_secure_storage 9.2.4`,
`credential_manager` per pubspec `^5.1.0`, `url_launcher 6.3.2`.
`flutter pub outdated` reports 133 packages with newer versions available;
none are asserted to be vulnerable without an advisory database check (the
pinned Dart SDK has no `dart pub audit`).

## Issues discovered
- Prior published `v2.10.0` GitHub release assets were actually `2.9.3+23`;
  a locally built `2.10.0+24` artifact also exists. Version code 24 is treated
  as consumed, so this release uses 25.
- `compileSdk`/`targetSdk` are Flutter-derived rather than pinned in Gradle;
  reproducibility depends on the pinned Flutter 3.41.9 toolchain.

## Fixes completed
- Version bumped and all metadata aligned to 2.10.1+25.
- Both artifacts freshly built and independently verified.
- Secrets confirmed absent from committed files and logs.

## Outstanding blockers
- Owner must confirm version code 25 has not already been uploaded to the
  Play Console. If it has, bump to the next unused code and rebuild.
- Play App Signing enrolment decision is an owner action; do not change the
  established signing identity.

## Exact next steps
1. Keep `android/key.properties` and the `.jks` local; never commit them.
2. Upload only the AAB from `play_store_submission/` to the closed-testing track.
3. Preserve `SHA256SUMS.txt` alongside the uploaded artifact for audit.
