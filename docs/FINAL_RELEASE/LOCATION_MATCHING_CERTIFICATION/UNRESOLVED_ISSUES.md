# Weekend — Location & Matching: Unresolved Issues

**Date:** 2026-12-31

## A. Defects (code-level, fix written)

### D1 — Mutual age/gender compatibility not enforced at match time (HIGH for spec compliance)

- **Where:** `check_mutual_like` (048) creates a match on a mutual like without
  verifying `AgeCompatible(A,B)` or `GenderCompatible(A,B)`.
- **Impact:** A can match B even when A's age is outside B's `preferred_age_min/max`
  or A's gender is not in B's `interested_in`.
- **Status:** **Fix written** — `supabase/migrations/053_mutual_compatibility_enforcement.sql`
  (adds `ages_compatible`, `genders_compatible`, gates new-match creation).
  **NOT APPLIED / NOT TESTED** (no cluster). Requires owner-authorized migration
  apply + disposable replay before it can be marked VERIFIED.

### D2 — Stored `preferred_age_min/max` + `interested_in` are bypassed (MEDIUM)

- **Where:** the matching engine never reads these stored columns; only the
  `search_profiles` RPC uses `interested_in` (as a client-supplied parameter).
- **Impact:** the authoritative "who I want" data is not the authority for
  matching.
- **Status:** same as D1 — addressed by 053, not applied.

## B. Gaps (not implemented; product decision required)

### G1 — No server-side coordinate validation / jump detection / update rate-limit (MEDIUM)

The server trusts the client's self-reported approximate coordinate without
validating range/finite-ness, detecting impossible jumps, or rate-limiting
`updateLocation`. Privacy is preserved (grid), but integrity is not.

### G2 — No location-freshness policy for discovery (MEDIUM)

A coordinate hours/days old is still treated as current for nearby discovery
unless the caller passes `p_last_active_hours`. There is no enforced "stale
location" ceiling.

### G3 — No spatial index / `ST_DWithin` bounding pre-filter (MEDIUM perf)

`get_nearby_profiles` computes `ST_Distance` per candidate row with no GiST
spatial index or indexed bounding search. O(N) distance over the full eligible
set.

### G4 — OFFSET pagination instead of keyset (LOW-MEDIUM)

`LIMIT/OFFSET` can reorder/skip under concurrent inserts; keyset cursors are
not used.

### G5 — NULL `interested_in` semantics undefined on legacy rows (LOW)

Column is `NOT NULL default '{}'`, but a partially-written legacy row could be
NULL; 053 treats NULL as "not compatible" (conservative), documented.

## C. Environment blockers (not code)

- Disposable PostgreSQL 17 + PostGIS cluster cannot run: backend process
  crashes with `0xC0000142` (DLL init failure, antivirus/DEP interference),
  reproduced with a fresh cluster. PostGIS 3.7.0 binaries ARE present in the
  disposable toolchain. This blocks all runtime SQL replay, RLS, permutation
  and performance tests.
- `spatial_ref_sys` vendor-owned table exposure (EXT-04) — separate from this
  engine but intersects the spatial schema; vendor action pending.

## D. Owner decisions required

0. **Age-default semantics (before applying 053):** the schema default
   `preferred_age_max = 65` means a user who never edited their age preference
   would be age-incompatible with anyone over 65 under the mutual rule. If the
   product intends "unset = any adult (18+)", change the schema default to 120
   (separate owner-approved migration) before/with 053.
1. Approve and schedule applying migration 053 (and its disposable replay).
2. Decide the product rules for G1/G2 (coordinate trust, staleness ceiling).
3. Decide whether to add the spatial index + `ST_DWithin` pre-filter (G3).
4. Provide a runnable PostGIS cluster (or approve disabling the interfering
   security software scoped to the disposable cluster) to unblock runtime tests.
