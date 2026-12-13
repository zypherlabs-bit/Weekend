# Weekend Backend Security Final Report

- **Repository:** `zypherlabs-bit/Weekend`
- **Branch:** `fix/phase-k-final-production-readiness`
- **Pull request:** [#6](https://github.com/zypherlabs-bit/Weekend/pull/6) (updated)
- **Commits:** `2c34f99` (migrations 043/044), `fe90ff7` (regression coverage + evidence)
- **Application version:** `2.10.0+24` (unchanged; no release was cut)
- **Date:** 2026-12-13

---

## A. Executive summary

The remediation focused on the residual profile-privilege finding from
migration 038 and on two further advisor findings discovered while auditing the
real schema.

**What was defective**

1. `authenticated` still held **table-level UPDATE** on `public.profiles`.
   Supabase's default privileges grant `ALL` on new public tables to the API
   roles, and migrations 006/038/039 narrowed SELECT and added column-level
   UPDATE grants without ever revoking the table-level UPDATE. Column grants are
   irrelevant while a table-level privilege exists, so any signed-in user could
   write their own `is_active`, `deleted_at`, `dating_profile_activated`,
   `is_photo_verified`, `has_minimum_photos`, `created_at`, `updated_at`, etc.
   The `protect_profile_columns()` trigger only guarded
   `verification_status`, `trust_score` and `profile_completion`.

2. `public.profile_requirements` had **RLS disabled** while `authenticated`
   held INSERT/UPDATE/DELETE/TRUNCATE. The table is the singleton that controls
   the minimum/maximum photo requirement, so any user could lower the photo
   minimum, delete the row or truncate the table.

3. `public.spatial_ref_sys` (PostGIS, no user data) had RLS disabled and
   `authenticated` held full DML. Migration 038 revoked `anon`/`PUBLIC` but not
   `authenticated`.

4. Several self-scoped SECURITY DEFINER functions were still executable by
   `anon`/`PUBLIC`. Their internal `auth.uid()` guards prevented exploitation,
   but the grants were unnecessary.

**What was fixed**

- `043_profiles_update_column_grants.sql`: revokes the broad UPDATE (and
  TRUNCATE/REFERENCES/TRIGGER) and restores UPDATE only on the columns the
  product actually edits, including `latitude`/`longitude` (location) and
  `last_active_at` (written by the same location save). It fails closed if the
  broad privilege or a protected column grant returns.
- `044_residual_advisor_findings.sql`: enables RLS and removes client writes on
  `profile_requirements`, removes API-role grants on `spatial_ref_sys` where
  the object is owned by `postgres`, and revokes `anon`/`PUBLIC` EXECUTE on
  self-scoped definer functions. It fails closed on the first two items where
  ownership makes that possible.

**Verification**

- Full migration chain 001–044 replayed from scratch on a disposable local
  PostgreSQL 17.11 + PostGIS 3.7 database, then 039–044 re-applied for
  idempotency.
- Local real-schema suite: **PASS** — 222 SQL checks, 0 failed; 10 PostgREST
  assertions, 0 failed. Sections: PRE-FIX 6, AFTER-040 3, SEC-01 45, F-022 21,
  RLS 68, DISCOVERY 17, BLOCKS 22, UNMATCH 6, DELETION 27, HARDEN 7.
- Pre-fix probes reproduce the original defects (they pass only while the
  defects are present); post-fix assertions prove they are gone.
- `flutter analyze`: no issues. `flutter test`: 543 passed, 36 skipped, 0 failed.
- Admin (`npm run verify`): typecheck, unit tests and production build pass.

**Release decision:** **NO-GO for a production release.** The code fix is
verified locally, but it has not been applied to a staging Supabase project,
the live integration suite was not executed, and no signed release artifact was
built or published. See section I.

---

## B. Vulnerability register

| ID | Severity | Root cause | Fix | Test evidence | Status |
|---|---|---|---|---|---|
| V-01 | High | Supabase default privileges left table-level UPDATE on `profiles`; column grants cannot override it. Trigger protected only 3 columns. | 043: revoke table-level UPDATE from anon/authenticated/PUBLIC; re-grant 25 editable columns; fail-closed guard. | Pre-fix: REST PATCH `is_active` → 204. Post-fix: → 403. SQL: table UPDATE absent, 12 protected columns denied, 45/45 SEC-01 checks. | **Fixed, locally verified** |
| V-02 | High | `profile_requirements` had RLS disabled with full client DML. | 044: enable RLS, SELECT-only policy, revoke writes/TRUNCATE. | HARDEN: RLS true; client UPDATE/DELETE denied. | **Fixed, locally verified** |
| V-03 | Medium | `spatial_ref_sys` has RLS disabled; `authenticated` kept full DML from 038. | 044: revoke API-role grants. In production the table is owned by `supabase_admin`, so the revoke is a documented no-op there. | HARDEN passes locally. Production remains blocked on vendor ownership. | **Partially fixed / blocked** |
| V-04 | Low | `anon`/PUBLIC could EXECUTE self-scoped definer functions (internal guards present). | 044: revoke from PUBLIC/anon; keep authenticated/service_role. | HARDEN: anon EXECUTE false; required app RPCs still available. | **Fixed, locally verified** |
| V-05 | Medium | `authenticated` keeps table-level INSERT on `profiles`; the protection trigger is UPDATE-only, so an orphan profile could be inserted with forged flags. | Not changed: the assignment explicitly requires preserving INSERT behavior. Recommended follow-up: column-scoped INSERT or an INSERT branch in `protect_profile_columns()`. | Not tested (no regression was introduced). | **Open residual** |
| V-06 | Low | Storage policy "read approved profile photos" applies to `public`, so `anon` can read approved photos if it can reach the private bucket. | Not changed. Approved photos are intentionally public to signed-in users; the anon scope is broader than intended. | Not tested. | **Open residual** |
| V-07 | Medium | `029_enable_rls_spatial_ref_sys.sql` is held back because production ownership belongs to `supabase_admin`. | Requires vendor/superuser action; tracked with held migration 029. | Not executable in this environment. | **Blocked (owner dependency)** |

---

## C. Migration report

| Migration | Status |
|---|---|
| 001–038 | Present and ordered. Replayed from scratch on the disposable DB. |
| 029 | Intentionally held in `supabase/migrations-held/` (PostGIS table owned by `supabase_admin` in production). Not in the 001–044 chain. |
| 039–042 | Present; replayed and re-applied for idempotency. |
| **043_profiles_update_column_grants.sql** | **New.** Applied, then re-applied (idempotent). Fail-closed guard passed. |
| **044_residual_advisor_findings.sql** | **New.** Applied, then re-applied (idempotent). Fail-closed guard passed. |

Both new migrations are privilege/RLS-only: they contain no `INSERT`,
`UPDATE`, `DELETE`, `TRUNCATE`, `DROP` or table rewrite against application
data.

## D. Security test report

| Suite | Passed | Failed | Skipped | Not executed |
|---|---|---|---|---|
| Local real-schema SQL checks | 222 | 0 | 0 | — |
| Local PostgREST assertions | 10 | 0 | 0 | — |
| Flutter unit/widget tests | 543 | 0 | 36 | Integration tests requiring devices |
| Flutter analyze | 1 (clean) | 0 | — | — |
| Admin typecheck / unit / build | 3 | 0 | 0 | Playwright E2E |
| Live Supabase integration tests | — | — | — | **Not executed:** no isolated staging project/credentials in this environment |
| Supabase Security Advisor on production | — | — | — | **Not executed:** no authorized production access |
| Account deletion against a live project | — | — | — | **Not executed:** only the SQL/cascade path is covered locally |

The 36 skipped Flutter tests were skipped by the existing test suite; they are
not reported as passed.

## E. Data preservation report

- **Database used for every test:** disposable local database `weekend_local`
  on `127.0.0.1:55432`, rebuilt with `drop database ... with (force)` by the
  runner on each invocation.
- No connection was made to any Supabase project. The harness never reads
  `.env`; credentials present on the machine were not used.
- No production or staging table was altered, and no user record, photo,
  match, like, conversation or message was touched.
- New migrations only change privileges and RLS metadata; they do not read or
  write rows.
- Existing-record compatibility with 043/044 was exercised by the fixture
  (12 identities with pre-existing profiles, photos, matches, messages, plans,
  notifications, referrals) before the migrations were applied, and all suites
  passed afterwards.
- I cannot claim production data is untouched based on inspection of the
  production database, because no such access exists in this environment. The
  claim here is limited to: **no command in this session targeted production
  or staging.**

## F. Backend integration report

| Workflow | Verification |
|---|---|
| Profile edit (`buildProfilePayload`) | Every written column is in 043's allowlist; owner UPDATE succeeds through PostgREST (204). |
| Date-of-birth update | `date_of_birth` granted. |
| Signup detail write | `date_of_birth`, `gender`, `relationship_intent` granted. |
| Location save | `latitude`, `longitude`, `city`, `locality`, `country`, `last_active_at` granted; owner coordinate UPDATE verified. |
| Languages update | `languages` granted. |
| Profile creation / orphan recovery | INSERT behavior deliberately unchanged. |
| Cross-account profile write | RLS returns 0 rows (SQL). |
| Protected account state | PostgREST PATCH `is_active` → 403; SQL denials for the full protected set. |
| Account deletion (SQL step) | 27/27 checks, including ownership guards and `auth.users` cascade. Live Edge Function path not executed. |
| Messaging / realtime authorization | RLS matrix 68/68 (membership-scoped read/send, cross-conversation denial). Realtime subscription behavior was not exercised against a live project. |
| Storage authorization | Policies inspected (private bucket, own-folder writes, approved-photo reads); live signed-URL flow not executed. |

## G. CI/CD report

- Changes pushed to `origin/fix/phase-k-final-production-readiness` at
  `6e6f8bd` (`fe90ff7` for the code changes); PR #6 updated.
- CI was triggered for both pushes and the PR events. Run IDs:
  `49144270605` / `49144275881` (`fe90ff7`) and `49144530990` /
  `49144537632` (`6e6f8bd`). They were still **in progress at handoff**, so no
  CI success is claimed for these commits.
- Existing GitHub workflows: `ci.yml` (format, analyze, test, release APK
  verification), `release.yml`, `update-analytics.yml`.
- `ci.yml` covers Flutter only. The database security suite is not yet wired
  into CI because it needs a PostgreSQL+PostGIS service, PostgREST and a local
  JWT secret; adding an unverified workflow was out of scope for this change.
  This is recorded as an open item in section I.

## H. Release report

**No release was published.**

- Version remains `2.10.0+24`.
- No APK/AAB was built for this change and no artifact was signed with the
  production key.
- No GitHub release or tag was created.
- Rationale: the strict definition of done requires staging/live verification,
  a complete integration suite and correctly signed artifacts. Producing a
  release without those gates would violate the assignment's own rules.

## I. Remaining blockers

1. **Staging Supabase project/credentials.** 043/044 must be applied and the
   live integration suite executed against an isolated staging project before
   production. Owner: project owner.
2. **Production migration authorization.** Applying 043/044 to production
   requires an approved maintenance window and a verified backup. Owner:
   project owner.
3. **`spatial_ref_sys` ownership.** Production ownership by `supabase_admin`
   blocks the revoke/RLS remediation (held migration 029). Owner: Supabase
   support / vendor action.
4. **Live integration and realtime tests.** No staging project was available,
   so account deletion over HTTP, realtime authorization, storage signed URLs
   and the full auth lifecycle were not executed end-to-end.
5. **CI database job.** The real-schema security suite is local-only; wiring
   it into GitHub Actions remains to be done.
6. **Residuals V-05 (profiles INSERT) and V-06 (anon photo reads).** Recommended
   follow-up migrations.
7. **Dependency drift.** `flutter pub outdated` reports numerous outdated
   packages. No upgrades were made because compatibility and regression testing
   could not be completed in this change.

---

## Final decision

**Security remediation: GO for review and staging deployment.**

**Production release: NO-GO.**

The two high-severity database findings are fixed and proven on the real
migration chain with reproducible tests, but production/staging verification,
live integration testing and signed release artifacts are owner-dependent
gates that were not satisfied in this environment.

## Update 2026-12-14

- The full local real-schema suite was independently rerun on disposable
  PostgreSQL 17 + PostGIS + PostgREST: **PASS**, 255 SQL assertions and 12
  PostgREST assertions, 0 failures
  (`reports/release_v2.10/local_real_schema_suite_045_rerun_2026-12-14.txt`).
- Dependency remediation is complete for npm, Pub and resolved Android Maven
  coordinates (0 known OSV advisories); see
  `reports/release_v2.10/DEPENDENCY_AUDIT_2026-12-14.md`.
- No staging or production database was contacted. `spatial_ref_sys` remains a
  vendor-owned exception (held migration 029).
- Production release remains **NO-GO**; the authoritative status is
  `docs/WEEKEND_FINAL_PRODUCTION_RELEASE_REPORT.md`.
