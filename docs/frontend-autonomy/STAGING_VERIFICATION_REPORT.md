# Staging Verification Report

**Date:** 2026-12-20

## Overall status: BLOCKED — no isolated Supabase staging project exists.

Live staging integration cannot be executed. What could be verified locally
(migration replay) was executed and PASSED; what requires a live staging
project is BLOCKED on owner provisioning.

## 1. Staging environment determination

| Item | Result |
|---|---|
| Isolated Supabase staging project | **NOT FOUND** — does not exist |
| Staging credentials (`STAGING_*`, `SUPABASE_*` env) | **NOT CONFIGURED** — no matching environment variables |
| `supabase/.env` (staging Edge Function env) | **ABSENT** |
| `.env` (repo root) | Present but git-ignored; **not read** (its Management API token was last reported `401 Unauthorized` on 2026-12-13, and it must never be used for staging) |
| Docker (`supabase start`) | **NOT INSTALLED** |
| Local PostgreSQL 17 + PostGIS (disposable) | **PRESENT** (portable toolchain; used for migration replay below) |
| Staging test suites / guard | **READY** (`supabase/test/staging/`) |

Consistent with `docs/STAGING_CERTIFICATION_REPORT.md` (2026-12-14, AMBER) and
`docs/WEEKEND_STAGING_SETUP.md`: staging has never been provisioned.

### Owner actions required to create staging (unchanged, in order)

1. Provision a separate non-production Supabase project (`weekend-staging`).
2. Record its `SUPABASE_URL` / `SUPABASE_ANON_KEY` / `SUPABASE_SERVICE_ROLE_KEY`.
3. Enable Realtime, Storage, PostGIS; create private `profile-photos` bucket.
4. Configure Auth redirect URLs for staging deep links.
5. Set the staging guard environment: `STAGING_SUPABASE_URL`,
   `STAGING_SUPABASE_ANON_KEY`, `STAGING_SUPABASE_SERVICE_ROLE_KEY`,
   `STAGING_ALLOWED_PROJECT_REFS` (never `.env`; the runner refuses `.env` and
   production refs by design — see `supabase/test/staging/guard.mjs`).

Full reproducible steps remain in `docs/WEEKEND_STAGING_SETUP.md`.

## 2. Migration verification (001–048)

**Result: PASS (fresh local replay — disposable PG17.11 + PostGIS 3.7).**

Executed 2026-12-20 against a brand-new disposable cluster
(`127.0.0.1:55432`, `wal_level=logical`, no Supabase or production access):

- Clean replay of `00_bootstrap.sql` then migrations `001`–`048` in order,
  with `01_replay_compat.sql` inserted before `006` (migration `029` is
  intentionally held back — vendor-owned `spatial_ref_sys`, zero user data).
- Idempotency re-apply of `039`–`048` (all re-applied without error).
- Assertion suites `20_security`, `25_v05_v06`, `30_rls`,
  `40_discovery_safety`, `50_safety_blocks`, `60_account_deletion`,
  `65_remediation_048`, `90_summary`.

Summary (aggregate of `harness.results`):

| Section | Checks | Passed | Failed |
|---|---|---|---|
| 048 | 9 | 9 | 0 |
| AFTER-040 | 3 | 3 | 0 |
| BLOCKS | 22 | 22 | 0 |
| DELETION | 27 | 27 | 0 |
| DISCOVERY | 23 | 23 | 0 |
| F-022 | 21 | 21 | 0 |
| HARDEN | 7 | 7 | 0 |
| PRE-FIX | 9 | 9 | 0 |
| RLS | 79 | 79 | 0 |
| SEC-01 | 45 | 45 | 0 |
| UNMATCH | 6 | 6 | 0 |
| V-05/V-06 | 33 | 33 | 0 |
| **Total** | **284** | **284** | **0** |

Evidence: `reports/phase_k/evidence/local_real_schema_suite_20261220.txt`.

This covers **migration ordering, clean replay, constraints, triggers,
functions, RLS policies, and RPC grants** at the SQL level (047 deletion
lifecycle and 048 matching-concurrency/referral/notification/banned-user
remediation included). It does **not** verify hosted PostgREST behaviour,
GoTrue policies, Storage server enforcement, Realtime authorisation, or Edge
Function behaviour against a live project — those require staging.

### Rollback / recovery considerations (static)

- `047` and `048` are forward-only and additive; neither drops a protected
  user-data table nor loosens any RLS policy or grant.
- `048` includes a fail-closed `do` block that raises if its invariants
  regress (stale triggers present, advisory lock missing, caller guard
  missing, unique index missing) and a duplicate-conversation pre-check before
  the unique index.
- Rollback for `047`/`048` would require a new corrective migration (there is
  no `DOWN` file); recovery for a failed deletion is by retry (idempotent),
  which is the documented design.

## 3. Backend integration (the 36 staging tests)

**Result: BLOCKED — not executed.** No staging project/credentials exist.

The 36 Flutter staging tests (`test/integration/`) remain credential-gated and
correctly skip (`NOT_EXECUTED: no staging SUPABASE_URL/SUPABASE_ANON_KEY
dart-defines`). They require the owner-provisioned staging project and
disposable accounts A/B/C/D. The Node staging suites
(`supabase/test/staging/suites/*`) are likewise blocked on the
`STAGING_*` environment and positive staging identification.

## Classification summary

| Area | Status |
|---|---|
| Staging project existence | **BLOCKED** (owner provisioning) |
| Migration ordering / clean replay / constraints / triggers / functions / RLS / grants | **PASS** (fresh local replay, 284/284) |
| Live schema verification (hosted PostgREST/GoTrue/Storage/Realtime/Edge) | **NOT TESTED** (blocked) |
| 36 staging integration tests | **BLOCKED** (no credentials) |
| Rollback / recovery | **PASS** (static review; no destructive migration content) |
