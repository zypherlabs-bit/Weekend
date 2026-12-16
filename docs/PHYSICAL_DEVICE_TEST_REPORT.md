# Physical Device Test Report — Weekend 2.10.1+25

## Scope
Physical-device test matrix for the fresh release APK
(`play_store_submission/Weekend-v2.10.1-release.apk`). The objective is
certification on at least two physical Android devices from different
manufacturers or Android versions.

## Status

> **BLOCKED — NOT READY FOR PHYSICAL-DEVICE CERTIFICATION**

No physical devices were supplied. No physical install, launch or workflow
execution was performed. Emulator assets exist locally (`E:\android-avd\WeekendShot.avd`,
`E:\avds\weekend`) but emulator runs are **not** physical-device certification
and are not reported as such here. Static artifact verification is complete and
reported in `BUILD_PROVENANCE_REPORT.md`; it does not prove installability or
runtime behaviour.

## Device matrix (to be completed by owner)

| Slot | Device 1 | Device 2 |
|---|---|---|
| Manufacturer | Owner to supply | Owner to supply |
| Model | Owner to supply | Owner to supply |
| Android version | Owner to supply (ideally API 33+) | Owner to supply (ideally a different major version) |
| Play Protect certified | Owner to confirm | Owner to confirm |
| Installer | Sideload release APK | Sideload release APK |
| Result | NOT VERIFIED | NOT VERIFIED |

## Test plan and required result field

Each cell must be recorded as **PASS / FAIL / BLOCKED / NOT VERIFIED** with the
device, Android version and timestamp. No blank or assumed PASS is acceptable.

| # | Workflow | What to verify | Device 1 | Device 2 |
|---|---|---|---|---|
| 1 | Fresh install | APK installs; no "app not installed"; first launch reaches onboarding | NOT VERIFIED | NOT VERIFIED |
| 2 | Upgrade | Install over previous release; data preserved | NOT VERIFIED | NOT VERIFIED |
| 3 | Registration | 6-step signup incl. 18+ gate; profile created | NOT VERIFIED | NOT VERIFIED |
| 4 | Login / logout | Email/password, passkey, session restore after restart | NOT VERIFIED | NOT VERIFIED |
| 5 | Profile | Edit, photo upload (multiple), compression, delete, primary reorder | NOT VERIFIED | NOT VERIFIED |
| 6 | Permissions | GPS granted / denied / permanently denied; location services off | NOT VERIFIED | NOT VERIFIED |
| 7 | Discovery | Nearby and city results; distance rendering; no raw coordinates | NOT VERIFIED | NOT VERIFIED |
| 8 | Likes / matches | Like, pass, duplicate prevention, unmatch, match history | NOT VERIFIED | NOT VERIFIED |
| 9 | Messaging | Send, deliver, failure state, realtime arrival | NOT VERIFIED | NOT VERIFIED |
| 10 | Notifications | Permission prompt, foreground/background delivery, token refresh | NOT VERIFIED | NOT VERIFIED |
| 11 | Safety | Block, report, unblock, Safety Centre links | NOT VERIFIED | NOT VERIFIED |
| 12 | Background/foreground | Resume after backgrounding; no crash; session intact | NOT VERIFIED | NOT VERIFIED |
| 13 | Network conditions | Offline, slow network, server unavailable — graceful errors | NOT VERIFIED | NOT VERIFIED |
| 14 | Account deletion | Password re-auth; profile/photos/messages removed | NOT VERIFIED | NOT VERIFIED |
| 15 | Stability | No crash/ANR over a 30-minute session; logcat captured | NOT VERIFIED | NOT VERIFIED |

## Known constraints affecting these tests
- FCM remote push is inactive without Firebase configuration (OA-12); items 10
  can only be partially verified until that is supplied.
- Passkey tests require `assetlinks.json` for the RP host (OA-03).
- Live backend workflows need a real test account (OA-05) and owner-authorised
  read-only verification (OA-10).

## Evidence
- Static artifact evidence: `BUILD_PROVENANCE_REPORT.md`.
- Local emulator assets exist but no emulator certification was performed in
  this work; no screenshots are presented as device evidence.

## Issues discovered
No physical-device defects can be asserted because no device test occurred.
The absence of device evidence is itself a release blocker.

## Fixes completed
None possible without hardware. The test matrix above was prepared.

## Outstanding blockers
OA-04 (devices), plus OA-03, OA-05, OA-10, OA-12 for the affected rows.

## Exact next steps
1. Supply two devices meeting the matrix criteria.
2. Install the release APK from `play_store_submission/`.
3. Execute all 15 rows, recording PASS/FAIL/BLOCKED/NOT VERIFIED with evidence.
4. Fix genuine failures, rebuild/re-sign, and repeat affected rows.
5. Update this file with actual results before assessing readiness.

## Appendix A — preserved v2.9.0 detailed matrix (historical)

The previous version of this report (v2.9.0) contained a finer-grained checklist.
It is preserved here so no audit history is lost. All rows remained **NOT
TESTED / NOT VERIFIED** then and remain so now.

### Notification cases (all NOT VERIFIED)
- enabled / disabled
- Categories: New Matches, Messages, Message Likes, New Likes, Super Likes,
  Top Picks, Profile activity, Weekend Plans, Safety & Security,
  Account & Login, General
- foreground / background / terminated app state
- lock screen / banner / notification drawer presentation
- silent / sound / vibration behaviour
- category settings and OS permission denied / restored
- channel changed in Android settings
- tap → correct deep link; duplicate prevention
- app never claims to override Android notification controls

### Permission cases (all NOT VERIFIED)
- precise vs approximate location
- location denied / permanently denied
- camera / microphone (note: microphone is not requested in the 2.10.1 build)
- notifications permission
- Android app settings shortcuts
- unused-app permission reset
- no Contacts permission requested

### Location cases (all NOT VERIFIED)
- intro / runtime prompt / accuracy on/off
- updates / discovery radius / no permission / network failure
- no continuous GPS polling

### Core cases (all NOT VERIFIED)
- registration / email verification / login
- session restore / profile creation
- photo upload / editing / discovery / filters
- likes / matches / messaging / blocking / reporting
- Weekend Plans / account deletion / logout / restart

Disposable test accounts for destructive tests (e.g. account deletion) must be
created on the live project by the owner; never use real user accounts.
