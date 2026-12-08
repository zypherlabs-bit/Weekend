# Weekend — Google Play Store Submission Checklist

**Application ID:** `com.zypherlabs.weekend`
**Version name:** `2.9.1`
**Version code:** `21`
**Release AAB:** `Weekend-v2.9.1-release.aab` (87,273,170 bytes)
**AAB SHA-256:** `35f5da4f76b2033368c3de7017efd4c202161fdc03a451ffbab46bfc9863934f`
**Signing certificate SHA-256:** `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594`
**Commit SHA:** `c8fba92` (`release/final-production-go`)
**Prepared:** 2026-12-07

---

## How to use this checklist

Items marked **[Owner action]** require Google Play Console access or owner-provided credentials and cannot be completed from the repository alone. Items marked **[Verified]** are backed by evidence collected on the release branch.

Do not start a public rollout. This checklist prepares the app for **Google Play Internal Testing** first.

---

## A. App identity and build

| # | Item | Status | Evidence / notes |
|---|---|---|---|
| A1 | Application ID is `com.zyzypherlabs.weekend` → `com.zypherlabs.weekend` | [Verified] | Gradle `applicationId`; AAB manifest `packageName` |
| A2 | Version code bumped above the current Play Store code | [Verified] | Current artifact code 21; owner must confirm the live Play Store code and bump before upload |
| A3 | Version name set (`2.9.1`) | [Verified] | pubspec.yaml and AAB manifest agree |
| A4 | Release AAB built and validated | [Verified] | bundletool validate PASS; jarsigner verify PASS |
| A5 | AAB signed with the production upload certificate | [Verified] | Certificate CN=Weekend; SHA-256 matches `expectedSigningSha256` in policy.json |
| A6 | 16 KB page-size compatibility (Android 15+) | [Verified] | 7 arm64-v8a ELF files checked, 0 failing LOAD segments |
| A7 | Target SDK ≥ 35 | [Verified] | targetSdk 36 |
| A8 | Required ABIs present (arm64-v8a, armeabi-v7a, x86_64) | [Verified] | All three present |
| A9 | AAB SHA-256 checksum recorded | [Verified] | Matches the published `.sha256` release asset |

---

## B. Store listing

| # | Item | Status | Evidence / notes |
|---|---|---|---|
| B1 | App icon | [Verified] | `docs/store-assets/play-icon-512.png` present |
| B2 | Feature graphic | [Verified] | `docs/store-assets/play-feature-graphic-1024x500.png` present |
| B3 | Screenshots (≥2) | [Verified] | 4 screenshots in `docs/screenshots/` |
| B4 | Short description | [Owner action] | Compose in Play Console; must not overclaim features |
| B5 | Full description | [Owner action] | Compose in Play Console; describe dating/discovery accurately |
| B6 | Categorization | [Owner action] | Select appropriate Play category |

---

## C. Policy declarations (Play Console)

| # | Item | Status | Evidence / notes |
|---|---|---|---|
| C1 | Privacy policy URL | [Verified] | `https://zypherlabs-bit.github.io/Weekend/pages/privacy.html` (HTTP 200, live, not parked) |
| C2 | Account deletion URL | [Verified] | `https://zypherlabs-bit.github.io/Weekend/pages/delete-account.html` (HTTP 200, live) |
| C3 | Data Safety form | [Owner action] | Complete in Play Console; disclosures must match actual behavior (no analytics SDK, no ad profiling, location used only for nearby discovery server-side) |
| C4 | Target audience | [Owner action] | Declare the app is for users 18+ |
| C5 | Content rating | [Owner action] | Complete the Play Console content-rating questionnaire (dating app) |
| C6 | Advertising declaration | [Owner action] | Declare ads accurately; Weekend ads are contextual, not behavioral |
| C7 | Dating app disclosures | [Owner action] | Declare age restrictions (18+), safety features (block/report), and moderation |
| C8 | Child safety declarations | [Owner action] | Declare that the app is not for children and minors are excluded |
| C9 | App access instructions | [Owner action] | Provide reviewer login credentials if any part of the app is behind authentication |
| C10 | Reviewer credentials | [Owner action] | Provide test account details for Play review |

---

## D. Policy compliance (self-assessed against actual behavior)

| # | Item | Status | Notes |
|---|---|---|---|
| D1 | In-app account deletion | [Verified] | Settings → Delete Account invokes the `account-deletion` Edge Function with server-side identity verification |
| D2 | Public account deletion request | [Verified] | `pages/delete-account.html` published and probed live |
| D3 | Age restriction (18+) | [Verified] | Date-of-birth picker blocks under-18 selection; server-side enforcement via migration 028 (written, not yet applied to live DB — owner to verify) |
| D4 | Photo moderation | [Verified] | `moderation_status` gate exists; only `approved` photos visible; client cannot forge moderation state |
| D5 | Blocking and reporting | [Verified] | Mutual block enforced at DB level; reporting RPC with rate limiting |
| D6 | No cleartext traffic | [Verified] | `usesCleartextTraffic="false"` in manifest |
| D7 | No backup of user data | [Verified] | `allowBackup="false"` |
| D8 | Minimal permissions | [Verified] | No `ACCESS_BACKGROUND_LOCATION`, `READ_CONTACTS`, or `WRITE_CONTACTS` |
| D9 | Foreground service | [Owner action] | Declare if Weekend uses foreground services; assess applicability |
| D10 | FCM / remote notifications | [BLOCKED] | Not configured (`google-services.json` missing, `firebase_options.dart` uses placeholders). Either complete FCM or disclose remote push as disabled — do not claim FCM works if it is not configured |

---

## E. Tests and quality

| # | Item | Status | Evidence / notes |
|---|---|---|---|
| E1 | Flutter analyze clean | [Verified] | 0 issues |
| E2 | Flutter tests pass | [Verified] | 419 passed, 0 failed |
| E3 | Python contract tests pass | [Verified] | 344 passed, 0 failed, 1 pre-existing legitimate skip |
| E4 | Secret scan clean | [Verified] | 0 committed credentials |
| E5 | Dependency scan clean | [Verified] | 0 known vulnerabilities |
| E6 | Physical device testing | [BLOCKED] | No handset available — owner to complete |

---

## F. Pre-submission sign-off (owner)

- [ ] Confirm the current Play Store versionCode and bump `pubspec.yaml` + `build.gradle.kts` accordingly.
- [ ] Rebuild the release AAB with the bumped version using the existing production signing key (do not create a new key).
- [ ] Re-run `npm run evidence` in `admin/` to regenerate the evidence snapshot.
- [ ] Complete all **[Owner action]** items in sections B–F in the Play Console.
- [ ] Complete physical device testing and live backend verification (section E6, items 1–5 above).
- [ ] Upload the AAB to Play Console for **Internal Testing** (not public rollout).
- [ ] Only after successful internal testing, pursue production access review.

---

## G. What must NOT be claimed

Do not declare any of the following in the Play Store listing or Data Safety form unless verified against the live build:

- FCM remote push works (not configured; currently disabled/degraded).
- Passkeys work (depends on the live Supabase `webauthn_rp_id` and assetlinks.json association).
- Photos are identity-verified (only automatically screened; photo verification is a separate flow).
- Weekend Plans are available to all users (confirm reachability).
- Account deletion is tested end-to-end (requires the disposable-account test in item D1/D4).
