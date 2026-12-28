# Weekend v2.9.1 — smaller download, same app

**Release date:** 2026-12-05
**Version:** 2.9.1 (`versionCode` 21)
**Application ID:** `com.zypherlabs.weekend`

This release focuses on download and install size. Every feature, permission,
theme, deep link, passkey, biometric and notification flow is unchanged.

## Downloads

| File | Size | SHA-256 |
|------|------|---------|
| `Weekend-v2.9.1-release.apk` | 108.68 MB (108,682,607 bytes) | `99d4675a365fbe1ff966204bc8e4179432970c544a66e7183bcc7a21a664cf8f` |
| `Weekend-v2.9.1-release.aab` | 87.27 MB (87,273,170 bytes) | `35f5da4f76b2033368c3de7017efd4c202161fdc03a451ffbab46bfc9863934f` |

`SHA256SUMS.txt` and per-file `.sha256` files are attached to the release.

- **Most people should install from Google Play.** The app bundle delivers only
  the device's ABI, screen density and language resources; the measured
  arm64/420 dpi download is **40.60 MB**.
- The universal APK contains arm64-v8a, armeabi-v7a and x86_64, so it works on
  any supported device but is larger.
- The AAB is for uploading to Play; Android cannot install it directly.

## What changed since v2.9.0

- Onboarding videos re-encoded from the preserved originals: **45.61 MB →
  24.27 MB** (−46.8%), still H.264 720p with SSIM ≥ 0.98 and PSNR ≥ 40 dB.
- 16 unused direct dependencies removed (13 runtime, 3 dev), along with 56
  transitive packages.
- Launcher-icon masters are no longer packaged in the APK; the in-app mark is a
  512 px lossless WebP (374,770 → 114,596 bytes).
- Dead ProGuard keeps for packages that do not exist on Android removed.
- Universal APK: **131.40 MB → 108.68 MB** (−17.3%).
- Play arm64 download: **131.40 MB → 40.60 MB** (−69.1%).
- ARM64 / ARM32 / x86_64 per-ABI builds measure 56.63 / 53.07 / 59.19 MB. They
  are documented in the size report but are not published here: Flutter's split
  builds use versionCodes 1021/2021/4021, which conflict with the universal
  APK's code 21 if you switch between them.

## Signing

Production key, unchanged from previous releases:

```
CN=Weekend, OU=Weekend, O=ZypherLabs
RSA-4096
SHA-256: 15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594
```

This is **not** a development-signed verification build. The release workflow
refuses to publish anything unless the production keystore secrets are
configured.

## Verify and install

```bash
sha256sum -c Weekend-v2.9.1-release.apk.sha256
```

```powershell
Get-FileHash .\Weekend-v2.9.1-release.apk -Algorithm SHA256
```

1. Download the APK.
2. Open it and confirm Android's "install from this source" prompt.
3. Launch Weekend and sign in, or create an account.

Requirements: Android 7.0+ (API 24), arm64-v8a / armeabi-v7a / x86_64.

Full details, quality gates and measurements:
`docs/ANDROID_APK_SIZE_OPTIMIZATION_REPORT.md`.
