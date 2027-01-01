# Weekend — Location & Matching: Unresolved Issues

**Date:** 2026-12-31
**Verification update:** 2027-01-01 (disposable Docker PostGIS 17.12 / PostGIS 3.7.0)

## Status update (2027-01-01) — replay verified on disposable Docker PostGIS

The full migration chain (001–052 + 053/054/055) was replayed cleanly from a
clean database **three times**; the SQL real-schema harness reports
**307/307 checks PASS** (`LOCAL REAL-SCHEMA SUITE: PASS`). Consequential status:

- **D1, D2 — FIXED + VERIFIED** (migration 053). One defect in 053 was found and
  fixed during replay: `ages_compatible()` read `preferred_age_min/max` from
  `profiles` instead of `user_settings`; corrected and re-verified (7/7 M053).
- **D3 — FIXED + VERIFIED** (migration 055 adds the `ST_DWithin` distance filter;
  ~850 km candidate excluded from a 50 km deck, 5/5 M055).
- **G1 (coordinate integrity) — FIXED + VERIFIED** (migration 054: range CHECKs +
  jump detection, 5/5 M054).
- **G2 (freshness) — PARTIALLY FIXED** (migration 054 adds `location_updated_at`
  + `location_is_fresh` helper); the discovery WHERE-clause integration of the
  freshness ceiling is still a pending owner decision (window value).
- **G3 (spatial index) — FIXED + VERIFIED** (migration 055: GiST index +
  `ST_DWithin` pre-filter).

These migrations remain **NOT DEPLOYED** to production Supabase; deployment
requires separate owner authorization. The environment blocker `0xC0000142`
is bypassed by running PostgreSQL under Docker/WSL2 (Linux), not the Windows
binary.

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

### D3 — Nearby distance filter missing (HIGH for "nearby" correctness)

- **Where:** `get_nearby_profiles` (042/048) computes `distance_km` for
  `ORDER BY` but never applies a `WHERE distance <= p_max_distance_km` filter;
  `p_max_distance_km` appears only in the signature. The server returned every
  eligible profile ordered by distance, relying on the client to truncate —
  violating the server-authoritative eligibility requirement.
- **Status:** **Fix written** — `supabase/migrations/055_spatial_index_and_distance_filter.sql`
  adds an indexed `ST_DWithin` distance filter (convention: `>= 1000` = unbounded).
  **NOT APPLIED / NOT TESTED.**

## B. Gaps (fix written, not applied)

### G1 — No server-side coordinate validation / jump detection / update rate-limit (MEDIUM)

The server trusted the client's self-reported approximate coordinate.
**Fix written** in `054_coordinate_integrity_and_freshness.sql`: range CHECK
constraints (rejects non-finite), `location_updated_at`, and a BEFORE UPDATE
trigger rejecting impossible jumps (>1000 km within 1 hour).

### G2 — No location-freshness policy for discovery (MEDIUM)

A stale coordinate was treated as current. **Fix written** in 054:
`location_updated_at` + `location_is_fresh(uuid, max_age)` helper. The discovery
WHERE-clause application of the freshness ceiling is deferred to a follow-up
(requires a product decision on the default window; helper default 30 days).

### G3 — No spatial index / `ST_DWithin` bounding pre-filter (MEDIUM perf)

`get_nearby_profiles` computed `ST_Distance` per candidate row. **Fix written**
in 055: trigger-maintained `profiles.location geography(Point,4326)` + GiST
index + `ST_DWithin` pre-filter (which also fixes D3).

### G4 — OFFSET pagination instead of keyset (LOW-MEDIUM)

`LIMIT/OFFSET` can reorder/skip under concurrent inserts; keyset cursors are
not used. **Not yet addressed.**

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
   would be age-incompatible with anyone over 65 under the mutual rule.
   **Recommended:** unset age preference must not silently mean unrestricted;
   require an explicit valid range or a documented product default (e.g. 18–120).
   Existing accounts with unset values keep their current stored value until the
   owner defines the behaviour — do not silently change them.
1. Approve and schedule applying migrations 053, 054, 055 (and their
   disposable replay on a runnable PostGIS cluster).
2. **Location freshness window (recommended 15 minutes** for normal nearby
   discovery, with stale locations excluded or clearly handled). Must
   distinguish a stale fix from a denied permission and tolerate temporary GPS
   loss.
3. **Server-side rate limits** per user and per IP, stricter on authentication,
   likes, messages and uploads (in addition to the jump detection in 054).
4. Provide a runnable PostGIS cluster (see `POSTGRES_ENVIRONMENT_RECOVERY.md` —
   requires an admin-applied Windows Defender exclusion, or a Docker/remote
   PostGIS host) to unblock runtime tests.
