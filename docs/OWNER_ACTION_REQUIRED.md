# Owner Action Required — Weekend 2.10.1+25 (deletion remediation)

**Date:** 2026-12-20. Nothing below was fabricated or silently substituted.
Ordered by impact on Google Play closed testing. Status of the two mission
blockers: **Backend = PARTIALLY RESOLVED**; **Account deletion = IMPLEMENTED
— DEPLOYMENT REQUIRED**. Overall: **BLOCKED — NOT READY** until the Critical
items close.

| ID | Priority | Action | Why |
|---|---|---|---|
| OA-01 | **Critical** | Supply legal operator name, jurisdiction, monitored support/privacy/legal/safety mailboxes and a canonical owned domain (or confirm keeping GitHub Pages). Update `docs/pages/*.html`, `admin/data/policy.json`, `lib/config/legal_links.dart`, store listing. | Play needs a real privacy policy + support contact. `weekend.app` is parked; mailboxes are placeholders. No identity invented. |
| OA-02 | **Critical** | Approve + execute deployment: verified backup → migration **047** → deploy `account-deletion` + `account-deletion-web` → publish `delete-account.html` → verify the live URL end-to-end on staging, then enter it in Play Console. Exact steps: `PRODUCTION_DEPLOYMENT_RUNBOOK.md` §7. | Code is complete but **not deployed**; Play requires a functional web resource. A local page is not compliance. |
| OA-03 | High | Serve `/.well-known/assetlinks.json` for the WebAuthn RP host (package `com.zypherlabs.weekend`, existing cert SHA-256 `15B2F9…2594`). | Passkeys/app links incomplete without Digital Asset Links. |
| OA-04 | **Critical** | Lend two physical Android devices (different manufacturers/OS) and run the deletion + recovery matrix. | No physical-device certification exists; emulator ≠ device. |
| OA-05 | **Critical** | Create a real reviewer test account + credentials + navigation script in Play Console (App access), incl. deletion path instructions. | Reviewers cannot test a sign-in-gated dating app without it. |
| OA-06 | **Critical** | Capture 2–8 current-build phone screenshots. | Existing screenshots predate this build. None fabricated. |
| OA-07 | **Critical** | Complete Child Safety Standards self-certification (dating app); nominate monitored child-safety contact; authorise (after backup) verifying/applying migration 028 live if reconciliation shows it missing. | Required for Social/Dating. 028 live state NOT VERIFIED. |
| OA-08 | **Critical** | Confirm versionCode **25** unused in Play Console. Then rebuild APK+AAB **on the machine holding `key.properties`** (this environment has no signing key and the prior signed artifacts were on the lost checkout), verify targetSdk 36 + cert `15B2F9…2594`, checksum, and supply artifacts. | Source is now `2.10.1+25` with remediation changes — old artifacts are stale; Play rejects reused codes. Do not rotate the signing identity. |
| OA-09 | High | Decide Play App Signing enrolment; keep existing release key for first upload. | Changing signing identity breaks updatability permanently. |
| OA-10 | **Critical** | Supply a **valid** Supabase management access token (or read-only DB URL) via secure env — the previously supplied token returned HTTP 401, and the `.env` holding probe credentials was on the now-unavailable drive. Authorise read-only live reconciliation (migration history, RLS/storage policy state, function versions). | Live schema state is NOT VERIFIED. Never paste secrets into chat. |
| OA-11 | High | Verify backup + restore drill of the live project; written approval before any migration (047 included). | Runbook §1.3; no destructive DB work without it. |
| OA-12 | High | Provide Firebase config (`WEEKEND_FIREBASE_*`) / decide on `google-services.json`. | Without it remote push is inactive (Realtime foreground only). |
| OA-13 | Medium | Triage residuals: F6-R banned-caller check, F9-R referral codes, F12 default grants, F14-R Gemini rate limits, FL-12 HMAC keying, D1 Play Integrity; plus deletion hardening (AAL2 step-up, mobile rate limit, status-token expiry). | Documented needs owner-approved live changes. |
| OA-14 | Medium | Confirm Data Safety ads/AI declarations (Gemini functions exist; no ad SDK in pubspec but `serve-ad` backend exists) + content rating (expect Mature 17+); complete deletion questions with the OA-02 URL. | Declarations must match behaviour. |
| OA-15 | Medium | Add corrective note to mislabeled public `v2.10.0` GitHub release (assets were `2.9.3+23`). Don't delete/overwrite assets or tags. | Preserve history, disclose mismatch. |
| OA-16 | Medium | Decide disposition of dead root `app/src/main/java/com/example/*.kt` and stale debug-signed APKs in repo root. | Confuses audits; not deleted here. |
| OA-17 | **Critical** | Counsel approval: exact retention period(s), legal basis and jurisdiction for safety/fraud/legal retention exceptions; then publish in privacy policy + deletion page + app dialog copy. | Implementation/disclosure exist, but no period/basis may be invented. |
| OA-18 | High | Recover or accept loss of unpublished local commits `61e064b`/`bc0ad37` (original E: checkout unavailable in this environment). This branch was reconstructed from `9fc0375` + recreated legal links + version `2.10.1+25` + formatting. Confirm no other local-only work (keys, artifacts, `.env`) is unrecoverable; re-supply signing material securely on the build machine. | Prevents silent loss of preparation work; explains base differences. |

## Deliberately NOT done

- No production migration/RLS change, no live data modification, no deploy.
- No AAB upload, no GitHub release, no PR merge, no signing-identity change.
- No fabricated domain, mailbox, legal entity, retention period or evidence.
- Destructive deletion testing only on disposable/staging accounts (none run
  live); the full local replay + lifecycle suite passed instead.
