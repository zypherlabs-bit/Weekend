# Staging Provisioning Report

**Date:** 2026-12-20
**Branch:** `remediation/backend-verification-account-deletion`
**Overall status: CANCELLED — owner declined a staging environment (2026-12-20): "live customer feedback will be okay".**

No production operation, migration, deployment, or destructive action was performed.

---

## 1. Discovery (Phase 0) — complete

| Item | Observed |
|---|---|
| Git branch | `remediation/backend-verification-account-deletion` |
| Working tree | Dirty; uncommitted changes present and **preserved** (no reset/clean/checkout run) |
| Isolated staging Supabase project | **DOES NOT EXIST** |
| `STAGING_*` / `SUPABASE_*` environment variables | **NONE** present in the process environment |
| Supabase CLI | v3.1.0 installed |
| Supabase CLI login session | **INVALID** — `supabase projects list` → `Invalid access token` |
| `.env` `SUPABASE_ACCESS_TOKEN` (`sbp_…`) | **INVALID** — same `Invalid access token` (consistent with prior 401 report) |
| `supabase_setup.ps1` `$AccessToken` | Placeholder (unfilled) |
| Docker (`supabase start`) | Not installed (local Supabase unavailable) |
| Migrations `001`–`048` | Present; `047_deletion_lifecycle.sql` and `048_remediation_F6R_race_notifications.sql` confirmed |
| `supabase/migrations-held/029` | Held back (vendor-owned `spatial_ref_sys`) |
| Staging guard + suites | Present at `supabase/test/staging/` |
| 36 Flutter staging tests | Present at `test/integration/` (36 `stagingTest(...)` registrations across 8 files) |
| Edge Functions | 11 present under `supabase/functions/` |

## 2. Staging guard (Phase 9) — PASS

Executed `node --test supabase/test/staging/guard.test.mjs`:
**14/14 pass, 0 fail.**

`node supabase/test/staging/verify_target.mjs` (no staging env) fails closed with
exit code `2` and `STAGING REFUSED: missing required staging environment: …`.

The guard refuses: production URL/key, unknown/unallowlisted project, key
belonging to another project, identical anon/service keys, production database
URL, and non-Supabase database hosts. No guard change is required.

## 3. Required environment variables (from the actual harness, not invented)

Node staging suites (`supabase/test/staging/runner.mjs`, via `guard.mjs`):

```
STAGING_SUPABASE_URL              # https://<new-ref>.supabase.co
STAGING_SUPABASE_ANON_KEY         # anon JWT, ref claim == new-ref
STAGING_SUPABASE_SERVICE_ROLE_KEY # service-role JWT, ref claim == new-ref
STAGING_ALLOWED_PROJECT_REFS      # comma list; must include new-ref
STAGING_DB_URL                    # OPTIONAL — postgres:// for migration workflow
```

Flutter 36 integration tests (`test/integration/staging_harness.dart`, via
`--dart-define`):

```
SUPABASE_URL            SUPABASE_ANON_KEY
WK_A_EMAIL WK_A_PASSWORD   WK_B_EMAIL WK_B_PASSWORD
WK_C_EMAIL WK_C_PASSWORD   WK_D_EMAIL WK_D_PASSWORD
```

The new project ref must differ from production `ocypgybqfushqfzisnvs` and be
added to `STAGING_ALLOWED_PROJECT_REFS` for the guard to accept it.

## 4. Provisioning plan (Phases 1–13) — pending the blocker

1. Owner creates/authorises a new `weekend-staging` project and supplies a
   valid Personal Access Token or the staging credentials (see Section 5).
2. Record new project ref, URL, anon + service-role keys; verify ref ≠ production.
3. Apply migrations `001`–`048` (skip held-back `029`) via `supabase db push`
   or `supabase migration up --db-url $STAGING_DB_URL`.
4. Configure Auth (site/redirect URLs, confirmations, session/rate limits).
5. Create private `profile-photos` Storage bucket + policies (Migration 004).
6. Deploy the 11 Edge Functions to the new project only.
7. Create disposable accounts A/B/C/D (+ deletion test user).
8. Run `node supabase/test/staging/runner.mjs` and
   `flutter test test/integration/ --dart-define=…`.
9. Live account-deletion certification on disposable users only.
10. Final isolation/security audit + report.

## 5. Owner instructions (precise)

Create the project yourself, then confirm to continue:

**A. Generate a Personal Access Token (recommended for CLI automation)**
1. Open https://supabase.com/dashboard/account/tokens
2. Create a token (e.g. `weekend-staging-provisioning`, short expiry).
3. On this machine run (keeps the token out of chat and logs):
   `supabase login --token <sbp_...>`
4. Confirm the free-tier project creation and tell this session to continue.

**B. Or create the project in the dashboard**
1. https://supabase.com/dashboard → New project.
2. Name `weekend-staging`; use the owner's organisation; pick a region near the
   target user base; **Free tier is sufficient** (avoid paid resources unless
   the owner chooses otherwise).
3. Generate a database password and store it in the approved credential manager.
4. Enable **PostGIS** (Database → Extensions), **Realtime**, and **Storage**.
5. Record the Project Reference (20-char ref in the project URL), Project URL,
   anon key, and service-role key. Put them in the git-ignored `.env` (or
   `supabase login --token`) — never in chat, commits, or reports.
6. Tell this session to continue.

## 6. What was NOT done (and must not be claimed)

- No staging project created; no migrations applied; no Edge Functions deployed;
  no Auth/Storage configured; no disposable accounts created; no integration or
  live account-deletion tests run; no documentation for those phases produced.
- Production project `ocypgybqfushqfzisnvs`, its credentials and data: untouched.
