# Phase K — Physical Android Device Verification

**Status: PHYSICAL DEVICE NOT AVAILABLE.** Only an emulator is attached.

## Attached devices (`adb devices -l`, 2026-12-13)

```text
emulator-5554   device   product:sdk_gphone64_x86_64 model:sdk_gphone64_x86_64 device:emu64xa transport_id:2
```

No physical Android device is connected, so physical-device verification is
**NOT CLAIMED**. The emulator results are recorded below.

## Emulator results (executed)

| Item | Value |
|---|---|
| OS | Android 16 |
| Model | sdk_gphone64_x86_64 (Google emulator) |
| Release APK | 108,896,671 bytes (~103.9 MiB) |
| Release AAB | 87,373,287 bytes (~83.3 MiB) |
| Version | 2.10.0 (versionCode 24) |
| Package | `com.zypherlabs.weekend` |
| minSdk / targetSdk | 24 / 36 |
| Signer | CN=Weekend, O=ZypherLabs (SHA-256 15b2f91a…c2594) |
| Install | PASS |
| Launch | PASS — MainActivity focused |
| Welcome onboarding | PASS |
| Onboarding page 2 | PASS |
| Guest entry | Absent (expected) |

Evidence: `reports/phase_k/evidence/emulator_release_launch.png`,
`emulator_release_launch_ui.xml`, `emulator_onboarding_2_ui.xml`.

## Owner-facing physical-device checklist

Connect a real device (`adb devices` must show it), then test:

1. Clean install of the release APK.
2. Registration and login (staging account).
3. Session restoration after process kill.
4. Location permission grant/deny.
5. Profile creation and photo upload.
6. Discover, like, pass, match.
7. Chat and realtime message delivery.
8. Notifications (foreground/background).
9. Profile editing.
10. Block and report.
11. Logout.
12. Account deletion (dedicated staging account).
13. Weak network, network loss and recovery.
14. Background/foreground and app restart.
15. Battery and memory observation.
16. Image loading and push notifications.

Record manufacturer, model, Android version, build, result and screenshot for
each. Do not mark this report PASS without a physical device.
