# Physical / emulator device results

**Physical device: NOT AVAILABLE.** `adb devices -l` on 2026-12-13 showed only
`emulator-5554` (Android 16, sdk_gphone64_x86_64). No claim of physical-device
verification is made.

## Emulator smoke test (executed)

| Item | Result |
|---|---|
| Release APK installed | PASS (`adb install -r`) |
| Launch | PASS — `com.zypherlabs.weekend/.MainActivity` focused |
| Welcome/onboarding rendered | PASS — "Welcome to Weekend", "Next", "Sign in" |
| Onboarding page 2 | PASS — "Discover & Connect" |
| Guest entry | Absent (expected, `GUEST_MODE_ENABLED=false`) |

Evidence: `emulator_release_launch.png`, `emulator_release_launch_ui.xml`,
`emulator_onboarding_2_ui.xml`.

## Not tested (needs a physical device + staging accounts)

Registration, login, session restoration, location permission, profile
creation, photo upload, discover, like/pass, matching, chat, realtime,
notifications, profile editing, blocking, reporting, logout, account deletion,
weak network, network loss/recovery, backgrounding, restart, battery, memory,
image loading, push notifications.

Owner checklist: `../PHYSICAL_DEVICE_VERIFICATION.md`.
