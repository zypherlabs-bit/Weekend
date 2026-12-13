# Weekend final production release report

**Date:** 2026-12-14
**Repository:** https://github.com/zypherlabs-bit/Weekend
**Branch:** `release/staging-live-verification-v2.10.0`
**Code baseline:** `c1314c8` (after `a567929` admin dependency upgrade)
**Evidence commit / CI:** `54352b6` / run 49161787012 (success)
**App version:** `2.10.0+24`
**Android application ID:** `com.zypherlabs.weekend`
**Flutter / Dart:** 3.41.9 / 3.11.5

This report replaces optimistic release claims with independently verified
evidence. A gate is only GREEN when its acceptance criteria were actually
executed. No deployment, vendor confirmation or device test is inferred.

---

## Master release dashboard

| Decision | Status | Basis |
|---|---|---|
| STAGING GO | **AMBER** | Staging harness, fail-closed guards and workflow are ready and tested; no staging project, GitHub `staging` environment or credentials exist, so no live integration test has run. |
| PRODUCTION DEPLOYMENT GO | **RED** | Blocked by STAGING GO, missing written owner authorization, unverified backup/recovery, unreconciled production history and the vendor-owned `spatial_ref_sys` item. Nothing was deployed. |
| PUBLIC RELEASE GO | **RED** | Blocked by production deployment, unconfirmed Play version-code history, stale signed artifacts (they predate the Guava fix) and a pre-existing mislabeled public `v2.10.0` release. |

The mission is **not complete**. Two independent external prerequisites
(staging credentials and production authorization) cannot be supplied from this
environment.

---

## 1. Repository and release state

| Item | Verified value |
|---|---|
| Current branch | `release/staging-live-verification-v2.10.0` |
| Latest code commit | `c1314c8` — staging DB-target validation + Guava pin |
| Prior admin commit | `a567929` — Next 16 / Zod 4 / Vitest 5 |
| Existing PR baseline | PR #6 (`fix/phase-k-final-production-readiness` → `master`), open |
| `v2.10.0` tag | **Exists** locally and on `origin`, at `9658da0` (2026-12-08), `pubspec` `2.10.0+24` |
| Public `v2.10.0` GitHub release | **Exists**: https://github.com/zypherlabs-bit/Weekend/releases/tag/v2.10.0 |
| Release workflow for `v2.10.0` | **Failed** (run 48130664992) |

### 1.1 Public `v2.10.0` release is mislabeled

The public `v2.10.0` release assets were downloaded and inspected on
2026-12-14:

| Asset | SHA-256 | Actual version |
|---|---|---|
| `app-release.apk` | `E8ACCC3E85CFB810169D99A9E250D4D167A0DB881BFA2B22458ADB0AC78C37F7` | **2.9.3 (versionCode 23)** |
| `app-release.aab` | `E5CDD88555A85DD27781755F2B20EBC3A61BC9295F939E76917F5BA2E05649C8` | **2.9.3 (versionCode 23)** |

Both are signed by the established production certificate
`15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594`.
They are **not** the `2.10.0+24` artifacts recorded in `release/`. The release
workflow failed, so these assets have no CI build provenance. They must not be
deleted or replaced without owner authorization.

The previous statement in `release/RELEASE_MANIFEST.md` that no `v2.10.0` tag
or GitHub release existed was incorrect and has been corrected.

---

## 2. Database migration state

| Item | Value |
|---|---|
| Repository chain | `001`–`045`, with `029` intentionally held |
| Files in `supabase/migrations/` | 44 |
| Held migration | `supabase/migrations-held/029_enable_rls_spatial_ref_sys.sql` (requires `supabase_admin`/vendor action) |
| Latest migration | `045_profiles_insert_grants_and_photo_read_scope.sql` |
| Checksums | `reports/release_v2.10/migration_checksums_sha256.txt` |
| Local replay | **PASS** on disposable PostgreSQL 17 + PostGIS (2026-12-14 rerun) |
| Staging history | **Not reconciled** — no staging project |
| Production history | **Not reconciled** — no authorized access |

The local suite replayed the real chain, reproduced the pre-fix defects, applied
039–045 and asserted the post-fix behaviour. `029` is deliberately excluded and
is tracked as the vendor-owned `spatial_ref_sys` exception.

---

## 3. Executed verification evidence

All commands below were run on 2026-12-14 in this workspace.

| Check | Command | Result |
|---|---|---|
| Flutter analysis | `flutter analyze` | **No issues found** |
| Flutter tests | `flutter test` | **543 passed, 36 skipped, 0 failed** |
| Admin verification | `npm run verify` (admin) | **PASS** — typecheck, 9 Vitest tests, Next 16 production build |
| npm advisories | `npm audit` (admin) | **0 vulnerabilities** |
| Pub advisories | OSV batch over `flutter pub deps --json` | **0** findings across **211** packages |
| Android Maven advisories | OSV batch over resolved `releaseRuntimeClasspath` | **0** findings across **174** resolved coordinates after the Guava pin |
| Database security suite | `supabase/test/local/run_local_real_schema.ps1` on disposable PostgreSQL 17 + PostGIS + PostgREST | **PASS** — **255 SQL assertions** and **12 PostgREST assertions**, 0 failed |
| Staging target guard | `node --test supabase/test/staging/guard.test.mjs` | **14 passed** |
| Production deploy guard | `node --test supabase/test/production/guard.test.mjs` | **9 passed** |
| SBOM | `node scripts/generate_sbom.mjs` | Regenerated, **526 components** (Dart + npm) |
| GitHub Actions CI (`54352b6`) | PR #7 CI run 49161787012 | **SUCCESS** — `admin`, `db-security`, `build-and-test` all passed |

The **36 skipped Flutter tests** are the staging-gated integration harness. They
are **not** counted as passes. No live staging test ran.

### 3.1 Independent database rerun

Evidence:
`reports/release_v2.10/local_real_schema_suite_045_rerun_2026-12-14.txt`

Section totals: `AFTER-040 3`, `BLOCKS 22`, `DELETION 27`, `DISCOVERY 17`,
`F-022 21`, `HARDEN 7`, `PRE-FIX 9`, `RLS 68`, `SEC-01 45`, `UNMATCH 6`,
`V-05/V-06 30` = **255 checks, all passed**. PostgREST probes verified:
coordinate denial, public-column readability, anon denial, report eligibility,
protected update/insert denial and editable-column writes.

### 3.2 Dependency remediation

| Package | Before | After |
|---|---|---|
| `next` | 15.5.29 | **16.5.1** |
| `zod` | 3.24.x | **4.6.7** |
| `vitest` | 3.2.7 | **5.1.2** |
| `com.google.guava:guava` (Maven) | 33.3.1-android | **33.7.2-android** (Gradle constraint) |

Full record: `reports/release_v2.10/DEPENDENCY_AUDIT_2026-12-14.md`.

---

## 4. Signed artifact verification

Local artifacts in `release/` were independently rechecked:

| Artifact | SHA-256 |
|---|---|
| `Weekend-v2.10.0-release.aab` | `2126972496480B93A56D2E36308223D576FB13A128D130CB56746F8916D76303` |
| `Weekend-v2.10.0-release.apk` | `B435F05F0CD0641D8B5890E4401C704CCBD07A1CA517EB53B03D61817BE1AD70` |

| Check | Result |
|---|---|
| `apksigner verify` | **Valid** APK Signature Scheme v2 |
| Certificate SHA-256 | `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594` |
| Signing continuity | Same certificate on v2.9.2 (code 22), v2.9.3 (code 23), v2.10.0 (code 24) |
| `jarsigner -verify` (AAB) | **Verified** (exit 0) |
| `bundletool validate` | **PASS** (exit 0) |
| `aapt2 dump badging` | `com.zypherlabs.weekend`, `2.10.0`, versionCode 24, minSdk 24, targetSdk 36 |
| Manifest hardening | `allowBackup=false`, `usesCleartextTraffic=false`, network security config present |

**Important:** these artifacts were built **before** the Guava 33.7.2-android
constraint. They remain validly signed but do not contain the latest dependency
fix. A fresh signed build is required before publication.

---

## 5. STAGING GO

**Status: AMBER.**

### 5.1 What is ready

- Staging harness with eight area suites plus shared gate
  (`supabase/test/staging/`).
- Fail-closed guard verifies the Supabase URL, project allowlist, anon/service
  key identity, production refusal, and now the **database URL target**.
- Guard regression tests: 14/14 passed.
- Manual, environment-protected staging workflow
  (`.github/workflows/staging.yml`) that re-verifies the target immediately
  before `supabase db push`.

### 5.2 What is missing

Verified with `gh api repos/zypherlabs-bit/Weekend/environments` and
`gh secret list`:

- No isolated Supabase staging project.
- No GitHub `staging` environment (only `github-pages` exists).
- No `STAGING_SUPABASE_URL`, `STAGING_SUPABASE_ANON_KEY`,
  `STAGING_SUPABASE_SERVICE_ROLE_KEY`, `STAGING_DB_URL` secrets.
- No `STAGING_ALLOWED_PROJECT_REFS` variable.
- No live staging migration history to reconcile.
- No staging Auth/Storage/Realtime/Edge Function configuration.

### 5.3 Acceptance criteria

| Criterion | Status |
|---|---|
| Isolated staging identity verified | **NOT MET** |
| Required migrations applied | **NOT MET** |
| Mandatory live integration tests pass | **NOT MET** (36 harness tests skipped) |
| All 10 Edge Functions tested live | **NOT MET** |
| RLS and storage authorization tested live | **NOT MET** |
| Realtime tested live | **NOT MET** |
| Account deletion tested on synthetic staging users | **NOT MET** |
| No critical/high staging defect | **NOT DETERMINED** |
| Physical device testing complete | **NOT MET** |
| Reproducible evidence committed | **PARTIAL** (harness + guards only) |

**Exact missing prerequisite:** an isolated Supabase staging project plus the
five protected environment values, supplied by the owner.

---

## 6. PRODUCTION DEPLOYMENT GO

**Status: RED.**

| Requirement | Status |
|---|---|
| STAGING GO | **AMBER** (not GREEN) |
| Written owner authorization | **MISSING** |
| Maintenance window | **MISSING** |
| Backup verified and recovery tested | **MISSING** |
| Production migration history reconciled | **NOT DONE** (no authorized read access) |
| `spatial_ref_sys` vendor resolution | **PENDING** (held 029) |
| Migrations applied | **NONE** |
| Production smoke tests | **NOT RUN** |
| Monitoring confirms health | **NOT RUN** |

### 6.1 Prepared deployment control

`.github/workflows/production-deploy.yml` was added. It is manual-only,
requires the protected `production` environment, and refuses to run unless:

- `target_project_ref` equals the protected `PRODUCTION_PROJECT_REF` variable,
- `PRODUCTION_DB_URL` identifies that same project,
- a verified backup timestamp is within 24 hours,
- STAGING GO evidence is supplied.

It defaults to a dry run and only applies migrations when the operator types
`APPLY`. Its guard is covered by 9 passing unit tests. It has **not run**,
because the `production` environment, secrets and authorization do not exist.

### 6.2 Pending migration set

Migrations `043`, `044` and `045` are the latest privilege/RLS changes; the
production history must first be read and reconciled against the whole
`001`–`045` chain (with held `029`).

---

## 7. PUBLIC RELEASE GO

**Status: RED.**

| Criterion | Status |
|---|---|
| Production deployment verified | **NO** |
| Version code valid and unused | **UNCONFIRMED** |
| Established signing identity verified | **YES** (certificate continuity confirmed) |
| Signed APK verified and installable | **PARTIAL** (verified; emulator only, not physical device) |
| Signed AAB verified | **YES** (validated; stale dependency tree) |
| Mandatory CI checks | **PASS** for code commit `54352b6` (run 49161787012); release/deployment checks remain blocked |
| No critical/high vulnerability | **YES for npm/Pub/Maven** after remediation; Edge Function lockfile exception remains |
| Release documentation complete | **IN PROGRESS** |
| GitHub release published | **NO new release**; a mislabeled `v2.10.0` release already exists |

### 7.1 Version code

`24` is the version code in the local artifacts. The public `v2.10.0` release
actually contains `2.9.3+23`, so it does not prove that `24` was consumed.
Play Console history is not accessible from this environment and **cannot be
inferred from Git tags**. The owner must confirm before publication; if `24`
was uploaded, bump to `25` and rebuild.

### 7.2 Remaining release work

1. Confirm Play version-code history.
2. Rebuild signed APK/AAB after the Guava pin and any version-code change.
3. Re-run signing and bundle verification on the new artifacts.
4. Obtain production deployment and release approval.
5. Publish a correctly labeled release with accurate notes and provenance.

---

## 8. Physical Android testing

`adb devices -l` returned **no devices**. Two emulator AVDs exist
(`Weekend_API36`, `Weekend_PhaseD`), but an emulator is explicitly **not** a
physical-device test. No camera, gallery, notification, network-loss or
background/foreground validation on real hardware was performed or claimed.

The app was not launched against production for testing. Doing so would violate
the data-safety rules.

---

## 9. Blocker register

| ID | Blocker | Root cause | Work completed | Exact missing prerequisite | Responsible party | Impact |
|---|---|---|---|---|---|---|
| B-01 | No live staging run | No isolated Supabase staging project or protected environment | Harness, DB-target guard, staging workflow | Staging project + 4 secrets + allowlist variable | Owner | STAGING GO, then PROD/RELEASE |
| B-02 | No physical-device test | No hardware or device service | Emulator-only evidence reviewed; device test package exists | Two physical Android devices or authorized device service | Owner | STAGING GO / RELEASE |
| B-03 | Production not deployable | No written authorization, maintenance window or access | Deployment workflow and guard prepared | Owner authorization + production environment + DB credential | Owner | PRODUCTION GO |
| B-04 | Recovery unproven | No backup verified or restore procedure exercised | Requirements documented | Authorized backup access and recovery owner | Owner / Supabase | PRODUCTION GO |
| B-05 | Production history unknown | No read-only production access | Migration checksums generated | Authorized read-only DB access | Owner | PRODUCTION GO |
| B-06 | `spatial_ref_sys` vendor-owned | PostGIS table owned by `supabase_admin` | Held migration 029 + documented exception | Supabase vendor support / supported grant path | Supabase + owner | Security exception |
| B-07 | Version code unconfirmed | No Play Console access | Artifact reports code 24; public release is code 23 | Play Console upload history | Owner | PUBLIC RELEASE GO |
| B-08 | Signed artifacts stale | Built before Guava 33.7.2 pin | Constraint applied and Gradle-verified | Fresh signed build after version-code decision | Release owner | PUBLIC RELEASE GO |
| B-09 | Mislabeled public `v2.10.0` release | Assets are `2.9.3+23`, workflow failed | Assets independently inspected and documented | Owner decision to correct the release | Owner | PUBLIC RELEASE integrity |
| B-10 | Edge Functions not locked | Remote URL imports, no `deno.lock` | Imports reviewed; no known OSV advisory | `deno.lock` and locked deploy | Backend | Accepted exception |

---

## 10. Accepted exceptions

| Exception | Rationale / mitigation | Owner | Expiry |
|---|---|---|---|
| `spatial_ref_sys` RLS | Vendor-owned PostGIS object; zero user data; held migration 029 is not applied. Customer-side grants are addressed in 044 where possible. | Supabase / owner | Vendor response |
| Edge Function remote imports without `deno.lock` | Version-pinned imports except `send-notification` (`@2`); no known advisory. | Backend | Next Edge Function deploy |
| GitHub Actions use major tags | Maintained upstream actions; pin to SHAs as hardening. | Maintainers | Next workflow change |
| Public `v2.10.0` release contains `2.9.3+23` | Documented; no modification without owner authorization. | Owner | Remediation decision |

---

## 11. Evidence index

| Evidence | Location |
|---|---|
| Migration checksums | `reports/release_v2.10/migration_checksums_sha256.txt` |
| Local real-schema rerun | `reports/release_v2.10/local_real_schema_suite_045_rerun_2026-12-14.txt` |
| Dependency audit | `reports/release_v2.10/DEPENDENCY_AUDIT_2026-12-14.md` |
| Dependency register | `reports/release_v2.10/DEPENDENCY_SECURITY_REGISTER.md` |
| SBOM | `reports/release_v2.10/sbom.cdx.json` |
| Signing verification | `reports/release_v2.10/SIGNING_VERIFICATION.md`, `release/RELEASE_MANIFEST.md` |
| Production readiness | `reports/release_v2.10/PRODUCTION_DEPLOYMENT_READINESS.md` |
| Staging setup | `docs/WEEKEND_STAGING_SETUP.md`, `supabase/test/staging/README.md` |
| Environment safety | `docs/ENVIRONMENT_AND_DATA_SAFETY.md` |
| Blocker register | `docs/WEEKEND_FINAL_BLOCKER_REGISTER.md` |

CI references:

- Current code commit `54352b6` on PR #7 (**success**):
  https://github.com/zypherlabs-bit/Weekend/actions/runs/49161787012
  - `admin`: SUCCESS
  - `db-security`: SUCCESS
  - `build-and-test`: SUCCESS
- Prior pushed baseline `9211117` (success):
  https://github.com/zypherlabs-bit/Weekend/actions/runs/49154705335
- PR #6 baseline `c5b8b58` (success):
  https://github.com/zypherlabs-bit/Weekend/actions/runs/49144675176
- Failed `v2.10.0` Release run:
  https://github.com/zypherlabs-bit/Weekend/actions/runs/48130664992

---

## 12. What would turn each gate GREEN

**STAGING GO:** provision an isolated staging project; create the protected
`staging` GitHub environment with the four secrets and allowlist variable;
apply the migration chain after reconciling history; run the full live suite
including all 10 Edge Functions, RLS/storage/realtime negatives, and synthetic
account deletion; complete physical-device testing; commit the evidence.

**PRODUCTION DEPLOYMENT GO:** STAGING GO + written owner authorization +
maintenance window + verified backup/restore + reconciled production history +
resolved or formally accepted `spatial_ref_sys` item + approved migrations
applied + non-destructive smoke tests + monitoring.

**PUBLIC RELEASE GO:** PRODUCTION DEPLOYMENT GO + confirmed unused version code
+ fresh signed APK/AAB verified against the established certificate + all
mandatory CI checks + accurate release notes and corrected public release.

---

## 13. Safety attestation

- No production user data was read, modified or deleted.
- No production credentials were loaded; `.env` was not read.
- No destructive test ran against a remote project.
- No fake users or profiles were created in production.
- No security control was weakened to obtain a green result.
- Skipped tests were never counted as passes.
- No deployment, vendor approval or physical-device result was fabricated.
