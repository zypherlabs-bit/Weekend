# Production deployment readiness — Weekend v2.10.0

**Decision: PRODUCTION DEPLOYMENT NO-GO.**

The existing production plan is `reports/phase_k/PRODUCTION_DEPLOYMENT_PLAN.md`.
This document records the current gate status; it does not authorize or perform
any production change.

| Requirement | Status | Evidence |
|---|---|---|
| Written owner authorization | **MISSING** | No authorization in the repository; PR #6 has no review approval |
| Production project reference verified | Identified only: `ocypgybqfushqfzisnvs` | `docs/ENVIRONMENT_AND_DATA_SAFETY.md` |
| Exact migration diff reviewed | Prepared: 043, 044, 045 | `supabase/migrations/043..045` |
| Current production migration history | **NOT VERIFIED** | Requires owner-authorized access |
| Backup / recovery verified | **NOT VERIFIED** | Requires owner-authorized access |
| Downtime assessment | No downtime expected for privilege/RLS-only migrations; not reviewed by owner | Migration comments |
| Rollback / forward-fix instructions | In each migration header | 043, 044, 045 |
| Staging passed all gates | **NO** | Staging not provisioned |
| No unresolved critical/high findings | **PARTIAL** | npm/Pub/resolved Maven OSV scans are clean as of 2026-12-14; signed artifacts must be rebuilt and the Edge Function lockfile exception remains (`DEPENDENCY_AUDIT_2026-12-14.md`) |

## Migration set awaiting authorization

| Migration | Kind | Risk |
|---|---|---|
| 043 | UPDATE column grants on `profiles` | Privilege-only; no row rewrite |
| 044 | RLS/grants: `profile_requirements`, `spatial_ref_sys`, definer functions | Privilege-only; `spatial_ref_sys` revoke is a no-op where vendor-owned |
| 045 | INSERT column grants on `profiles`; storage photo-read policies; media-visibility helper | Privilege/policy-only; no row rewrite |

All three were replayed on a disposable PostgreSQL 17 + PostGIS database
(`reports/release_v2.10/local_real_schema_suite_045.txt`) and 043–045 are
idempotent.

## Required before GO

1. Owner written authorization and a maintenance window.
2. Verified backup and restore procedure.
3. Production migration history reconciled (no drift).
4. Staging GO with the live integration suite executed.
5. PR #6 review and required CI green.
6. Signed artifacts verified (done) and release approval recorded.
