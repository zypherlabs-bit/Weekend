# Owner Action Required — Weekend 2.10.1+25

Nothing in this list was fabricated or silently substituted. Each item needs
the account owner's decision, credential, device, or authorisation. Items are
ordered by impact on Google Play closed testing.

| ID | Priority | Action | Why it blocks / affects release |
|---|---|---|---|
| OA-01 | **Critical** | Supply the legal operator name, monitored support/privacy/legal/safety email addresses, jurisdiction and a canonical owned domain. Then update `docs/pages/*.html`, `admin/data/policy.json`, `lib/config/legal_links.dart` and the store listing. | `weekend.app` is parked; all contact mailboxes are placeholders. Play requires a functional privacy policy and a real support email. No legal identity was invented. |
| OA-02 | **Critical** | Make `https://zypherlabs-bit.github.io/Weekend/pages/delete-account.html` a functional deletion request resource (form or monitored mailbox), and confirm the mailbox is checked. | Play requires a functional web link where users can request account deletion. The page currently has an email fallback only. |
| OA-03 | High | Serve `/.well-known/assetlinks.json` for the WebAuthn RP host with package `com.zypherlabs.weekend` and SHA-256 `15B2F91A...2594`. | Passkeys and the verified HTTPS app link will not complete without Digital Asset Links. |
| OA-04 | **Critical** | Lend two physical Android devices from different manufacturers/OS levels and run the matrix in `PHYSICAL_DEVICE_TEST_REPORT.md`. | No physical-device certification exists. Emulator results must not be presented as physical testing. |
| OA-05 | **Critical** | Create a real reviewer test account and supply working credentials plus a navigation script in Play Console (App access). | Play reviewers cannot test a sign-in-gated app without credentials. |
| OA-06 | **Critical** | Capture 2–8 real-device phone screenshots of the current 2.10.1 build. | Existing screenshots are stale onboarding captures and predate the current build/code. None were fabricated. |
| OA-07 | **Critical** | Complete the Play Console Child Safety Standards self-certification for a dating app; nominate a monitored child-safety contact; authorise (after backup) applying the held adult-floor migration 028 to the live project. | Required for social/dating apps. Migration 028 is not verified as applied to the live database. |
| OA-08 | **Critical** | Confirm that version code **25** has never been uploaded to the Play Console. If it has, bump to the next unused code and rebuild both artifacts. | Play rejects duplicate/lower version codes. Code 24 is already consumed. |
| OA-09 | High | Decide Play App Signing enrolment. Keep the existing release key; do not rotate or replace it for this first upload. | Changing the signing identity permanently breaks updatability. |
| OA-10 | High | Authorise safe, read-only live-backend verification (project identity, RLS policy state, storage policies, edge-function deployment). No migration or RLS change without written approval. | Live configuration is currently **NOT VERIFIED**; only static repository evidence exists. |
| OA-11 | High | Verify a backup and restore of the live Supabase project, and provide written authorisation before any migration is applied. | Required by the existing NO-GO production readiness reports; no destructive DB work was performed here. |
| OA-12 | High | Provide Firebase configuration (`WEEKEND_FIREBASE_*` values) for FCM push notifications and decide whether to add `google-services.json`. | Without it, remote push is inactive (the app degrades to Realtime foreground delivery). No placeholder was shipped. |
| OA-13 | Medium | Triage residual backend risks: held migration 029 (`spatial_ref_sys`, vendor action), F6-R banned-caller check, F9-R deterministic referral codes, F12 default grants, F14-R Gemini rate limits, FL-12 HMAC keying, D1 Play Integrity. | Documented but not fixed: production changes require authorisation. |
| OA-14 | Medium | Decide ads and AI disclosures for Data Safety: no third-party ad SDK is in `pubspec.yaml`, but ads tables and a `serve-ad` edge function exist; Gemini edge functions generate content. Confirm content rating (expect Mature 17+). | Declarations must match actual behaviour; nothing was invented. |
| OA-15 | Medium | Add a corrective note to the mislabeled public `v2.10.0` GitHub release (assets were `2.9.3+23`). Do not delete or overwrite existing assets/tags. | Existing release history must be preserved but the mismatch must be disclosed. |
| OA-16 | Medium | Decide disposition of dead root `app/src/main/java/com/example/*.kt` files (unreferenced by the Flutter Android module) and stale debug-signed APKs in the repo root. | Not deleted here to avoid removing potential owner work; they can confuse future audits. |

## What has deliberately NOT been done
- No PR #7 merge, no GitHub release published, no tag created for this build.
- No upload to Google Play, no production deployment, no migration applied.
- No staging project or credentials invented, per the owner's instruction.
- No dummy users, mock auth, simulated backend success or fabricated evidence.
- No legal entity, address, domain ownership or contact identity invented.
