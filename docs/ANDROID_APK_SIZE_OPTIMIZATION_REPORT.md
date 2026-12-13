# Android App Size Optimization Report — Weekend v2.9.1

**Status:** COMPLETE — production-signed artifacts built and measured
**Date:** 2026-12-05
**Branch:** `optimization/android-app-size`
**Base release:** v2.9.0 (commit `8b50959a24698e478344afb9f854ab56f262d57e`)
**Optimized version:** `2.9.1+21` (`versionName` 2.9.1, `versionCode` 21)
**Application ID:** `com.zypherlabs.weekend` (unchanged)
**Signing certificate:** `CN=Weekend, OU=Weekend, O=ZypherLabs` (RSA-4096), SHA-256
`15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594` (unchanged)

> **Units.** This report uses decimal MB (1 MB = 1,000,000 bytes), matching
> Android/Play conventions. Exact byte counts are authoritative. Flutter's CLI
> prints MiB while labelling it "MB", so its "103.6MB" is the same 108,682,607
> bytes reported as 108.68 MB here. The v2.9.0 baseline is also shown in
> decimal MB, consistent with the published 131,403,771-byte asset.

---

## 1. Executive summary

| Artifact | v2.9.0 baseline | v2.9.1 optimized | Change |
|----------|-----------------|------------------|--------|
| Universal APK | 131,403,771 B (131.40 MB) | 108,682,607 B (108.68 MB) | **−22,721,164 B (−17.3%)** |
| ARM64 APK (`--split-per-abi`) | n/a (universal only) | 56,629,518 B (56.63 MB) | −56.9% vs baseline universal |
| ARM32 APK (`--split-per-abi`) | n/a (universal only) | 53,072,768 B (53.07 MB) | −59.6% vs baseline universal |
| x86_64 APK (`--split-per-abi`) | n/a (universal only) | 59,185,417 B (59.19 MB) | −55.0% vs baseline universal |
| AAB (Play upload) | n/a | 87,273,170 B (87.27 MB) | upload container, not a download |
| **Play device download, arm64 / 420 dpi / en-US / API 34** | 131,403,771 B (universal APK) | **40,604,113 B (40.60 MB)** | **−69.1%** |
| Onboarding videos (3 clips) | 45,610,519 B (45.61 MB) | 24,271,504 B (24.27 MB) | −21,339,015 B (−46.8%) |
| In-app logo | 374,770 B PNG | 114,596 B lossless WebP | −260,174 B (−69.4%) |

**Outcome against the brief:**

- Play's per-device delivery is **40.60 MB**, inside the 35–65 MB target.
- A per-ABI APK is **53.07–59.19 MB**, also inside the target.
- The universal APK is **108.68 MB**. It cannot reach 35–65 MB because it
  contains three copies of the Flutter engine/app and barcode native library;
  no dependency or asset change can remove that structural cost. It is kept
  for direct download and is 17.3% smaller than v2.9.0.
- The 8–15 MB video target was **not** met at the quality gate. H.264 720p at
  CRF 22 is 24.27 MB; reaching 8–15 MB required 480p or WebM/VP9, both of which
  were rejected (see §3). Quality and cross-platform playback were prioritised
  over the sub-target.

---

## 2. What changed

### 2.1 Onboarding videos — 45.61 MB → 24.27 MB

Re-encoded from the preserved originals in `assets/videos/source/` with
`tool/compress_videos.py`. The packaged clips remain H.264/MP4 with no audio.

| Clip | Baseline | Optimized | Resolution | Bitrate | SSIM | PSNR |
|------|----------|-----------|------------|---------|------|------|
| `weekend1.mp4` | 9,138,843 B (9.14 MB) | 4,446,899 B (4.45 MB) | 676×1280 | 1.72 Mbps | 0.9815 | 44.6 dB |
| `weekend2.mp4` | 5,219,689 B (5.22 MB) | 2,446,226 B (2.45 MB) | 720×1280 | 2.28 Mbps | 0.9816 | 42.6 dB |
| `weekend3.mp4` | 31,251,987 B (31.25 MB) | 17,378,379 B (17.38 MB) | 720×1280 | 4.55 Mbps | 0.9800 | 41.8 dB |
| **Combined** | **45,610,519 B (45.61 MB)** | **24,271,504 B (24.27 MB)** | | | | |

Encoder: `libx264`, `-preset slow -crf 22`, `yuv420p`, `+faststart`, no audio.
Quality gates: SSIM ≥ 0.98 and PSNR ≥ 40 dB against a near-lossless (`-qp 0`)
reference scaled with the exact same filter expression as the encode. All three
clips pass.

**Why 8–15 MB was not reached:**

| Option | Result | Decision |
|--------|--------|----------|
| H.264 720p CRF 23 | ~20.3 MB combined; weekend2 0.9798 and weekend3 0.9777 SSIM | Rejected: below the 0.98 gate |
| H.264 1080p | weekend3 alone 29.8 MB | Rejected: no meaningful reduction |
| VP9/WebM 720p | Smaller, but WebM does not play on iOS (`video_player`/AVPlayer) | Rejected: Weekend ships on iOS too |
| AV1/WebM | Smallest, but same iOS problem plus incomplete hardware decode at minSdk 24 | Rejected: compatibility |
| H.264 480p | Would reach the 8–15 MB target | Rejected: visibly soft on 1080p+ phones |

The original recordings are preserved outside the package and are git-ignored
(`assets/videos/source/`). Only the compressed MP4s are declared in
`pubspec.yaml`.

### 2.2 Dependencies — 16 direct packages removed

Every package below had zero imports in `lib/` and no generated-code usage
(no `@riverpod`, no `JsonSerializable`, no `.g.dart` files). Removing them
also removed 56 transitive packages.

Runtime dependencies removed:

- `supabase` (redundant: `supabase_flutter` re-exports the client)
- `riverpod_annotation` (no code generation)
- `flutter_svg`, `shimmer`, `flutter_staggered_animations`, `lottie`
- `image_editor` (and its platform packages)
- `photo_view`
- `intl`, `uuid`
- `http` (Supabase and `dart:io` cover the remaining networking)
- `connectivity_plus`
- `json_annotation`

Dev dependencies removed: `build_runner`, `riverpod_generator`,
`json_serializable`.

`cupertino_icons` was initially removed with the other unused packages, then
restored: transitive adaptive widgets reference `CupertinoIcons`, and without
the font those glyphs render blank. It costs **848 bytes** after icon
tree-shaking, so it is a cheap correctness fix rather than a size regression.

### 2.3 Packaged assets — icon masters no longer ship

`pubspec.yaml` previously declared the whole `assets/icons/` directory. That
packaged launcher-icon masters that only `flutter_launcher_icons` needs at
build time. The bundle now contains only the in-app mark:

| File | Before | After | Note |
|------|--------|-------|------|
| `weekend_logo.png` → `weekend_logo.webp` | 374,770 B (1024×1024 PNG) | 114,596 B (512×512 lossless WebP) | max on-screen size is 126 dp; 512 px covers 4× density |
| `weekend_logo_source.png` | 428,229 B packaged | not packaged | build-time master |
| `weekend_logo_legacy.png` | 303,498 B packaged | not packaged | launcher input |
| `weekend_logo_fg.png` | 223,190 B packaged | not packaged | adaptive-icon input |
| `weekend_logo_monochrome.png` | 100,325 B packaged | not packaged | adaptive-icon input |
| `weekend1.jpg` | 51,864 B packaged | not packaged | unused |

The masters remain in the repository for `flutter_launcher_icons`; they are
simply excluded from the APK. The 1024 px PNG remains the source of the WebP.

Lossless WebP was chosen over lossy WebP after measuring 4:2:0 chroma fringing
on the logo's sharp edges (lossy SSIM 0.936 against the PNG; lossless is
pixel-exact after the 512 px Lanczos downscale).

### 2.4 ProGuard/R8 hygiene

`isMinifyEnabled` and `isShrinkResources` were already enabled. The rules file
contained keeps for Java packages that do not exist in this app:

- `com.supabase.**`, `io.supabase.**`, `org.postgresql.**` — Supabase is a
  pure-Dart client; it contributes no Java classes.
- `qr.**` — `qr_flutter` renders in Dart.
- `weekend.models.**` — models are Dart classes compiled into `libapp.so`.
- A duplicate `io.flutter.plugins.**` keep.

These were removed. Reflection-sensitive plugin keeps (Flutter embedding,
biometric/secure storage, ML Kit, OkHttp, coroutines) were left intact, and R8
full mode remains off to avoid breaking plugins that rely on reflection. No
size claim is made for this cleanup; it is correctness/readability work.

### 2.5 Tooling

`tool/compress_videos.py` now:

- accepts a `--crf` override;
- scales the quality reference with the exact encode filter expression, so odd
  aspect ratios (weekend1: 676×1280 from 2160×4096) compare like-for-like;
- refuses to install a non-H.264 encode into `assets/videos/`, because a WebM
  file renamed to `.mp4` would not play on either platform. `--compare` can
  still evaluate VP9/AV1.

---

## 3. Verification

### 3.1 Build and identifiers

| Attribute | Value |
|-----------|-------|
| `package` | `com.zypherlabs.weekend` |
| `versionName` | `2.9.1` |
| `versionCode` (universal/AAB) | `21` |
| Split APK versionCodes | `1021` / `2021` / `4021` (Flutter ABI offsets) |
| `minSdkVersion` | 24 |
| `targetSdkVersion` | 36 |
| Native ABIs (universal) | arm64-v8a, armeabi-v7a, x86_64 |
| Signing certificate SHA-256 | `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594` |
| `apksigner` / `jarsigner` | APKs and AAB verified against the production certificate |

Version `21` is above both the published GitHub v2.9.0 build (`20`) and the
last Play-accepted v2.8.6 build (`19`).

The live Supabase URL is embedded (no placeholder strings in `libapp.so`), and
the build used `PASSKEY_REQUIRE_RP_ID=true`, so an underivable WebAuthn relying
party ID would have failed the build rather than shipping silently broken
passkeys.

### 3.2 Static analysis and tests

- `flutter pub get` — resolved cleanly after the dependency prune.
- `flutter analyze` — **No issues found** (207.9 s).
- `flutter test` — **417 tests passed**.
- `flutter build apk --release` — succeeded.
- `flutter build apk --release --split-per-abi` — succeeded (3 APKs).
- `flutter build appbundle --release` — succeeded.

### 3.3 Release artifact checksums

Universal APK and AAB are the published GitHub release assets:

| File | Bytes | SHA-256 |
|------|-------|---------|
| `Weekend-v2.9.1-release.apk` | 108,682,607 | `99d4675a365fbe1ff966204bc8e4179432970c544a66e7183bcc7a21a664cf8f` |
| `Weekend-v2.9.1-release.aab` | 87,273,170 | `35f5da4f76b2033368c3de7017efd4c202161fdc03a451ffbab46bfc9863934f` |

Measurement-only split APKs (not published; see §5):

| File | Bytes | SHA-256 |
|------|-------|---------|
| `app-armeabi-v7a-release.apk` | 53,072,768 | `37049d3650a575467bd47a5249e5707ec45d31e19c60e44b60ff94883c0ac32a` |
| `app-arm64-v8a-release.apk` | 56,629,518 | `99b02adcbd57803a55c33529c3d303b19f89f1cad583aabfc18c9604634bb1c1` |
| `app-x86_64-release.apk` | 59,185,417 | `c125030b12b243e8da494d3e29bc97b707843539b93dc39f90402803aa290728` |

### 3.4 Play delivery measurement

Measured from the signed AAB with the official `bundletool 1.16.0`:

```
build-apks --bundle=app-release.aab --output=app-release.apks
get-size total --device-spec={arm64-v8a, 420 dpi, en-US, API 34}
→ 40,604,113 bytes (40.60 MB)
```

Across the arm64 density configurations reported by `bundletool`, the range is
40.52–40.63 MB:

| Density | Min | Max |
|---------|-----|-----|
| LDPI | 40,522,394 | 40,555,567 |
| HDPI | 40,527,855 | 40,561,028 |
| TVDPI | 40,549,886 | 40,583,059 |
| XHDPI | 40,539,959 | 40,573,132 |
| XXXHDPI | 40,599,580 | 40,632,753 |

Actual Play downloads vary slightly with locale and density; this is the
device-specific estimate, not a promise of a single universal number.

### 3.5 Where the 40.60 MB goes (arm64 APK, compressed entries)

| Category | Compressed size | Notes |
|----------|-----------------|-------|
| Native libraries (`lib/`) | 26.47 MB | `libflutter.so` 11.32 MB, `libapp.so` 10.03 MB, `libbarhopper_v3.so` 4.95 MB, `libdartjni.so` 0.14 MB |
| Onboarding videos | 24.27 MB | weekend3 17.38 MB, weekend1 4.45 MB, weekend2 2.45 MB |
| DEX | 3.50 MB | R8-minified |
| Android resources | 1.05 MB | `res/` + `resources.arsc` after shrinking |
| Flutter assets/fonts | 0.29 MB | one WebP + avatar + tree-shaken fonts |
| Other (ML Kit models, manifests, signatures) | 0.92 MB | barcode models ~0.8 MB |

> Category sizes are the compressed sizes of the entries inside the 56.63 MB
> arm64 APK; the entries total 56.49 MB and the remainder is zip
> overhead/signature. The Play download is smaller because Play strips unused
> densities/languages and recompresses.

---

## 4. Reproducing the build

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release \
  --dart-define=SUPABASE_URL=... \
  --dart-define=SUPABASE_ANON_KEY=... \
  --android-project-arg=SUPABASE_URL=... \
  --android-project-arg=PASSKEY_REQUIRE_RP_ID=true
flutter build apk --release --split-per-abi ...   # measurements
flutter build appbundle --release ...            # Play upload
```

On Windows, when the pub cache and the project are on different drives, Kotlin
incremental compilation can fail with `this and base files have different
roots`. Adding `--android-project-arg=kotlin.incremental=false` works around
that host-specific cache bug; CI/Linux does not need it. It does not change the
artifacts' contents.

Signing credentials are read from the untracked `android/key.properties` and
the production keystore. No secret is written into source, docs, or Gradle
files. Builds without them remain guarded by `ALLOW_DEBUG_SIGNING`; that opt-in
is for CI verification builds only and was **not** used for these release
artifacts.

---

## 5. Decisions and limitations

1. **Universal APK floor.** A universal APK carries arm64-v8a, armeabi-v7a and
   x86_64 copies of `libflutter.so`, `libapp.so` and `libbarhopper_v3.so`
   (~25 MB per ABI). Even with zero videos and zero Dart code it cannot reach
   35–65 MB. Per-device delivery (Play AAB / per-ABI builds) is the only way to
   hit that target, which is why the brief's target is reported against the
   Play download and split APKs.
2. **Split APKs are not published.** Flutter's `--split-per-abi` gives them
   versionCodes `1021`/`2021`/`4021`. Publishing them next to the universal
   APK (`21`) would let users install a build they cannot later update across
   channels without uninstalling. They are measured here as evidence; Play's
   AAB provides the same per-device benefit without the versionCode conflict.
3. **No physical-device smoke test was possible in this environment.** Static
   analysis, 417 automated tests, successful release builds and signature
   verification passed, but a final on-device pass (fresh install, upgrade,
   video playback, camera/QR, passkeys, biometrics, notifications, location,
   chat) is still recommended before promoting the AAB to production on Play.
4. **Installed size was not measured.** Only download/upload artifact sizes are
   reported; Android's installed footprint depends on the device's dexopt and
   extractNativeLibs behaviour.
5. **Video quality is evidence-based, not human-panel-based.** The SSIM/PSNR
   gates are strict, but a visual spot-check of all three clips on a phone is
   still worthwhile.

---

## 6. Files changed

| File | Change |
|------|--------|
| `pubspec.yaml` | version `2.9.1+21`; unused deps removed; `cupertino_icons` retained; icon assets narrowed; WebP logo |
| `pubspec.lock` | regenerated (56 transitive packages removed) |
| `assets/videos/weekend{1,2,3}.mp4` | re-encoded at 720p CRF 22 |
| `assets/icons/weekend_logo.webp` | new 512 px lossless WebP |
| `lib/widgets/weekend_design_system.dart` | logo path → WebP |
| `android/app/proguard-rules.pro` | dead keeps removed |
| `tool/compress_videos.py` | `--crf`, reference-scaling fix, H.264-only packaging guard |
| `.gitignore` | preserve `assets/videos/source/` outside the package |
| `docs/ANDROID_APK_SIZE_BASELINE.md` | baseline snapshot (updated status) |
| `docs/ANDROID_APK_SIZE_OPTIMIZATION_REPORT.md` | this report |

No user-facing feature code was intentionally changed. The diff removes
packages with zero imports, re-encodes bundled media, narrows packaged assets,
and tightens dead ProGuard rules. Permissions, deep links, themes, the API
contract, the application ID, min/target SDK, and the signing identity are
unchanged.
