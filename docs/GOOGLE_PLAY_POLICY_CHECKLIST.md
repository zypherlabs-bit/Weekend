# Google Play Policy Compliance Checklist — Weekend 2.10.1+25

## Scope
Official Google Play requirements applicable on the assessment date
**2026-12-16**, for a **new personal developer account** and a dating app.
Primary sources were consulted; nothing below is inferred from memory alone.

Primary sources:
- [Target API level requirements](https://support.google.com/googleplay/android-developer/answer/11926878)
  — new apps and updates must target Android 16 (API 36) from 31 Aug 2026.
- [App testing requirements for new personal accounts](https://support.google.com/googleplay/android-developer/answer/14151465)
  — closed test, ≥12 testers opted in continuously for ≥14 days.
- [Account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111)
  — in-app path **and** functional web link.
- [Create and set up your app](https://support.google.com/googleplay/android-developer/answer/9859152)
  — AAB, versionCode rules, store listing fields/assets, contact email.
- [Child Safety Standards policy](https://support.google.com/googleplay/android-developer/answer/9878809)
  — applies to Social and Dating apps; self-certification required.
- [AI-Generated Content policy](https://support.google.com/googleplay/android-developer/answer/15899442)
  — relevant to Gemini-backed edge functions.

## Checklist

| Requirement | Status | Evidence / note |
|---|---|---|
| Target Android 16 (API 36) | **PASS** | Manifest `<uses-sdk targetSdkVersion="36">`; requirement effective 2026-08-31 |
| Minimum SDK reasonable | **PASS** | minSdk 24 (Credential Manager requirement) |
| 64-bit support | **PASS** | AAB contains `arm64-v8a` and `x86_64` `libapp.so` |
| Android App Bundle for new app | **PASS** | `Weekend-v2.10.1-release.aab` built and signed |
| Play App Signing compatibility | **OWNER** | Existing cert `15B2F9…2594`; enrolment decision pending (OA-09) |
| Version code strictly increasing | **PASS** | 25 > previous 24; max 2,100,000,000 not approached |
| Package name permanent | **PASS** | `com.zypherlabs.weekend` |
| Permissions declared | **PASS** | INTERNET, ACCESS_NETWORK_STATE, CAMERA (QR), coarse/fine location (nearby), POST_NOTIFICATIONS, biometric |
| Location justification | **PASS** | Nearby discovery; ~2 km grid + geohash, coarse distance shown; no background location |
| Camera / photo compliance | **PASS** | Photo Picker, no storage permission; camera only for QR scanner |
| No background location | **PASS** | Not requested |
| Insecure HTTP | **PASS** | `usesCleartextTraffic=false`, strict network security config |
| Debuggable release build | **PASS** | no `android:debuggable`; production signing only |
| Data safety form | **WORKSHEET READY** | `play_store_submission/DATA_SAFETY_WORKSHEET.md`; owner must submit |
| Content rating | **PREP READY** | Dating/UGC → expect Mature 17+; owner completes questionnaire |
| Target audience 18+ / not for children | **PASS (app)** / **OWNER (form)** | Signup 18+ gate; child-safety self-cert pending |
| Privacy policy URL | **PARTIAL** | Verified GitHub Pages URL, linked in-app; owner identity/domain pending |
| Account deletion in-app | **PASS** | Settings → Delete Account with password re-auth |
| Account deletion web link | **BLOCKED** | Page reachable but no form endpoint; email fallback only (OA-02) |
| App access / reviewer credentials | **BLOCKED** | Owner must provide a real test account (OA-05) |
| UGC moderation | **PARTIAL** | Report/block/unmatch/support implemented; human moderation SLA owner decision |
| Child Safety Standards | **BLOCKED** | Policy page + reporting exist; self-certification and adult-floor migration pending (OA-07) |
| Developer contact email | **BLOCKED** | No verified monitored mailbox (OA-01) |
| Store listing: name/short/full | **READY** | `SHORT_DESCRIPTION.txt`, `FULL_DESCRIPTION.txt` (corrected) |
| App icon 512×512 | **READY** | `assets/app-icon-512.png` |
| Feature graphic 1024×500 | **READY** | `assets/feature-graphic-1024x500.png` |
| Phone screenshots 2–8 | **BLOCKED** | None captured for current build; none fabricated (OA-06) |
| Advertising declaration | **OWNER** | No ad SDK in `pubspec.yaml`; own `serve-ad` backend exists — confirm actual behaviour |
| AI-generated content | **OWNER** | Gemini edge functions: translation, photo verification, icebreakers, date ideas — disclose if applicable |
| Closed testing 12/14 | **PREPARED** | Guide, invitation, feedback template and schedule created; not yet run |

## Issues discovered
- Store listing draft in `docs/store-listing.md` is stale (2.8.6) and claims a
  voice-intro feature that has no wired implementation and no RECORD_AUDIO
  permission, plus server-side age enforcement that is not verified live.
  The submission-package copy has been corrected to avoid unverifiable claims.
- Play requires a functional web deletion resource; current page is informative
  with an unverified email fallback.

## Fixes completed
- Verified target API 36 and 64-bit libraries in the actual artifacts.
- Added in-app links to all six policy pages, including deletion.
- Prepared corrected store copy, data-safety worksheet and content-rating prep.

## Outstanding blockers
OA-01, OA-02, OA-05, OA-06, OA-07, OA-08, OA-14.

## Exact next steps
1. Complete the blocked items above in Play Console.
2. Submit the Data Safety form using the worksheet, matching actual behaviour.
3. Complete Child Safety self-certification and content-rating questionnaire.
4. Upload only the AAB to the closed-testing track after owner authorisation.

## Closed-testing note (official rule)
A new personal account must run a **closed test** (internal testing does not
qualify) with **at least 12 testers opted in continuously for 14 days** when
applying for production access. Opting out and back in resets the 14-day clock.
Recruit 15–18 testers to provide a buffer. No tester identities or records were
fabricated in this package.
