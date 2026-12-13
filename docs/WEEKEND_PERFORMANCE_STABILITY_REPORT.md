# Weekend Performance and Stability Report

**Branch:** `release/weekend-production-go`
**Commit:** `e3a404ef88d5b1a20c3b7f65267e3bbb5d4e9c2d`
**Date:** Tue Dec 08 2026
**Application ID:** `com.zypherlabs.weekend`
**Version:** 2.9.1+21

## 1. Measurement status: NOT MEASURED

No physical Android devices and no profiling instrumentation are available in this environment. No performance numbers were measured, and none are invented or claimed.

| Metric | Measured? | Device / OS / Conditions | Value |
|--------|-----------|--------------------------|-------|
| Cold startup | No | — | — |
| Memory consumption | No | — | — |
| Profile image loading | No | — | — |
| Swipe responsiveness | No | — | — |
| Chat loading | No | — | — |
| Network usage | No | — | — |
| App crashes | No | — | — |
| ANRs | No | — | — |
| Background activity | No | — | — |
| Battery consumption | No | — | — |

## 2. Build-level indicators (configuration only, not measurements)

| Indicator | Value | Notes |
|-----------|-------|-------|
| APK size | 108,682,463 bytes (103.6 MB) | Universal APK (all 3 ABIs) |
| AAB size | 87,279,264 bytes (83.2 MB) | Play App Bundle (per-device delivery) |
| Native ABIs | arm64-v8a, armeabi-v7a, x86_64 | 64-bit + 32-bit support |
| R8 minification | Enabled | `isMinifyEnabled = true`, `isShrinkResources = true` |
| Tree-shaken icons | MaterialIcons + CupertinoIcons tree-shaken | ~98% reduction |

These are build artifacts, not runtime performance measurements.

## 3. Remediation path (owner action)

When physical devices become available:

1. Install the signed release APK on each device tier.
2. Measure cold startup, memory, image loading, swipe responsiveness, chat loading, network usage, crashes, ANRs, background activity, and battery.
3. Record device model, Android version, and test conditions for each measurement.
4. Use actual measurements only — no estimated or invented values.
5. Update this report with results.

Until then: **NOT_MEASURED.** Critical performance and stability defect resolution is a mandatory gate for Decision B.
