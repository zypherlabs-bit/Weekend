# Android APK Size Baseline — Weekend v2.9.0

**Date:** 2026-12-05
**Branch:** `optimization/android-app-size` (created at commit `8b50959`)
**Commit SHA:** `8b50959a24698e478344afb9f854ab56f262d57e`
**Release version:** v2.9.0 (`pubspec.yaml`: `2.9.0+20`, `versionCode`: 20)
**Published GitHub release APK:** 131,403,771 bytes (~131.4 MB)
**Application ID:** `com.zypherlabs.weekend`
**Signing certificate:** `CN=Weekend, O=ZypherLabs` (RSA-4096), SHA-256 `15b2f91a…c2594`
**ABIs:** arm64-v8a, armeabi-v7a, x86_64
**Min SDK:** 24 (Android 7.0)
**Target SDK:** 36

---

## 1. Repository state verification

| Item | Value | Source |
|------|-------|--------|
| Latest commit | `8b50959` Release v2.9.0: production APK/AAB, Supabase migrations 037-038, security hardening | `git log` |
| Tag | `v2.9.0` (4b822b7) | `git show-ref --tags` |
| Branch | `production/complete-weekend` | `git branch` |
| Remote branch SHA | `8b50959a24698e478344afb9f854ab56f262d57e` | GitHub API `refs/heads/production/complete-weekend` |
| pubspec version | `2.9.0+20` | `pubspec.yaml` line 4 |
| versionCode | 20 | Flutter-derived from `pubspec.yaml` |
| Application ID | `com.zypherlabs.weekend` | `android/app/build.gradle.kts` line 149 |
| Namespace | `com.zypherlabs.weekend` | `android/app/build.gradle.kts` line 133 |
| Min SDK | 24 | `android/app/build.gradle.kts` line 150 |
| Target SDK | 36 (flutter.targetSdkVersion) | `android/app/build.gradle.kts` line 151 |
| Release signing | `isMinifyEnabled = true`, `isShrinkResources = true` | `android/app/build.gradle.kts` lines 272-273 |
| ProGuard rules | `proguard-rules.pro` | `android/app/build.gradle.kts` lines 274-277 |

## 2. Published APK (GitHub release v2.9.0)

| Attribute | Value |
|-----------|-------|
| Asset name | `Weekend-v2.9.0-release.apk` |
| Download URL | https://github.com/zypherlabs-bit/Weekend/releases/download/v2.9.0/Weekend-v2.9.0-release.apk |
| Size | 131,403,771 bytes (131.4 MB) |
| SHA-256 | `0018d0eef0f53f2a39c9690e144daa01547866c35dae5b5a8e32b4900a780085` |
| Release notes | https://github.com/zypherlabs-bit/Weekend/releases/tag/v2.9.0 |
| Signed with | Production release key (CI verification build) |
| ABIs | arm64-v8a, armeabi-v7a, x86_64 (universal APK) |

## 3. Local APK artifacts (reference)

| File | Size | Version |
|------|------|---------|
| `Weekend-v2.8.2-release.apk` | ~78.5 MB | v2.8.2 (versionCode 5) |
| `Weekend-v2.4.1-release.apk` | Not measured locally | v2.4.1 |

> Note: The locally present APKs are older releases. The v2.9.0 APK (131.4 MB) is only available from the GitHub release.

## 4. Flutter asset sizes

### Videos (packaged in `assets/videos/`)

| File | Packaged Size | Source Size | Resolution | Codec |
|------|--------------|-------------|------------|-------|
| `weekend1.mp4` | 9,138,843 bytes (9.14 MB) | 61,959,970 bytes (61.96 MB) | 2160x4096 (source) | H.264 |
| `weekend2.mp4` | 5,219,689 bytes (5.22 MB) | 22,682,932 bytes (22.68 MB) | 2160x3840 (source) | H.264 |
| `weekend3.mp4` | 31,251,987 bytes (31.25 MB) | 36,691,119 bytes (36.69 MB) | 1080x1920 (source) | H.264 |
| **Combined** | **45,610,519 bytes (45.61 MB)** | **121,334,021 bytes (121.33 MB)** | | |

> Baseline MB values in this table are decimal (1 MB = 1,000,000 bytes). Some
> older notes in this repository labelled the same 45,610,519 bytes as
> "43.5 MB" because they used MiB.

Source originals are preserved in `assets/videos/source/`.

### Images

| Directory | Files |
|-----------|-------|
| `assets/images/` | `placeholder_avatar.png` |
| `assets/icons/` | `weekend_logo.png`, `weekend_logo_legacy.png`, `weekend_logo_fg.png`, `weekend_logo_monochrome.png`, `weekend_logo_source.png`, `weekend1.jpg` |
| `assets/logo/` | `weekend-logo.jpg` |

### Flutter asset declarations (`pubspec.yaml` lines 116-124)

```
assets:
  - assets/images/
  - assets/icons/
  - assets/videos/weekend1.mp4
  - assets/videos/weekend2.mp4
  - assets/videos/weekend3.mp4
```

Videos are named explicitly (not globbed) to prevent accidental inclusion of unoptimized files.

## 4. APK forensic analysis — largest 30 files

Extracted from `v2.9.0.apk` (131,403,771 bytes) using Python zipfile + `apkanalyzer`.

| Rank | File | Size | Category |
|------|------|------|----------|
| 1 | `assets/flutter_assets/assets/videos/weekend3.mp4` | 31,251,987 bytes (~29.8 MB) | Onboarding video |
| 2 | `lib/x86_64/libflutter.so` | 12,565,024 bytes (~12.0 MB) | Flutter engine (x86_64) |
| 3 | `lib/arm64-v8a/libflutter.so` | 11,317,744 bytes (~10.8 MB) | Flutter engine (ARM64) |
| 4 | `lib/armeabi-v7a/libapp.so` | 11,256,412 bytes (~10.7 MB) | Flutter app (ARM32) |
| 5 | `lib/x86_64/libapp.so` | 10,355,632 bytes (~9.9 MB) | Flutter app (x86_64) |
| 6 | `lib/arm64-v8a/libapp.so` | 10,027,952 bytes (~9.6 MB) | Flutter app (ARM64) |
| 7 | `assets/flutter_assets/assets/videos/weekend1.mp4` | 9,138,843 bytes (~8.7 MB) | Onboarding video |
| 8 | `lib/armeabi-v7a/libflutter.so` | 8,276,420 bytes (~7.9 MB) | Flutter engine (ARM32) |
| 9 | `classes.dex` | 8,125,212 bytes (~7.8 MB) | DEX (primary) |
| 10 | `lib/x86_64/libbarhopper_v3.so` | 5,909,280 bytes (~5.6 MB) | Native lib (x86_64) |
| 11 | `assets/flutter_assets/assets/videos/weekend2.mp4` | 5,219,689 bytes (~5.0 MB) | Onboarding video |
| 12 | `lib/arm64-v8a/libbarhopper_v3.so` | 4,946,720 bytes (~4.7 MB) | Native lib (ARM64) |
| 13 | `lib/armeabi-v7a/libbarhopper_v3.so` | 3,244,440 bytes (~3.1 MB) | Native lib (ARM32) |
| 14 | `resources.arsc` | 531,612 bytes (~519 KB) | Android resources |
| 15 | `assets/flutter_assets/assets/icons/weekend_logo_source.png` | 428,229 bytes (~418 KB) | Icon (PNG) |
| 16 | `assets/mlkit_barcode_models/barcode_ssd_mobilenet_v1_dmp25_quant.tflite` | 390,456 bytes (~381 KB) | MLKit model |
| 17 | `assets/flutter_assets/assets/icons/weekend_logo.png` | 374,770 bytes (~366 KB) | Icon (PNG) |
| 18 | `assets/flutter_assets/assets/icons/weekend_logo_legacy.png` | 303,498 bytes (~296 KB) | Icon (PNG) |
| 19 | `assets/mlkit_barcode_models/oned_feature_extractor_mobile.tflite` | 276,552 bytes (~270 KB) | MLKit model |
| 20 | `assets/flutter_assets/assets/icons/weekend_logo_fg.png` | 223,190 bytes (~218 KB) | Icon (PNG) |
| 21 | `assets/mlkit_barcode_models/oned_auto_regressor_mobile.tflite` | 213,880 bytes (~209 KB) | MLKit model |
| 22 | `classes2.dex` | 205,432 bytes (~201 KB) | DEX (secondary) |
| 23 | `lib/arm64-v8a/libdartjni.so` | 131,248 bytes (~128 KB) | Dart JNI (ARM64) |
| 24 | `assets/flutter_assets/NOTICES.Z` | 125,115 bytes (~122 KB) | License notices |
| 25 | `res/4E.png` | 119,028 bytes (~116 KB) | Resource image |
| 26 | `lib/x86_64/libdartjni.so` | 116,640 bytes (~114 KB) | Dart JNI (x86_64) |
| 27 | `assets/flutter_assets/assets/icons/weekend_logo_monochrome.png` | 100,325 bytes (~98 KB) | Icon (PNG) |
| 28 | `lib/armeabi-v7a/libdartjni.so` | 81,444 bytes (~80 KB) | Dart JNI (ARM32) |
| 29 | `res/CH.png` | 54,142 bytes (~53 KB) | Resource image |
| 30 | `assets/flutter_assets/assets/icons/weekend1.jpg` | 51,864 bytes (~51 KB) | Icon (JPG) |

### Category totals (universal APK)

| Category | Total Size | Notes |
|----------|-----------|-------|
| Onboarding videos (3× MP4) | ~43.5 MB | 31.3 + 8.7 + 5.0 MB |
| Flutter engine libflutter.so (3× ABI) | ~30.7 MB | 12.0 + 10.8 + 7.9 MB |
| Flutter app libapp.so (3× ABI) | ~30.2 MB | 10.7 + 9.9 + 9.6 MB |
| libbarhopper_v3.so (3× ABI) | ~13.4 MB | 5.6 + 4.7 + 3.1 MB |
| DEX files (classes.dex + classes2.dex) | ~8.0 MB | 7.8 + 0.2 MB |
| Icons (PNG/JPG) | ~1.4 MB | 6 files |
| MLKit barcode models | ~0.9 MB | 3 .tflite files |
| resources.arsc | ~0.5 MB | Android resources |
| Dart JNI libs (3× ABI) | ~0.3 MB | libdartjni.so |
| All other files | ~2.5 MB | Remaining |
| **Grand total** | **~131.4 MB** | |

### Native library section sizes (llvm-size)

**libflutter.so:**
| ABI | text | data | bss | Total |
|-----|------|------|-----|-------|
| x86_64 | 12,196,104 | 365,872 | 83,264 | 12,645,240 |
| arm64-v8a | 10,945,708 | 368,936 | 83,560 | 11,398,204 |
| armeabi-v7a | 8,080,884 | 193,184 | 45,336 | 8,319,404 |

**libapp.so:**
| ABI | text | data | bss | Total |
|-----|------|------|-----|-------|
| x86_64 | 10,266,431 | 144 | 0 | 10,266,575 |
| arm64-v8a | 9,979,871 | 144 | 0 | 9,980,015 |
| armeabi-v7a | 11,242,367 | 72 | 0 | 11,242,439 |

**libbarhopper_v3.so:**
| ABI | text | data | bss | Total |
|-----|------|------|-----|-------|
| x86_64 | 5,825,081 | 74,336 | 161,064 | 6,060,481 |
| arm64-v8a | 4,858,555 | 78,432 | 264,888 | 5,201,875 |
| armeabi-v7a | 3,192,058 | 48,000 | 143,749 | 3,383,807 |

## 5. Dependencies (`pubspec.yaml`)

### Direct dependencies

| Dependency | Version | Purpose | Native Android contribution |
|------------|---------|---------|---------------------------|
| supabase_flutter | ^2.15.0 | Supabase client, passkeys | GoTrue, postgresql, native modules |
| supabase | ^2.6.3 | Supabase Dart client | Transitive |
| flutter_riverpod | ^2.6.1 | State management | None (pure Dart) |
| riverpod_annotation | ^2.6.1 | Riverpod codegen | None (dev) |
| go_router | ^14.8.1 | Navigation | None (pure Dart) |
| cupertino_icons | ^1.0.8 | iOS icons | None |
| flutter_svg | ^2.0.17 | SVG rendering | None (pure Dart) |
| cached_network_image | ^3.4.1 | Image caching | None (pure Dart) |
| shimmer | ^3.0.0 | Loading shimmers | None (pure Dart) |
| flutter_staggered_animations | ^1.1.1 | Animations | None (pure Dart) |
| lottie | ^3.3.1 | Lottie animations | None (pure Dart) |
| image_picker | ^1.1.2 | Photo/video picker | Android activity + camera |
| image_editor | ^1.4.0 | Image editing | Native modules |
| image | ^4.5.4 | Image processing | None (pure Dart) |
| photo_view | ^0.15.0 | Zoomable images | None (pure Dart) |
| path_provider | ^2.1.5 | File system paths | Android path provider |
| video_player | ^2.9.2 | Video playback | ExoPlayer (Android) |
| geolocator | ^13.0.2 | Location | Google Play Services location |
| permission_handler | ^11.4.0 | Permissions | Android permission API |
| geocoding | ^3.0.0 | Reverse geocoding | Geocoder API |
| shared_preferences | ^2.3.3 | Local preferences | SharedPreferences |
| flutter_secure_storage | ^9.2.3 | Secure storage | EncryptedSharedPreferences |
| intl | ^0.19.0 | Internationalization | None (pure Dart) |
| uuid | ^4.5.1 | UUID generation | None (pure Dart) |
| timeago | ^3.7.0 | Relative time | None (pure Dart) |
| url_launcher | ^6.3.1 | URL launching | Android intent |
| share_plus | ^10.1.3 | Sharing | Android share sheet |
| credential_manager | ^5.1.0 | Passkeys/WebAuthn | Android Credential Manager |
| http | ^1.3.0 | HTTP client | None (pure Dart) |
| connectivity_plus | ^6.1.3 | Connectivity | Android connectivity |
| flutter_local_notifications | ^18.0.1 | Local notifications | Android notification manager |
| record | ^6.1.1 | Audio recording | Android MediaRecorder |
| audioplayers | ^6.2.0 | Audio playback | Android AudioManager |
| firebase_core | ^3.10.0 | Firebase core | Firebase Android SDK |
| firebase_messaging | ^15.1.1 | FCM push | Firebase Messaging SDK |
| json_annotation | ^4.9.0 | JSON serialization | None (pure Dart) |
| local_auth | ^3.0.2 | Biometric auth | BiometricPrompt |
| crypto | ^3.0.7 | Cryptography | None (pure Dart) |
| mobile_scanner | ^7.4.1 | QR scanning | ML Kit / Google Vision |
| qr_flutter | ^4.1.0 | QR generation | None (pure Dart) |

### Dev dependencies

| Dependency | Version | Purpose |
|------------|---------|---------|
| video_player_platform_interface | ^6.9.0 | Test mock for video_player |
| build_runner | ^2.4.13 | Code generation |
| riverpod_generator | ^2.6.2 | Riverpod codegen |
| json_serializable | ^6.9.3 | JSON serialization |
| flutter_launcher_icons | ^0.14.4 | Launcher icon generation |

## 6. Native libraries (`.so` files)

Native libraries are contributed by Flutter plugins. The exact `.so` inventory requires APK analysis with `apkanalyzer` or `unzip -l` on the built APK. Known contributors based on dependencies:

- **Flutter engine** (`libflutter.so`) — largest native library
- **video_player** — ExoPlayer native libs
- **mobile_scanner** — ML Kit / Google Vision native libs
- **credential_manager** — Android Credential Manager native
- **flutter_secure_storage** — EncryptedSharedPreferences native
- **geolocator** — Google Play Services location native
- **firebase_messaging / firebase_core** — Firebase native libs
- **record** — Audio recording native
- **audioplayers** — Audio playback native
- **image_editor** — Image editing native

Each `.so` is packaged per-ABI (arm64-v8a, armeabi-v7a, x86_64). In a universal APK, all ABIs are included, multiplying native library size by 3.

## 7. Build configuration

### `android/app/build.gradle.kts`

- `minifyEnabled = true` (release)
- `shrinkResources = true` (release)
- ProGuard: `proguard-android-optimize.txt` + `proguard-rules.pro`
- R8 full mode: disabled (`android.enableR8.fullMode=false`)
- Gradle workers: max 2
- Gradle parallel: disabled
- JVM heap: `-Xmx3G -XX:MaxMetaspaceSize=1G`

### `android/gradle.properties`

- R8 runs in-process by default (offloading to worker process not enabled via `android.enableR8.fullMode=false`)
- `android.useAndroidX=true`

## 8. Versioning mismatch

| Source | Version | versionCode |
|--------|---------|-------------|
| GitHub latest release | v2.9.0 | 20 |
| `pubspec.yaml` | 2.9.0+20 | 20 |
| Play Store (documented) | v2.8.6 | 19 |

The GitHub release v2.9.0 and `pubspec.yaml` 2.9.0+20 are consistent. The Play Store has accepted up to v2.8.6 (versionCode 19). The next release must use `versionCode` > 19 (i.e., 20 or higher).

## 9. Size optimization targets

| Area | Current | Target | Approach |
|------|---------|--------|----------|
| Onboarding videos | ~45.6 MB combined | 8–15 MB combined | Re-encode at 720p/1080p with CRF, evaluate VP9/AV1 |
| Native libraries | 3× ABIs in universal APK | Per-ABI APKs / AAB | `--split-per-abi`, App Bundle |
| Flutter engine | ~35–45 MB (estimate) | Same | Cannot reduce without Flutter changes |
| Dart AOT snapshot | Not yet measured | Same | R8 tree-shaking |
| DEX files | Not yet measured | Same | R8 minification |
| Resources | Not yet measured | Same | `shrinkResources`, remove unused |
| Images/fonts | Not yet measured | Same | WebP conversion, compression |
| Unused dependencies | Under review | Remove unused | Dependency audit |

## 10. Current status

**Completed.** The baseline above was established at commit
`8b50959a24698e478344afb9f854ab56f262d57e` on `production/complete-weekend`.
Optimization work was carried out on `optimization/android-app-size` and the
resulting production-signed artifacts were measured at version `2.9.1+21`.

| Result | Value |
|--------|-------|
| Universal APK | 108,682,607 bytes (108.68 MB), −17.3% |
| Play device download (arm64, 420 dpi) | 40,604,113 bytes (40.60 MB), −69.1% |
| ARM64 / ARM32 / x86_64 split APKs | 56.63 / 53.07 / 59.19 MB |
| AAB | 87,273,170 bytes (87.27 MB) |
| Onboarding videos | 24,271,504 bytes (24.27 MB), −46.8% |

See `docs/ANDROID_APK_SIZE_OPTIMIZATION_REPORT.md` for the full change list,
quality gates, checksums, verification results, and the documented tradeoffs
(the universal APK cannot reach 35–65 MB, and the 8–15 MB video target was not
met at the chosen H.264 720p quality gate).

## 11. Follow-up

1. Run the on-device smoke test listed in the optimization report before
   promoting the AAB to a production Play track.
2. Upload `Weekend-v2.9.1-release.aab` to Play and confirm the reported
   device-specific download size in the Play Console.
3. Keep releasing through the production-signed local build or configure the
   release workflow's production-signing secrets; never publish the
   debug-signed CI verification APK.