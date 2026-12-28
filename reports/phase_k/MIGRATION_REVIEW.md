# Phase K — Migration Review (039–042)

**Date:** 2026-12-13
**Reviewer:** automated Phase K session (local PostgreSQL 17.11 harness)
**Status:** Review PASS for 039/040. 041/042 are additional forward fixes found by the
real-schema replay and require their own production approval. Deployment to
staging/production remains **BLOCKED** on owner credentials.

> **Scope change:** 039 and 040 were the pre-approved fixes. Replaying the real
> migration chain on a disposable PostgreSQL 17.11 + PostGIS database and running
> the full RLS/discovery matrix surfaced two further defects, fixed by 041
> (`auth_user_state` kept expired bans forever) and 042 (banned accounts stayed in
> the nearby deck and could be liked). Only 039/040 are covered by the existing
> production approval; 041/042 must not be deployed without a new explicit owner
> approval.

---

## 1. Checksums

```text
1b5e4876c5ecedd40b5a2f74b51ac7f314bcce3b06fb9bed310cb750b4e9a238  039_profile_coordinate_column_grants.sql
b0252c45a5a804d71ab13f4bef6fee8c39824bc8824a380842492af9baf448cb  040_submit_report_target_eligibility.sql
476eca413e90113162aac35a649b9b8d7cd715bca83b6eafa5edce33e9a5d5ae  041_auth_user_state_active_bans_only.sql
44a1be3c8158f546947a15261e0f28416f01a9c1bb347950c0bb8127e6de1636  042_discovery_ban_exclusion.sql
```

Recorded in `reports/phase_k/evidence/migration_039.sha256`,
`migration_040.sha256` and `migration_041_042.sha256`. These are the checksums that must be
re-confirmed immediately before any deployment.

## 2. Migration ordering and dependencies

Both migrations follow 038 and depend only on objects created by 001–038:

| Migration | Dependency | Verified |
|---|---|---|
| 039 | `public.profiles` and all 35 granted SELECT columns exist by 038 | Yes — static scan of 001–038 found every column; 37 profile columns exist, 35 are granted (the 2 excluded are exactly `latitude`/`longitude`) |
| 039 | No public view exposes coordinates | Yes — the only view created by the migrations is `auth_user_state` (id/deleted_at/banned_until). 039 also fails closed if any public view exposes coordinates at deployment |
| 040 | `public.reports` (001), `reports_report_type_check` + `idx_reports_one_open_per_pair` (026) | Yes |
| 040 | `public.auth_user_state` view (022) | Yes |
| 040 | `profiles.deleted_at` (001) | Yes |
| 040 | Existing `submit_report(uuid, text, text)` signature (026, last granted in 038) | Yes — `create or replace` keeps the same signature |

## 3. Migration 039 — SEC-01

### Root cause confirmed in source

- 006 revoked table-level SELECT and granted a coordinate-free column allow-list.
- 023 line 70 wrote `grant select, update (<columns>) on public.profiles to authenticated`.
  In PostgreSQL a column list binds only to the privilege immediately preceding it, so this
  granted **table-level SELECT** (all columns, including coordinates) plus column-level UPDATE.
- RLS on profiles allows any authenticated user to read any profile row, so table-level SELECT
  exposed every user's raw latitude/longitude.

### Privilege semantics

- Table-level SELECT is a superset of every column. Revoking a column while table-level SELECT
  exists has no effect; 039 therefore revokes table-level SELECT **first** for `anon`,
  `authenticated` and `PUBLIC`, then revokes the coordinate columns, then re-grants the allow-list.
- `has_table_privilege` / `has_column_privilege` account for inherited privileges, so the
  self-check would fail if `authenticated` obtained SELECT through another role.
- Column-level UPDATE for `latitude`/`longitude` is deliberately kept: the client's only
  coordinate reference is an owner-scoped location UPDATE
  (`lib/repositories/discovery_repository.dart:528`). RLS restricts that UPDATE to `auth.uid() = id`.

### Client compatibility audit

Every `.from('profiles')` call site in `lib/` was scanned:

- No call site SELECTs `latitude`/`longitude` (14 coordinate references are local GPS values,
  RPC parameters, or the owner-scoped UPDATE).
- No `select('*')` on profiles exists.
- Discovery distance is computed inside SECURITY DEFINER RPCs, which read coordinates as the
  function owner and are unaffected by the grants.

### Self-verification

The DO block fails the migration if: table-level SELECT survives for `authenticated`; coordinate
SELECT survives for `authenticated` or `anon`; a required public column was over-revoked; or a
public view exposes coordinates. Fail-closed behaviour was proven locally (the migration
re-applies cleanly and its checks pass).

### Idempotency

Re-applying 039 on the harness database succeeded (REVOKE/GRANT/DO ×2, no error). It contains no
non-idempotent DDL.

## 4. Migration 040 — F-022

### Root cause confirmed in source

026 required the target to exist in `auth_user_state`, which is the registry of **deleted or
banned** users only. Active users were rejected and only deleted/banned users accepted.

### Preserved validations

040 changes only the target-eligibility predicate. It preserves: authentication requirement,
null/self target rejection, category allow-list, 20-per-24h rate limit, open-report duplicate
absorption, authenticated-only EXECUTE grant, SECURITY DEFINER with pinned `search_path`.

The new predicate requires a live profile (`deleted_at is null`) **and** rejects membership in
`auth_user_state`. Rejected targets raise before any insert; proven locally (0 rows written).

### Behaviour changes

- `already_open` is now captured **before** insert, so it describes what the caller found
  (026 computed it after insert and always returned true). This is a correctness improvement, not
  a weakening.
- Deactivated-but-not-deleted targets remain reportable (documented product policy).

### Observations (pre-existing, not introduced by 040)

- `auth_user_state` includes any non-null `banned_until`, including expired temporary bans. This
  affects discovery and reporting alike and predates Phase K. Severity: low.
  **Resolved by 041** (see §5).

## 5. Migration 041 — expired temporary bans

### Root cause confirmed on the real schema

`auth_user_state` (022) was defined as `where deleted_at is not null or banned_until is not null`,
so a temporary ban stayed in the registry after it expired. Any predicate based on plain
membership inherits a permanent exclusion. A probe between 040 and 041 reproduced it: an
expired-ban account was still rejected by `submit_report` with `Profile unavailable`.

### Remediation

The view is re-created with identical columns, types, grants and security model, keeping only
deleted accounts and bans where `banned_until > now()`. No table data changes and no policy is
weakened; predicates that already compare `banned_until > now()` stay correct.

### Verification

After 041 the registry excludes the expired ban while still containing a deleted account and an
actively banned account; the expired-ban account is reportable again
(`supabase/test/local/20_security.sql`, `30_rls.sql`).

## 6. Migration 042 — banned accounts in discovery and likes

### Root cause confirmed on the real schema

- `get_nearby_profiles` (031) filtered `is_active` and `deleted_at` but never consulted
  `auth_user_state`. An account with an active `banned_until` whose profile row was still active
  remained in the nearby deck (reproduced: banned account returned to another user's deck).
  `search_profiles` already had the account-state predicate; the primary deck did not.
- `record_like` (032) rejected deleted targets but accepted a temporarily banned target,
  allowing a match/message path to a banned account.

### Remediation

Both functions are re-created with the same signatures, return types, security model and
business rules, adding only the account-state exclusions that already exist in `search_profiles`.
No RLS policy or grant is weakened. Execute grants stay `authenticated`-only.

### Verification

`supabase/test/local/40_discovery_safety.sql` asserts that an activated, currently banned
account never appears in the nearby deck, is absent from search, cannot be liked, and re-enters
discovery once the ban elapses, while a deleted account stays out.

## 7. Rollback strategy

| Migration | Rollback | Recommended |
|---|---|---|
| 039 | Restoring the old grant re-opens SEC-01 | **Forward-fix only** |
| 040 | Restoring the 026 body re-breaks reporting | **Forward-fix only** |
| 041 | Re-creating the 022 view restores the permanent exclusion | **Forward-fix only** |
| 042 | Re-creating the 031/032 bodies restores the ban bypass | **Forward-fix only** |

Both migrations are additive/corrective and do not alter data. A forward-fix migration is the
approved strategy if either fails verification.

## 8. Local execution evidence

### Real-schema replay (new)

The real migration chain 001–038 was replayed on a disposable PostgreSQL 17.11 + PostGIS
database (Supabase-compatible bootstrap: API roles, `auth` schema/functions, `storage`,
realtime publication), then seeded with 12 independent identities, and exercised over
PostgREST v16.8 as well as direct SQL. The full run is repeatable with
`supabase/test/local/run_local_real_schema.ps1`; transcript:
`reports/phase_k/evidence/local_real_schema_suite.txt`.

| Check | Result |
|---|---|
| 001–038 replay with `ON_ERROR_STOP` | PASS (0 failed migrations) |
| Pre-fix REST: A reads B coordinates | VULNERABLE, HTTP 200 (reproduced) |
| Pre-fix REST: active report | HTTP 400 `Profile unavailable` (reproduced) |
| Post-fix REST: A reads B coordinates | HTTP 403 `permission denied` |
| Post-fix REST: public columns | HTTP 200 |
| Post-fix REST: anon coordinates | HTTP 401 |
| Post-fix REST: active report | HTTP 200 `{"submitted": true}` |
| 039–042 idempotent re-apply | PASS |
| SQL assertion matrix | **195 checks, 195 passed, 0 failed** |

### Two-identity harness (Phase J/K baseline)

| Check | Result |
|---|---|
| 039 before fix: A reads B coordinates | VULNERABLE (reproduced) |
| 039 after fix: A cannot read B coordinates | PASS |
| 039 after fix: B cannot read A coordinates (Phase K addendum) | PASS |
| `SELECT *`, `WHERE latitude`, `ORDER BY longitude` | denied (PASS) |
| Public profile columns readable | PASS |
| Owner location update | 1 row |
| Cross-account coordinate update | 0 rows (both directions) |
| Non-granted column update (`trust_score`) | denied (PASS) |
| anon access | denied (PASS) |
| SECURITY DEFINER distance RPC | works (PASS) |
| 040 before fix: active target | rejected (reproduced) |
| 040 after fix: active target accepted / duplicate absorbed | PASS |
| Deleted, banned, unknown, self, null, invalid category | rejected (PASS) |
| Inactive-but-live target | accepted (PASS) |
| Unauthenticated caller / rate limit | rejected (PASS) |
| Reverse direction B reports A | PASS |
| Duplicate across different categories | 1 row |
| Target cannot read reporter's report | 0 rows |
| Per-reporter rate limit isolation | PASS |
| Rejected target writes nothing | 0 rows |

Transcripts: `reports/phase_k/evidence/two_identity_harness.txt` (Phase J baseline re-run) and
`reports/phase_k/evidence/two_identity_harness_phase_k.txt` (Phase K addendum). Harness sources:
`supabase/test/phase_j/phase_j_harness.sql` and `supabase/test/phase_k/phase_k_harness.sql`.

## 9. Verdict

- **039/040:** approved for staging deployment once owner credentials exist; no modification
  required. Production deployment still requires explicit owner approval.
- **041/042:** reviewed and locally verified forward fixes. They are **not** covered by the
  existing production approval and must be approved separately before any deployment.
- Every deployment must re-confirm the checksums in §1 and be followed by the post-deploy probes
  in `PRODUCTION_POST_DEPLOYMENT_VERIFICATION.md`.
