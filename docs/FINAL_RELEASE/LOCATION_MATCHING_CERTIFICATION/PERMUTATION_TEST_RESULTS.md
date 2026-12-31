# Weekend — Permutation & Property-Based Test Results

**Date:** 2026-12-31

## Scope of what was actually run

| Suite | Result |
|---|---|
| `flutter test` (location/discovery/matching subset) | **PASS — 120 tests** across `geohash_test`, `location_service_test`, `discovery_repository_test`, `gender_preference_test`, `discovery_preferences_test`, `likes_test`, `filter_logic_test`, `search_filters_test`, `interactions_contract_test` |
| `flutter analyze` | **PASS — 0 issues** (prior certification, unchanged) |

These cover: geohash encode/decode round-trip, distance formatting and radius
checks, discovery-row mapping (privacy-safe fields, NULL-age honesty),
gender-preference filtering, preference normalization (age clamp/order, empty
lifestyle drop), search-filter RPC serialization, and interactions contract
(LikeOutcome, received-likes, report categories).

## What was NOT run (honest)

- **Exhaustive ordered-pair gender/age/distance permutation matrices against
  the live database** — require a running PostgreSQL + PostGIS cluster
  (blocked). The matrices in the accompanying docs are predicate-level and
  statically derived from the SQL, not runtime-verified.
- **Property-based invariant tests** — no property-based harness (e.g. `glados`
  / `quickcheck`) is present; invariants were checked by inspection + the
  unit suite above, not by generative testing.
- **Concurrency tests** (reciprocal likes, block races) — not run; the advisory
  lock and unique constraints are statically confirmed (048) but not
  exercised under load.

## Mandatory invariants — static assessment

| # | Invariant | Assessment |
|---|---|---|
| 1 | never match self | ENFORCED (`p_target_id = v_me` reject; `p.id <> p_user_id`) |
| 2 | one-sided like never matches | ENFORCED (`check_mutual_like` requires reciprocal) |
| 3 | mutual like ≤ one match | ENFORCED (`matches` unique) |
| 4 | duplicate requests ≤ one record | ENFORCED (`likes` unique + ON CONFLICT) |
| 5 | blocked pair cannot match | ENFORCED (block guard) |
| 6 | banned/deleted cannot discover/match | ENFORCED (042/047/048) |
| 7 | age compatibility mutual | **NOT ENFORCED before 053** (defect) |
| 8 | gender compatibility follows rules | discovery directional ENFORCED; mutual **NOT ENFORCED** (defect) |
| 9 | radius accurate | ENFORCED (geodesic) |
| 10 | stale location policy | **NOT IMPLEMENTED** (gap) |
| 11 | server is authority | ENFORCED (RPC + SECURITY DEFINER) |
| 12 | exact coords never exposed | ENFORCED (approximate grid + revoked grants) |
| 13 | pagination no silent omission | keyset pagination **absent** (OFFSET used; gap) |
| 14 | match transactionally consistent | ENFORCED (trigger in same txn + unique) |
| 15 | concurrent reciprocal like no lost/dup | ENFORCED (advisory lock 048) |
| 16 | preference change takes effect | discovery recomputes; match re-gate (053) only at (re)match |
| 17 | RLS prevents cross-account access | ENFORCED (static) |

## Verification status

Runtime exhaustive/permutation/property testing: **NOT TESTED** (environment
blocker). Static invariant assessment: **DONE** with two real defects
(invariants 7 & 8) fixed in migration 053 but not yet applied.
