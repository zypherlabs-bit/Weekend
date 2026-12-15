# Remediation Tracker — Weekend

**Date:** 2026-12-14 · Owners are roles (assign names in GitHub). "Gate bound" = latest gate the item may remain open past.

## Done this pass (2026-12-14) — verified

All FIXED items in `MASTER_ENGINEERING_AUDIT.md` §3 / `SECURITY_RISK_REGISTER.md`: FL-01/02/03/04/05/06/07/10/13/14/15, F1–F5, F7, F8, F9(partial), F11, F13, F14a, F15, A1–A11, W1–W6, D2, S1–S3, migration 046 + local-suite alignment, edge-function typecheck cleanup, Python-suite stale-test repairs (case bug, M3 path, card path, age contract), staging-suite alignment, SBOM regeneration.

## Open — code residuals (engineering-owned)

| ID | Item | Owner | Gate bound |
|---|---|---|---|
| F6-R | Migration 047: `caller_account_blocked` in `get_nearby_profiles`; exclude banned likers in `get_received_likes`; catalog sweep for F12 default-ALL grants (TRUNCATE/REFERENCES/TRIGGER) | Backend | Before PRODUCTION GO |
| F9-R | Random (CSPRNG) referral codes + backfill; restrict `lookup_referral_inviter` | Backend | Before PUBLIC RELEASE |
| F14-R | Per-caller rate limits on Gemini edge functions; send-notification length caps + CORS preflight; `plan_invitation` ordering fix | Backend | Before PUBLIC RELEASE |
| FL-09 | Typed error propagation in repositories (stop error-as-empty) | Flutter | Before PUBLIC RELEASE |
| FL-12 | Server-issued invite tokens replacing anon-key HMAC | Backend+Flutter | Before PUBLIC RELEASE |
| FL-16 | Split `weekend_provider.dart`/`models.dart` god objects behind repository seams | Flutter | Time-bound refactor (post-release ok if tracked) |
| FL-17 | Session storage on `FlutterSecureStorage` adapter; verify on device | Flutter | Before PUBLIC RELEASE |
| FE-TEST-01 | Remap 8 skipped `test_profile_card.py` assertions to redesigned card + profile detail screen; add behaviour tests for detail screen | Frontend QA | Before PUBLIC RELEASE |
| W6-R | `dart format` sweep commit (then drop `continue-on-error`); add Python suite to CI | Flutter/DevOps | Before PUBLIC RELEASE |
| PY-CI | Wire `tests/python` (336 tests, ~7 min) into CI as non-blocking-then-blocking job | DevOps | Before PUBLIC RELEASE |

## Open — external prerequisites (owner/Supabase/Play)

| ID | Item | Owner | Gate bound | Prepared artifact |
|---|---|---|---|---|
| EXT-01 | Provision isolated Supabase staging project; create GitHub `staging` environment **with required reviewers** (W7); set `STAGING_SUPABASE_URL/ANON_KEY/SERVICE_ROLE_KEY/DB_URL` + `STAGING_ALLOWED_PROJECT_REFS`; confirm GoTrue password policy ≥12 (FL-19-R); verify bucket MIME/size limits | Owner + Supabase | STAGING GO | `docs/WEEKEND_STAGING_SETUP.md`, `.github/workflows/staging.yml`, `supabase/test/staging/` |
| EXT-02 | Two physical Android devices (different OEM/Android versions) or cloud device farm; run install/upgrade/passkey/biometric/location-denial matrix | Owner | STAGING GO, PUBLIC RELEASE | `docs/PHYSICAL_DEVICE_TEST_REPORT.md` (template) |
| EXT-03 | Verified production backup (<24h, integrity-checked) + restore drill in disposable project; read-only production migration-history reconciliation vs 001–046 | Owner + Supabase | PRODUCTION GO | `docs/PRODUCTION_DEPLOYMENT_RUNBOOK.md`, `docs/ROLLBACK_AND_DISASTER_RECOVERY.md`; offline validators `supabase/test/production/reconcile_history.mjs`, `verify_backup_evidence.mjs` (+12 tests, in CI). Exact commands in `docs/BLOCKER_CLOSURE_REPORT.md` |
| EXT-04 | `spatial_ref_sys`: submit support case; obtain vendor revocation or written exception acceptance | Owner + Supabase | PRODUCTION GO | `docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md` |
| EXT-05 | Written production authorization + maintenance window | Owner | PRODUCTION GO | `production-deploy.yml` (typed-APPLY) |
| EXT-06 | Play Console: confirm version code 24 unused (or authorize next code + pubspec bump) | Owner | PUBLIC RELEASE | `docs/PLAY_CONSOLE_VERSION_CODE_VERIFICATION.md` |
| EXT-07 | Owned-domain public URLs (`weekend.app` parked) + DPDP/GDPR substance (rights, grievance, retention, export); in-app policy links; qualified legal review. GitHub Pages `/pages/*.html` URLs verified HTTP 200 on 2026-12-15 | Owner + counsel | PUBLIC RELEASE | `docs/PRIVACY_AND_COMPLIANCE.md`, verified live URLs and steps in `docs/BLOCKER_CLOSURE_REPORT.md` |
| EXT-08 | Disposition of mislabeled public `v2.10.0` release (keep as audit record vs owner-approved replacement with correct 2.10.0+24 artifacts after EXT-06). Live check 2026-12-15: no SHA-256 asset; this is the one genuine Python-suite FAIL | Owner | PUBLIC RELEASE | `release/release-notes-v2.10.0.md`, `docs/BLOCKER_CLOSURE_REPORT.md` |

## Decision required

| ID | Decision | Owner | Gate bound |
|---|---|---|---|
| D1 | Play Integrity integration (dependency + server verification design) or documented acceptance without attestation | Product/Owner | Before PUBLIC RELEASE |
| F15-R | `grant_default_entitlements()` grants every feature free — monetisation intent confirm | Product | Before PUBLIC RELEASE |

## Verification debt (evidence to collect at staging)

Live auth/MFA/passkey ceremonies · RLS negative tests against hosted PostgREST · storage signed-URL behaviour · realtime channel authorisation · account-deletion end-to-end (in-app + web URL) · scrape-rate behaviour (FL-08) · load test (§`PERFORMANCE_REPORT.md` targets) · upgrade install from 2.9.3 over-the-top on device.
