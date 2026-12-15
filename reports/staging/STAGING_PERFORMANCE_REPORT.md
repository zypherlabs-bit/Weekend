# Staging performance report

**Status: BLOCKED — NO MEASUREMENTS TAKEN.**
**Date:** 2026-12-14

No staging Supabase project is available, so no live latency, throughput or
resource measurement was performed. Production was not used for load testing.

## Measured results

None. There are no staging measurements to report, and none are estimated as
if they were measured.

## Prepared measurement plan (to run against staging only)

| Area | Method | Target signal |
|---|---|---|
| Authentication | timed sign-in/refresh loop | p50/p95 latency, error rate |
| Profile retrieval/update | timed REST calls | p50/p95 |
| Photo upload/retrieval | timed storage + signed URL calls | p50/p95, failure rate |
| Nearby discovery | timed `get_nearby_profiles` with varying radius/limit | p50/p95, query plan `EXPLAIN (ANALYZE, BUFFERS)` |
| Matching | like/match RPC loop | p50/p95, lock contention |
| Message delivery | send/read loop | p50/p95 |
| Realtime reconnect | forced disconnect/reconnect | reconnect time, duplicate/missed events |
| Database | `pg_stat_activity`, `pg_stat_statements`, slow query log | connection saturation, top queries |
| Edge Functions | timed invocations | p50/p95, cold starts |

## Known local-only observations

The local suite (`reports/release_v2.10/local_real_schema_suite_045.txt`) runs
the full chain and 255 SQL checks on a disposable PostgreSQL 17 database. That
proves correctness, not capacity; it is not a performance measurement.

## Blockers and open risks to measure

- Staging project/credentials missing (owner).
- Physical Android devices absent; emulator only.
- Candidate indexes and PostGIS query plans still need `EXPLAIN ANALYZE` on
  realistic staging data.
