# Weekend — Property-Based Test Results (Invariants)

**Date:** 2026-12-31

## Approach

No generative property-based harness (e.g. Dart `glados`, `quickcheck`) is
present in the repository. The 17 mandatory invariants were therefore assessed
by **static inspection of the authoritative SQL/Dart** plus the existing unit
suite, not by property-based generation. This is reported honestly as
**NOT TESTED (property-based)**; the static assessment is in
`PERMUTATION_TEST_RESULTS.md`.

## Invariant → enforcement location

| Invariant | Enforcement (source) |
|---|---|
| Never match self | `record_like` `p_target_id = v_me` reject; `get_nearby_profiles` `p.id <> p_user_id` |
| One-sided like never matches | `check_mutual_like` requires reciprocal like |
| Mutual like ≤ one match | `matches` `unique(user_a_id,user_b_id)` |
| Duplicate requests ≤ one record | `likes` `unique(liker_id,liked_id)` + `ON CONFLICT` |
| Blocked pair cannot match | symmetric block guard in `record_like` |
| Banned/deleted cannot discover/match | `caller_account_blocked` + `auth_user_state` (042/047/048) |
| Age compatibility mutual | **NOT ENFORCED** → 053 |
| Gender compatibility per rules | discovery directional ENFORCED; mutual → 053 |
| Radius accurate | `ST_Distance(::geography)` geodesic |
| Stale location policy | **NOT IMPLEMENTED** (G2) |
| Server is authority | RPC + SECURITY DEFINER |
| Exact coords never exposed | 2 km grid + revoked column grants (046) |
| Pagination no omission | keyset absent (G4) |
| Match transactionally consistent | trigger in same txn + unique constraints |
| Concurrent reciprocal like no lost/dup | `pg_advisory_xact_lock` (048) |
| Preference change takes effect | discovery recomputes; (re)match re-gate (053) |
| RLS prevents cross-account access | static confirm (002/036/038/046) |

## Verification status

**NOT TESTED (generative).** 15 of 17 invariants statically confirmed; two
(mutual age, mutual gender) are the D1 defect, fixed in 053 but not applied.
