# Weekend — Google Play Console Readiness Checklist (Owner Review)

**Date:** 2026-12-31
**Package:** `com.zypherlabs.weekend`
**Version:** 2.10.1 (versionCode 25)
**Signed AAB:** `play_store_submission/Weekend-v2.10.1-release.aab`
**Status:** Prepared for owner review — nothing was uploaded or submitted.

> Mark each item `DONE` (verified), `OWNER` (owner must provide/confirm in Play
> Console), or `N/A`. This checklist is a review aid, not a claim of compliance.

## 1. Access and identity

| # | Item | Status | Evidence / owner action |
|---|---|---|---|
| 1.1 | Play Console account access for the owner/developer | OWNER | Owner logs in to the correct developer account |
| 1.2 | Application ID `com.zypherlabs.weekend` matches the app in Console | DONE | `android/app/build.gradle.kts` line 152 |
| 1.3 | Version code **25** has never been uploaded to any track | OWNER | Owner confirms no prior upload of code 25 (B9) |
| 1.4 | Version name 2.10.1 | DONE | `android/app/build.gradle.kts` / `pubspec.yaml` |

## 2. Release signing

| # | Item | Status | Evidence |
|---|---|---|---|
| 2.1 | Original signing key (no replacement) | DONE | `keytool` SHA-256 `15B2F91A…C2594` |
| 2.2 | AAB signed with that key | DONE | `apksigner verify --print-certs` → `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594` (v2, 1 signer) |
| 2.3 | APK signed with that key | DONE | same cert digest |
| 2.4 | Artifact checksums recorded | DONE | `SHA256SUMS.txt` matches recomputed SHA-256 for APK + AAB |
| 2.5 | Play App Signing key (upload key vs app-signing key) configured | OWNER | Confirm in Console → App integrity |

## 3. Target API and permissions

| # | Item | Status | Evidence |
|---|---|---|---|
| 3.1 | Target API meets current Play requirement | DONE | `targetSdk = flutter.targetSdkVersion` (Flutter 3.41.9) |
| 3.2 | `minSdk 24` (Credential Manager / Passkeys) | DONE | `android/app/build.gradle.kts` line 153 |
| 3.3 | Location permissions declared with purpose | DONE | manifest + in-app location-settings rationale |
| 3.4 | Camera/notification/microphone permissions declared | DONE | manifest + permissions screen |

## 4. Store listing assets

| # | Item | Status | Evidence / owner action |
|---|---|---|---|
| 4.1 | App icon | DONE | `assets/icons/` + `flutter_launcher_icons` |
| 4.2 | Feature graphic | OWNER | Confirm presence in Console (or add) |
| 4.3 | Phone screenshots (≥2) | OWNER | `SCREENSHOTS_OWNER_ACTION.md` — capture on device/emulator |
| 4.4 | Short description | DONE | `SHORT_DESCRIPTION.txt` |
| 4.5 | Full description | DONE | `FULL_DESCRIPTION.txt` |
| 4.6 | Category (dating/social) | OWNER | Confirm category selection |

## 5. Policy links and declarations

| # | Item | Status | Evidence / owner action |
|---|---|---|---|
| 5.1 | Privacy policy URL (live, not parked) | OWNER | Confirm published URL; `docs/privacy` |
| 5.2 | Terms & conditions | OWNER | Confirm published URL |
| 5.3 | Account-deletion web URL | DONE | `docs/pages/delete-account.html` + `account-deletion-web` Edge Function |
| 5.4 | Data safety declaration form | PARTIAL | `DATA_SAFETY_WORKSHEET.md` prepared; owner completes Console form |
| 5.5 | Content rating questionnaire | PARTIAL | `CONTENT_RATING_PREP.md` prepared; owner completes |
| 5.6 | Ads declaration (if any ad SDKs) | OWNER | Confirm no ad SDK in release (Weekend uses first-party ads only) |
| 5.7 | User-generated content moderation plan | DONE | report/block/unmatch + `moderation_events` + photo-verification |

## 6. Safety and dating-app requirements

| # | Item | Status | Evidence |
|---|---|---|---|
| 6.1 | Age eligibility (18+) enforced | DONE | signup wizard age gate + `adult_only_enforcement` |
| 6.2 | Blocking | DONE | `blocks` table + `enforce_block_unwind` |
| 6.3 | Reporting | DONE | `reports` + `submit_report` RPC |
| 6.4 | Sexual content restrictions | OWNER | Confirm policy + moderation coverage |
| 6.5 | Child safety | DONE | age gate + reporting categories for underage |
| 6.6 | Account deletion (in-app + web) | DONE | `delete_user_account` + web deletion path |

## 7. Closed testing eligibility

| # | Item | Status | Evidence / owner action |
|---|---|---|---|
| 7.1 | Closed-testing track created | OWNER | Create internal/closed track in Console |
| 7.2 | Tester email list (≥12 testers recommended; 20 for 14 days to meet the new personal-app requirement) | OWNER | `TESTER_FEEDBACK_TEMPLATE.md` + `CLOSED_TESTING_INSTRUCTIONS.md` |
| 7.3 | Tester onboarding (opt-in link) | OWNER | Generate from Console |
| 7.4 | Testing duration met | OWNER | New personal-account requirement: 12+ testers for 14 continuous days |
| 7.5 | Reviewer app-access instructions | DONE | `APP_ACCESS_INSTRUCTIONS.md` (test credentials path) |

## 8. Blocked / not-verifiable in this session

- Physical-device end-to-end flows on **two** devices (only one device, Infinix
  X6525, was available — single-device install/launch verified).
- `spatial_ref_sys` vendor disposition (EXT-04) — Supabase vendor action still
  outstanding; does not block Play submission but is a security residual.
- Local disposable PostGIS migration replay — blocked by host `0xC0000142`
  PostgreSQL backend crash (antivirus/DEP).

## Owner actions (exact)

1. Log in to Play Console and confirm package + version code 25 never uploaded.
2. Configure Play App Signing (upload key) and confirm the signing cert.
3. Publish the privacy policy and terms at live URLs; enter them in Console.
4. Complete the Data safety form and Content rating questionnaire (worksheets prepared).
5. Upload screenshots / feature graphic.
6. Create the closed-testing track, add ≥12 testers, and run 14+ days.
7. Confirm second physical device for cross-account live testing.
8. Obtain Supabase vendor response on `spatial_ref_sys`.

No upload or submission was performed in this session.
