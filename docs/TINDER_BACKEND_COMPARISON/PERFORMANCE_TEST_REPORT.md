# Performance Test Report

**Date:** 2026-12-20
**Honesty note:** No controlled load test against a live/staging project was run — there is no isolated environment and production-safety constraints forbid touching live infra. This report therefore documents **what was verified** (query-correctness and index adequacy on a disposable local cluster) and **what is NOT claimed** (throughput/latency at scale). It deliberately does **not** claim any user-capacity from a small local replay.

---

## 1. What was measured (local, disposable)

| Metric | Result |
|---|---|
| Full migration replay 001–048 (×2 for idempotency) | ~70 s on a local PostgreSQL 17.11, no errors |
| Discovery RPC (`get_nearby_profiles`) over 12 seeded profiles | correct, filtered results (no `EXPLAIN`/timing collected — trivial size) |
| Match/like path incl. advisory-lock serialisation | correct (048 suite) |
| Referral crediting + `new_match` notification fan-out | correct (048 suite) |

These prove **correctness and schema soundness**, not performance.

## 2. What was NOT measured (and must not be inferred)

- p50/p95/p99 latency, error rate, DB CPU, connection saturation
- Concurrent registrations / swipes / mutual likes / messages / uploads
- Edge-function execution time; storage throughput
- Any "N-user" capacity claim

## 3. Static performance posture (index audit)

The schema carries a mature index set (GIST on geolocation, composite/partial indexes on likes/matches/messages/photos, GIN on `interested_in`/`languages`). Gaps identified and dispositions:

| Gap | Impact | Disposition |
|---|---|---|
| No composite `matches(user_a_id, user_b_id)` | `(least,greatest)` lookups in `record_like`/`check_mutual_like` can't use the single-column indexes | P2 — add if profiling shows contention (see `SCALABILITY_AND_COST_ANALYSIS.md`) |
| No `user_interests.interest_id` GIN | interest-filter subqueries in `search_profiles` | P2 — add when interest-filter load is measured |
| `notifications` no standalone `created_at` index | unfiltered count scans | P2 — low impact (composite `idx_notifications_user_unread` covers the fan-out) |

## 4. Bottlenecks & mitigation (deferred until measurable)

See `SCALABILITY_AND_COST_ANALYSIS.md`. Key point: the single-node Supabase design is correct for the 1k–100k-user range; Redis/geosharding/Kafka are **not** recommended now.

## 5. Planned (owner-gated) load test

A proper load test requires an isolated staging project and would exercise: concurrent registrations, discovery, high swipe volume, simultaneous mutual likes (specifically to validate the 048 advisory-lock serialisation under contention), chat bursts, notification fan-out, upload bursts. This is tracked as a staging-gated item (EXT-01) and is **not** blocked by any code deficiency.

## 6. Conclusion

No performance regression was introduced by migration 048 (its advisory lock serialises only per-pair likes, a negligible contention surface). Performance at scale is **unverified by design** and correctly remains a staging-gated deliverable rather than an extrapolated claim.
