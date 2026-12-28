# Physical Device Test Report — Weekend v2.9.0

**Status:** BLOCKED — no Android handset is attached to this machine.

Per the execution mandate, no device-test results are fabricated. Every row below is **NOT TESTED** until a device is provided and the signed release APK is installed on it.

## Required device matrix

| # | Device | Android version | Memory class | Purpose |
|---|--------|-----------------|--------------|---------|
| 1 | (not provided) | 13+ | — | Primary device |
| 2 | (not provided) | materially different version | — | Secondary device / emulator |
| 3 | (not provided) | — | lower-memory / mid-range | where available |

## Test cases (all NOT TESTED)

| Area | Case | Status | Device | Android | Evidence |
|------|------|--------|--------|---------|----------|
| Notification | enabled | NOT TESTED | | | |
| Notification | disabled | NOT TESTED | | | |
| Notification | New Matches category | NOT TESTED | | | |
| Notification | Messages category | NOT TESTED | | | |
| Notification | Message Likes category | NOT TESTED | | | |
| Notification | New Likes category | NOT TESTED | | | |
| Notification | Super Likes category | NOT TESTED | | | |
| Notification | Top Picks category | NOT TESTED | | | |
| Notification | Profile activity | NOT TESTED | | | |
| Notification | Weekend Plans | NOT TESTED | | | |
| Notification | Safety & Security | NOT TESTED | | | |
| Notification | Account & Login | NOT TESTED | | | |
| Notification | General | NOT TESTED | | | |
| Notification | foreground / background / terminated | NOT TESTED | | | |
| Notification | lock screen / banner / drawer | NOT TESTED | | | |
| Notification | silent / sound / vibration | NOT TESTED | | | |
| Notification | category settings + OS permission denied/restored | NOT TESTED | | | |
| Notification | channel changed in Android settings | NOT TESTED | | | |
| Notification | tap → correct deep link | NOT TESTED | | | |
| Notification | duplicate prevention | NOT TESTED | | | |
| Notification | app never claims to override Android controls | NOT TESTED | | | |
| Permission | precise / approximate location | NOT TESTED | | | |
| Permission | location denied / permanently denied | NOT TESTED | | | |
| Permission | camera / microphone | NOT TESTED | | | |
| Permission | notifications | NOT TESTED | | | |
| Permission | Android app settings shortcuts | NOT TESTED | | | |
| Permission | unused-app permission reset | NOT TESTED | | | |
| Permission | no Contacts permission requested | NOT TESTED | | | |
| Location | intro / runtime prompt / accuracy on/off | NOT TESTED | | | |
| Location | updates / discovery radius / no permission / network failure | NOT TESTED | | | |
| Location | no continuous GPS polling | NOT TESTED | | | |
| Core | registration / email verification / login | NOT TESTED | | | |
| Core | session restore / profile creation | NOT TESTED | | | |
| Core | photo upload / editing / discovery / filters | NOT TESTED | | | |
| Core | likes / matches / messaging / blocking / reporting | NOT TESTED | | | |
| Core | Weekend Plans / account deletion / logout / restart | NOT TESTED | | | |

## Disposable test accounts

To be created on the live Supabase project (never real users) for destructive tests such as account deletion.

## Owner action required

Provide at least one physical Android 13+ handset and one additional device/emulator, then run the matrix above against the signed release APK and record PASS/FAIL with device model, Android version, app version and evidence.
