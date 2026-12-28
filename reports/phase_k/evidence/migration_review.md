# Phase K — Migration Review (039 and 040)

**Date:** 2026-12-13
**Reviewer:** automated Phase K session (local PostgreSQL 17.11 harness)
**Status:** Review PASS. Deployment to staging/production remains **BLOCKED** on owner credentials.

---

## 1. Checksums

```text
1b5e4876c5ecedd40b5a2f74b51ac7f314bcce3b06fb9bed310cb750b4e9a238  039_profile_coordinate_column_grants.sql
b0252c45a5a804d71ab13f4bef6fee8c39824bc8824a380842492af9baf448cb  040_submit_report_target_eligibility.sql
```

Recorded in `reports/phase_k/evidence/migration_039.sha256` and
`reports/phase_k/evidence/migration_040.sha256`. These are the checksums that must be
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
  affects discovery and reporting alike and predates Phase K. Severity: low; consider a follow-up.

## 5. Rollback strategy

| Migration | Rollback | Recommended |
|---|---|---|
| 039 | Restoring the old grant re-opens SEC-01 | **Forward-fix only** |
| 040 | Restoring the 026 body re-breaks reporting | **Forward-fix only** |

Both migrations are additive/corrective and do not alter data. A forward-fix migration is the
approved strategy if either fails verification.

## 6. Local execution evidence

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

## 7. Verdict

**Migrations approved for staging deployment** once owner credentials exist. No modification to
either migration is required. Production deployment still requires explicit owner approval.
