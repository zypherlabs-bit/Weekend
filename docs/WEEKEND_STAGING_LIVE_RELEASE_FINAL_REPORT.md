# Weekend staging / live release final report

**Date:** 2026-12-14
**Repository:** `zypherlabs-bit/Weekend`
**Working branch:** `release/staging-live-verification-v2.10.0`
**Follow-up PR:** #7 (draft)
**Version:** `2.10.0+24`
**Baseline:** `fix/phase-k-final-production-readiness` @ `c5b8b58`, PR #6

## Decisions

| Decision | Result |
|---|---|
| **STAGING GO** | **NO-GO** — no staging Supabase project or credentials; live integration tests not executed |
| **PRODUCTION DEPLOYMENT GO** | **NO-GO** — no written owner authorization, no verified production backup/history, staging not green |
| **PUBLIC RELEASE GO** | **NO-GO** — no production deployment/smoke test; signed artifacts exist but are unpublished |

Nothing in this report was measured against production. The production project
(`ocypgybqfushqfzisnvs`, name `weekend`) was only identified; the local `.env`
that points at it was never used by any test.

---

## A. Backend

### A1. Environment and project identity

| Environment | Identity | Used |
|---|---|---|
| Local | PostgreSQL 17.11 + PostGIS 3.7, `weekend_local` on `127.0.0.1:55432` | Yes — migration replay and SQL/PostgREST suites |
| Staging | Not provisioned; no credentials | No |
| Production | `ocypgybqfushqfzisnvs` (name `weekend`) | Identified only; no command targeted it |

Positive-identification procedure: `docs/ENVIRONMENT_AND_DATA_SAFETY.md`.
The staging guard refuses a production URL or key before any work
(`supabase/test/staging/guard.mjs`; 8/8 guard tests pass).

### A2. Migration execution

- Full chain **001→045 replayed from scratch** on the disposable local
  PostgreSQL 17 + PostGIS database.
- Migrations 039–045 re-applied to verify idempotency.
- Migration 029 remains intentionally held in `supabase/migrations-held/`
  (vendor-owned `spatial_ref_sys`).
- New migration `045_profiles_insert_grants_and_photo_read_scope.sql` is
  privilege/RLS/policy-only: no row is read, changed or deleted, and it fails
  closed if a finding returns.
- Staging deployment: **NOT EXECUTED** (no staging project). Procedure prepared
  in `reports/staging/STAGING_MIGRATION_EXECUTION_REPORT.md`.
- Evidence: `reports/release_v2.10/local_real_schema_suite_045.txt`.

### A3. V-05 — profile INSERT privilege

**Root cause:** `authenticated` held table-level INSERT on `public.profiles`
(Supabase default privileges). Column grants cannot override a table-level
privilege, and the protection trigger only ran on UPDATE, so a signed-in user
could insert a profile with forged `is_active`, `deleted_at`,
`verification_status`, `trust_score`, `profile_completion`,
`has_minimum_photos`, `referral_code` or timestamps.

**Fix (045):**
- `REVOKE INSERT` from `anon`, `authenticated`, `PUBLIC`.
- `GRANT INSERT (id, ...25 user-editable columns)` to `authenticated`.
- Keep `service_role` full INSERT and keep the signup trigger
  (`handle_new_user`, SECURITY DEFINER) working.
- The legitimate orphan-recovery path (`saveProfileWithRecovery`) is preserved.

**Verified locally (30 V-05/V-06 checks):** protected columns are not
insertable; `is_active`/`verification_status` INSERT returns permission denied;
an orphan-recovery INSERT with editable columns succeeds; an INSERT filed under
another user's id is denied by RLS; PostgREST returns 403 for a protected INSERT
and reaches the row constraint (409) for a legitimate one.

**Status: fixed and locally verified. Not yet applied to staging/production.**

### A4. V-06 — anonymous approved-photo read scope

**Root cause:** the storage SELECT policy had no `to` clause, so it applied to
PUBLIC (including `anon`). It also ignored the owner's account state and block
relationships, and `get-photo-urls` signed approved photos for blocked,
suspended or deleted owners.

**Fix (045 + Edge Function):**
- All four profile-photo storage policies are scoped to `authenticated`.
- Approved photos are readable only through `can_view_profile_media(owner)`,
  which requires an active, non-deleted, non-banned owner and no block in
  either direction.
- Own-folder reads/writes keep the `auth.uid()` folder check and reject
  `.`/`..` path segments.
- `get-photo-urls` validates paths, checks the same owner state and blocks, and
  silently skips everything else.
- The bucket remains private.

**Verified locally:** anon sees 0 objects; A sees B's approved object; A sees
own pending object; wrong-folder and traversal uploads denied; block, inactive,
deleted and banned owners are hidden. **Live storage flow not executed.**

**Residual:** signed URLs are bearer tokens for their 3600 s TTL; a moderation
change or block cannot revoke an already-issued URL. Access tokens likewise
remain valid until expiry after sign-out (refresh tokens are revoked). These
are documented, not hidden.

### A5. V-03 — `spatial_ref_sys` ownership

- Locally `postgres` owns the table, so 044 revokes API-role grants and the
  local HARDEN checks pass.
- In production the table is owned by `supabase_admin`; a migration executed as
  `postgres` cannot revoke its grants. Ownership was **not** reassigned.
- Held migration 029 documents the vendor action. Recorded as an **accepted
  vendor-managed exception** pending Supabase support.
- The staging suite includes `spatial_ref_sys_security_test.mjs`, which will
  fail if a staging project still exposes the table.

### A6. RLS and privilege findings

- `profiles`: no table-level INSERT/UPDATE for API clients; protected columns
  denied; own-row RLS preserved.
- `profile_requirements`: RLS on, read-only for clients (044).
- `spatial_ref_sys`: API grants removed where ownership permits; vendor
  exception otherwise.
- Storage: authenticated-only policies, owner-folder enforcement, state-aware
  approved-photo reads.
- No RLS, authentication or authorization was disabled to make a test pass.

### A7. Edge Functions (10 deployed)

| Function | Auth required (platform) | Staging result |
|---|---|---|
| `account-deletion` | JWT + password re-authentication | **NOT EXECUTED** (suite prepared) |
| `date-ideas` | JWT | **NOT EXECUTED** (suite prepared) |
| `get-photo-urls` | JWT (verified in-function) | **NOT EXECUTED live**; code hardened, local policy logic tested |
| `icebreaker` | JWT | **NOT EXECUTED** (suite prepared) |
| `passkey-authenticate` | JWT | **NOT EXECUTED** (suite prepared) |
| `passkey-register` | JWT | **NOT EXECUTED** (suite prepared) |
| `photo-verification` | JWT | **NOT EXECUTED** (suite prepared) |
| `send-notification` | JWT | **NOT EXECUTED** (suite prepared) |
| `serve-ad` | JWT | **NOT EXECUTED** (suite prepared) |
| `translate-message` | JWT | **NOT EXECUTED** (suite prepared) |

`supabase/test/staging/suites/edge_function_security_test.mjs` exercises each
function for unauthenticated rejection and invalid-input handling once staging
exists. No live result is claimed.

### A8. Auth, Realtime, Storage, account deletion

| Area | Result |
|---|---|
| Auth live lifecycle | **NOT EXECUTED** — staging unavailable; suite prepared (`auth_staging_test.mjs`) |
| Realtime authorization | **NOT EXECUTED** live; local RLS matrix proves conversation membership isolation (68/68). WebSocket suite prepared. |
| Storage authorization | **NOT EXECUTED** live; local policy tests passed. |
| Account deletion (live Edge Function) | **NOT EXECUTED**; local SQL cascade/ownership suite passed (27/27). |
| Account deletion (SQL-level) | Passed locally, including unrelated records surviving. |

---

## B. Testing

| Suite | Result |
|---|---|
| Local SQL assertions (real schema) | **255 passed, 0 failed** (PRE-FIX 9, AFTER-040 3, SEC-01 45, F-022 21, RLS 68, DISCOVERY 17, BLOCKS 22, UNMATCH 6, DELETION 27, HARDEN 7, V-05/V-06 30) |
| Local PostgREST assertions | **12 passed, 0 failed** |
| Flutter analyze | Clean |
| Flutter tests | **543 passed, 36 skipped, 0 failed** (the 36 are pre-existing skips, not counted as passes) |
| Admin `npm run verify` | Typecheck, unit tests and production build passed |
| Staging integration suite | **NOT EXECUTED** (guard tests 8/8 passed locally) |
| Physical device tests | **NOT EXECUTED** — no device connected (`adb devices` empty). Android 16 emulator smoke test passed. |
| Performance measurements | **NOT MEASURED** (no staging) — `reports/staging/STAGING_PERFORMANCE_REPORT.md` |
| npm audit | 7 → 6 advisories after `adm-zip` upgrade (2 critical dev-only, 2 high, 2 moderate) |
| SBOM | `reports/release_v2.10/sbom.cdx.json` — 565 components (427 required, 138 dev) |

### CI runs

| Run | Branch/commit | Result |
|---|---|---|
| `49138078351` | previous remediation commit | **SUCCESS** |
| `49150538904` | PR #7 initial | **FAILURE** — db-security: PostgreSQL cluster came up on port 5433 |
| `49152054254` | port fix | **FAILURE** — db-security: `$env:TEMP` is null on Linux |
| `49153263055` | temp-dir portability fix (`58093ed`) | **SUCCESS** — `admin`, `db-security` (2m7s) and `build-and-test` (12m38s) all passed |

After the two CI-only failures (both in the newly added database job, both fixed
in the harness), the full workflow is green on the code state: `admin`,
`build-and-test` and `db-security`. The database security suite now runs on
every pull request with no secrets.

---

## C. Release

| Field | Value |
|---|---|
| Application ID | `com.zypherlabs.weekend` |
| Version name | `2.10.0` |
| Version code | `24` (previous published artifact locally: 23 / v2.9.3) |
| AAB | `release/Weekend-v2.10.0-release.aab` (git-ignored artifact) |
| APK | `release/Weekend-v2.10.0-release.apk` (git-ignored artifact) |
| Signing certificate SHA-256 | `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594` |
| APK SHA-256 | `B435F05F0CD0641D8B5890E4401C704CCBD07A1CA517EB53B03D61817BE1AD70` |
| AAB SHA-256 | `2126972496480B93A56D2E36308223D576FB13A128D130CB56746F8916D76303` |
| Build workflow URL | None — built locally; no release workflow dispatched |
| Git commit | `58093ed` (code + tests, CI-verified) plus documentation commits on top of `release/staging-live-verification-v2.10.0` |
| Git tag | **NONE** |
| GitHub release URL | **NONE** |

Verification: `apksigner` v2 signature valid, `jarsigner` AAB verified,
`bundletool validate` exit 0, manifest package/version/RP-ID correct,
`allowBackup=false`, cleartext disabled, installed and launched on an Android 16
emulator with no fatal exception. Details:
`reports/release_v2.10/SIGNING_VERIFICATION.md`.

**Version-code caution:** no `v2.10.0` tag or GitHub release exists, but a
Google Play upload outside this repository cannot be ruled out. The owner must
confirm code `24` was never uploaded before publishing.

---

## D. Unresolved items and exact blockers

1. **Staging project and credentials** (owner). Action: provision an isolated
   Supabase staging project; add `STAGING_SUPABASE_URL`,
   `STAGING_SUPABASE_ANON_KEY`, `STAGING_SUPABASE_SERVICE_ROLE_KEY`,
   `STAGING_ALLOWED_PROJECT_REFS` (and `STAGING_DB_URL` for migrations) to the
   protected GitHub `staging` environment. Then run
   `.github/workflows/staging.yml`.
2. **Production deployment authorization** (owner). Action: written approval,
   maintenance window, verified backup and reconciled migration history.
3. **`spatial_ref_sys` vendor ownership** (Supabase support). Action: open a
   support case; until resolved it is an accepted vendor exception.
4. **Version code 24 confirmation** (owner) before any Play upload.
5. **Physical Android devices** (owner/QA). Only an emulator was available.
6. **Admin major dependency upgrades** (`next` 15→16, `zod` 3→4, `vitest` 3→5)
   with regression evidence. Until then the strict "no unresolved
   critical/high" gate is not met.
7. **PR review/merge**: PR #6 and draft PR #7 have no reviews; no merge was
   performed.
8. **GitHub release publication**: intentionally not done; requires the gates
   above.
9. **Passkeys on a live project**: manifest RP ID is now correct
   (`ocypgybqfushqfzisnvs.supabase.co`), but registration/authentication was not
   exercised live.

## Update 2026-12-14

No live staging release occurred. The GitHub `staging` environment, staging
Supabase project and credentials still do not exist. What changed since the
original report:

- The staging guard now also validates the database URL target (14 tests pass).
- Admin dependencies are fully remediated (Next 16.5.1, Zod 4.6.7, Vitest
  5.1.2, `npm audit` 0); Pub and resolved Maven OSV scans are clean after a
  Guava 33.7.2-android pin.
- The local real-schema suite was independently rerun: 255 SQL + 12 PostgREST
  assertions, all passed.
- A pre-existing public `v2.10.0` GitHub release was found to contain
  `2.9.3+23` assets, not `2.10.0+24`; the Release workflow for it failed.
- The signed `2.10.0+24` artifacts predate the Guava pin and must be rebuilt.

Authoritative status: `docs/WEEKEND_FINAL_PRODUCTION_RELEASE_REPORT.md`
(STAGING GO AMBER, PRODUCTION GO RED, PUBLIC RELEASE GO RED).
