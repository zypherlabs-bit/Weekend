# Staging Certification Report — Weekend

**Date:** 2026-12-14 · **Verdict: STAGING GO = AMBER (blocked).** No staging certification can be issued: the staging *environment* does not exist yet.

## State of the staging estate

| Item | State |
|---|---|
| Isolated Supabase staging project | ❌ Not provisioned (EXT-01) |
| GitHub `staging` environment (+required reviewers) | ❌ Does not exist (referencing it in workflows auto-creates it **unprotected** — W7; create with reviewers before first dispatch) |
| Staging secrets/vars (`STAGING_*`) | ❌ Not configured |
| Staging workflow | ✅ Ready: `workflow_dispatch` only, environment-protected, target guard re-verified immediately before `db push`, guard unit tests run first |
| Staging test suites | ✅ Ready and aligned to the 046 schema this pass: guard, auth, profile authorization, profile-insert security, discovery, matching (now RPC-based), messaging/realtime, storage, edge-function security, account deletion, spatial_ref_sys expectation |
| Flutter staging integration tests (36) | ✅ Ready; skip by design until defines + test accounts exist |
| Runner safety | ✅ Refuses production ref, mismatched JWT refs, identical anon/service keys, DB-URL ref mismatches; never reads `.env` |

## What has been verified without staging

- Full migration chain 001–046 + idempotency + 275 SQL checks on disposable PG17+PostGIS (local suite, same SQL CI runs).
- Guard logic unit tests (24/24 incl. production).
- Edge functions typecheck; client unit/widget suites (552).
- **Not** verified: hosted PostgREST behaviour, GoTrue policies (password length, MFA/passkey ceremonies), Storage server enforcement (MIME/size), Realtime authorisation, Edge Function behaviour against a live project, account-deletion HTTP path end-to-end.

## To turn STAGING GO GREEN (owner actions, in order)

1. Provision isolated Supabase staging project (separate from production; never reuse production credentials).
2. Create GitHub `staging` environment **with required reviewers**; set the five `STAGING_*` secrets/var.
3. Confirm GoTrue settings: password policy, email confirmation, MFA/passkey enablement, redirect URLs.
4. Dispatch `Staging Integration` workflow (dry first: `apply_migrations=false` guard tests → then migrations → full suites). Preserve `reports/staging/` artifacts.
5. Seed synthetic users only via the suites (cleanup is built in); run Flutter integration defines.
6. Physical-device matrix (EXT-02) against staging.
7. Record evidence here; only then may STAGING GO be marked GREEN.

Historical note: earlier in-repo claims of "staging tests executed" were earned against the *production* project via `.env` probe accounts (`WEEKEND_INTEGRATION_TEST_REPORT.md`). That practice contradicts `test/integration/staging_harness.dart`'s own rule and is superseded by this report; no live test of any kind was run in this pass.

**2026-12-15 verification note:** live Supabase probes in the Python suite are now gated behind `WEEKEND_ALLOW_LIVE_PROBES=1`, so a routine `pytest` run can no longer contact the configured (production) project just because a git-ignored `.env` exists. The suite result is 328 passed / 26 skipped (explicitly NOT VERIFIED) / 1 genuine FAIL (EXT-08); previously FAIL/NOT VERIFIED check results were silently counted as passes. Details: `docs/BLOCKER_CLOSURE_REPORT.md`. This does not change the AMBER verdict above.
