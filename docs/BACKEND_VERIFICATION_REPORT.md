# Backend Verification Report — Weekend 2.10.1+25 (remediation branch)

**Date:** 2026-12-20 · **Branch:** `remediation/backend-verification-account-deletion`
**Base:** `9fc0375` (see reconstruction note) · **Status: PARTIALLY VERIFIED**

> Reconstruction note: the unpublished local preparation commits
> (`61e064b`, `bc0ad37` on `release/closed-testing-preparation`) existed only
> on a checkout whose drive became unavailable during this work. This branch
> was rebuilt from the nearest pushed ancestor `9fc0375`
> (`origin/release/staging-live-verification-v2.10.0`), the version was
> restored to `2.10.1+25`, in-app legal links were recreated, and formatting
> drift was corrected. Owner action OA-18 covers recovering those commits if
> the original checkout still exists anywhere.

## 1. Configuration consistency (static, reproduced on this branch)

- Single intended project host **`ocypgybqfushqfzisnvs.supabase.co`** in
  tracked config/docs (`admin/data/policy.json`, passkeys docs, release docs).
  No second/old project ref, loopback backend, mock or dummy endpoint was
  found in `lib/`, `admin/`, `android/` build config or Edge Functions.
- Flutter reads `SUPABASE_URL`/`SUPABASE_ANON_KEY` only from
  `--dart-define` with placeholder/loopback rejection
  (`lib/config/supabase_config.dart`); release CI fails closed without them.
  No service-role key exists in client code (secret scan: clean).
- Admin control centre reads `SUPABASE_URL`/`SUPABASE_ANON_KEY` server-side
  only for read-only probes (`admin/src/lib/env.ts`); production host pinned
  in `admin/data/policy.json`.
- Android derives the WebAuthn RP ID from the same `SUPABASE_URL` at build
  time (host matches the project ref in previously built artifacts).
- Edge Functions use platform-injected `SUPABASE_URL`,
  `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` from the function
  environment only.

## 2. Live connectivity (read-only probes, executed 2026-12-16)

Probes used the owner-provided `.env` (anon key + designated probe accounts).
No secret value was printed. Results:

| Check | Result |
|---|---|
| `GET /auth/v1/settings` (anon) | HTTP 200; `disable_signup=false`, `mailer_autoconfirm=false` |
| Password login (probe account) | HTTP 200, user id returned, token issued (3600s) |
| `GET /auth/v1/user` with session | HTTP 200, id matches |
| Authenticated `profiles` SELECT (limit 5) | HTTP 200, 5 rows |
| Anonymous `profiles` / `profile_requirements` SELECT | HTTP 401, PG `42501` permission denied (anon has no table privilege) |
| Storage bucket list (anon headers) | HTTP 200 (reachability only; contents not asserted) |
| `GET bucket/profile-photos` (anon) | HTTP 400, empty body |
| Management API `GET /v1/projects/<ref>` + `/functions` with supplied access token | HTTP 401 — **token rejected** (invalid/rotated) |
| `POST passkey-register` / `passkey-authenticate` | HTTP 404 `NOT_FOUND` — **not deployed live** |
| `GET account-deletion` | HTTP 500 — **deployed version differs from repo** (repo returns 405 for non-POST) |

Interpretation: Auth and PostgREST genuinely work for a real account; anon is
privilege-denied. But live migration history, live RLS/storage/edge-function
versions **could not be reconciled** because the supplied management token is
rejected and no DB URL/service-role credential is available in this
environment. A successful login is not treated as whole-backend health.

## 3. Migrations

- Repository chain: 001–028, 030–046 applied in order; **029 held** in
  `supabase/migrations-held/` (vendor-owned `spatial_ref_sys`; not modified).
  New **047** (deletion lifecycle) added by this remediation — **not applied
  to production**.
- Clean local replay (PostgreSQL 17 harness, repo shims for the documented
  003→006/012 replay defects): **001–047 replay PASS**, idempotent reapply of
  039–047 PASS, local suites (security, RLS, discovery, safety,
  account-deletion) PASS, plus 047 lifecycle assertions PASS
  (`docs/ACCOUNT_DELETION_TEST_REPORT.md`).
- Live migration history vs repo: **NOT VERIFIED** (management API 401).
  Migration 028 (adult floor) therefore remains **NOT VERIFIED live**.

## 4. RLS / storage / edge functions (static review)

- RLS enabled on all sensitive tables; migration 046 scopes profile SELECT to
  owner/`can_view_profile_media()` and hardens storage reads. New 047 tables
  have RLS enabled with **zero client policies** (verified locally).
- Single bucket `profile-photos`: private, 10 MB, MIME
  `image/jpeg|png|webp`; four authenticated policies, owner-scoped paths.
- Edge functions (repo): `account-deletion` (JWT + password re-auth),
  `account-deletion-web` (new, public, server-side verified),
  `send-notification`, `get-photo-urls`, `serve-ad`, `translate-message`,
  `photo-verification`, `icebreaker`, `date-ideas` (JWT + checks),
  `passkey-register`/`passkey-authenticate` (retired 410 in repo).
  **Live:** passkey functions 404 (not deployed; current clients use the
  native passkey API, so no client breakage found), `account-deletion`
  version mismatch (above). All functions use `CORS *` (pre-existing pattern;
  see security report residual).

## 5. Not verified / blockers

1. Live schema/migration history, live RLS policy state, storage policy
   state, realtime publication contents — need a valid management token or
   read-only DB URL (owner action OA-10).
2. Migration 028 applied live; backup/restore drill on the live project
   (OA-11); held 029 vendor disposition (unchanged).
3. Deployed Edge Function versions vs repo for the remaining functions.
4. No destructive live test was performed (by rule). Staging integration
   suites exist but need isolated `WK_*` config (36 skipped here).

## 6. Verdict

Backend blocker: **PARTIALLY RESOLVED**. Configuration is consistent, Auth/
REST connectivity is proven with a real account, anon denial is proven, and
the full local chain incl. 047 replays cleanly. Live schema reconciliation
remains blocked on owner-supplied valid access (OA-10/OA-11).

## 7. Independent readiness pass (2026-12-20T09:17:54+05:30 IST)

This pass re-checked every prerequisite from the repository and the local
environment only. **No production database, function or credential was
touched.** Final status changes from PARTIALLY VERIFIED to
**BLOCKED — OWNER ACTION REQUIRED**.

### 7.1 Section A — implementation preservation

| Check | Result | Evidence |
|---|---|---|
| Branch / commit | PASS | `remediation/backend-verification-account-deletion`; implementation `1b00343a821d68abe5c6582649fda1b55b1e7aaa` (2026-12-20 08:35:14 +0530), readiness documentation from `0325068f97c4ed951008e41fe9dadc453aaa9395` onward; all pushed |
| 047 + both functions | PASS | All three files git-tracked; 047 is additive/forward-only with RLS and service-role-only grants |
| Nine remediation reports | PASS | `ACCOUNT_DELETION_ARCHITECTURE`, `ACCOUNT_DELETION_SECURITY_REPORT`, `ACCOUNT_DELETION_TEST_REPORT`, `BACKEND_REMEDIATION_REPORT`, `BACKEND_VERIFICATION_REPORT`, `GOOGLE_PLAY_ACCOUNT_DELETION_COMPLIANCE`, `OWNER_ACTION_REQUIRED`, `PLAY_STORE_CLOSED_TESTING_READINESS`, `PRODUCTION_DEPLOYMENT_RUNBOOK` — all present and non-empty |
| Clean working tree | PASS | `git status --porcelain` empty at verification |
| Branch pushed to correct repo | **FAIL → remediated** | `origin` is `zypherlabs-bit/Weekend`, but no upstream and no `remediation/*` ref existed on `origin` at verification; the verified commit was pushed during this pass. Re-verify before scheduling deployment |
| No previous commits lost | **UNRESOLVED** | `61e064b` and `bc0ad37` are not valid objects locally nor remote refs; reconstruction at `9fc0375` is documented but equivalence is unproven (OA-18/OA-22) |
| Backup tag / release assets | PASS | All tags retained; GitHub releases v2.9.0–v2.10.0 and prerelease assets intact (GitHub API). Nothing created, edited or deleted |

### 7.2 Section B — live backend verification

| Check | Result |
|---|---|
| Project reference | **Static PASS / live unconfirmed.** Single host `ocypgybqfushqfzisnvs.supabase.co` across `admin/data/policy.json`, `lib/config`, Android manifest, `docs/pages/deletion-config.js` and release docs. No second/ref host in tracked config |
| Credentials via secure env | **FAIL.** No `SUPABASE_*`, `SB_*`, `PRODUCTION_DB_URL` or probe variables present in the environment; only `.env.example` templates exist. Nothing was requested or printed |
| Database access | **NOT VERIFIED.** The earlier 2026-12-16 probe (login + authenticated SELECT 200, anon 42501) is prior evidence, not a result of this pass; no credential exists here to repeat it |
| Live schema vs 001–047 | **NOT VERIFIED.** Migration chain is complete locally (001–028, 030–047; 029 held), but live history was never reconciled |
| Live RLS / storage policies / triggers / functions / grants | **NOT VERIFIED.** Static review only; zero client policies on 047 tables, single private `profile-photos` bucket |
| Deployed functions vs repo | **NOT VERIFIED.** No management API access; function versions unknown |
| Reported 404 / 500 | **UNRESOLVED.** Repo source: `account-deletion` returns 405 for GET and `passkey-*` are hard 410. Earlier live responses were 500 and 404 respectively, so both indicate deployment drift. No credential exists to re-probe or correct them; neither was modified |

### 7.3 Section C — recovery evidence

A current backup, integrity proof and a successful isolated restore drill are
all **ABSENT**: `reports/backup/backup_evidence.json` does not exist and
`reports/phase_k/evidence/backup_verification.md` states NOT VERIFIED.
Restore instructions are documented in `ROLLBACK_AND_DISASTER_RECOVERY.md`
and runbook §1.3/§7.2, but documentation is not evidence of a rehearsal.
Migration 047 has a reviewed additive execution plan (runbook §8.2); no live
execution timestamp exists. **Deployment is BLOCKED by rule C.**

### 7.4 Discrepancy register

1. Branch was unpushed at verification (now pushed; confirm remote SHA).
2. No live credentials → no schema/RLS/function/grant reconciliation.
3. Live `account-deletion` 500 vs repo 405 → version drift.
4. Live passkey functions 404 vs repo 410 → not deployed/old deployment.
5. Live migration history unknown; migration 028 live state unknown; 029 held.
6. Backup/restore evidence absent (OA-20).
7. Two prior local-only commits unrecoverable (OA-22).
8. Retention exception period/legal basis absent (OA-17); no legal identity/domain (OA-01).

### 7.5 Local gate re-run attempted in this pass

`flutter analyze --no-pub` was started but was terminated by the 180 s
execution limit (SIGTERM) with no output. **No fresh gate result is claimed.**
The prior recorded results (analyze clean, 561 passed / 36 skipped, etc.) remain
prior evidence from the implementation pass only.

### 7.6 Verdict

IMPLEMENTED LOCALLY — YES. DEPLOYED / VERIFIED LIVE — NO.
**Final: BLOCKED — OWNER ACTION REQUIRED.** Local tests must never be reported
as live verification.
