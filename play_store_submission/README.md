# Google Play Closed-Testing Submission Package

**App:** Weekend — Dating & Matchmaking
**Version:** 2.10.1 (version code 25)
**Package:** `com.zypherlabs.weekend`
**Prepared:** 2026-12-16
**Signing certificate SHA-256:** `15:B2:F9:...:CC:8C:25:94` (established release key)

## Contents

| File | Purpose |
|---|---|
| `Weekend-v2.10.1-release.apk` | Signed APK for manual install / QA. **Do not upload this to Play.** |
| `Weekend-v2.10.1-release.aab` | Signed bundle — **upload this** to the closed-testing track. |
| `SHA256SUMS.txt` | SHA-256 of both artifacts. |
| `assets/app-icon-512.png` | 512×512 launcher/store icon. |
| `assets/feature-graphic-1024x500.png` | Feature graphic. |
| `SHORT_DESCRIPTION.txt`, `FULL_DESCRIPTION.txt` | Store listing copy. |
| `RELEASE_NOTES.txt` | Release notes for this version. |
| `STORE_METADATA.txt` | URLs, category, audience, contact fields. |
| `APP_ACCESS_INSTRUCTIONS.md` | Reviewer steps; credentials are owner-supplied. |
| `DATA_SAFETY_WORKSHEET.md` | Data-safety worksheet (owner submits the form). |
| `CONTENT_RATING_PREP.md` | Anticipated content-rating answers. |
| `CLOSED_TESTING_INSTRUCTIONS.md` | Short pointer to the full guide. |
| `TESTER_FEEDBACK_TEMPLATE.md` | Tester feedback form. |
| `GOOGLE_PLAY_POLICY_CHECKLIST.md` | Policy checklist pointer. |
| `SCREENSHOTS_OWNER_ACTION.md` | Why screenshots are missing and how to capture them. |

## Important
- This package is **prepared, not submitted**. Nothing was uploaded to Play and
  no release was published.
- Final readiness: **BLOCKED — NOT READY FOR CLOSED TESTING**
  (see `docs/PLAY_STORE_CLOSED_TESTING_READINESS.md`).
- Owner actions are listed in `docs/OWNER_ACTION_REQUIRED.md`.
- The short/full descriptions here were corrected from the stale
  `docs/store-listing.md` draft: they no longer claim a voice-intro feature
  (no implementation / no RECORD_AUDIO permission) or server-side age
  enforcement that is not verified on the live backend, and they make no
  unverified advertising claim.

## Verification reminder
Before uploading, re-check:
`Get-FileHash Weekend-v2.10.1-release.aab -Algorithm SHA256` must equal
`c35dcfc13cb15042bcfd9214cd246132940233ccf1d0f8d58cd1b95607fcdb31`.
