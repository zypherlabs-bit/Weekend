# Weekend — Performance Report (Geospatial)

**Date:** 2026-12-31

## What was measured

Nothing was measured at runtime: the disposable PostgreSQL 17 + PostGIS cluster
cannot run in this environment (backend process crashes with `0xC0000142` DLL
init failure; see `UNRESOLVED_ISSUES.md`). No load test was executed, and no
synthetic-user performance numbers are fabricated.

## Static analysis of the hot path

`get_nearby_profiles`:

1. Reads the viewer's approximate coordinates.
2. Scans `profiles` with the eligibility WHERE clause (no spatial index).
3. Computes `ST_Distance(...::geography)` **per candidate row** for the
   `distance_km` output and ordering.
4. Orders and paginates with `LIMIT/OFFSET`.

**Implication:** with no GiST spatial index and no `ST_DWithin` bounding
pre-filter, candidate-distance computation is O(N) per request over the full
eligible profile set. This is acceptable only at small N (hundreds/thousands of
active profiles in a bounded radius). At larger scale it will degrade.

## Recommended remediation (documented, not applied)

- Add a `geography(Point,4326)` (or `geometry` + SRID) location column on
  `profiles`, or reuse the existing `user_location_buckets` geohash with a
  prefix-range pre-filter.
- `ST_DWithin(location, viewer_geo, max_radius_km*1000)` before `ST_Distance`.
- GiST index on the geography column.
- Replace `OFFSET` pagination with keyset (cursor) pagination to avoid deep-
  offset scans and silent omissions.

## Expected test matrix (to be run once a cluster is available)

| Synthetic users | Measure | Target |
|---|---|---|
| 100 / 1,000 / 10,000 | query latency, rows examined, index usage | indexed bounding search |
| 100,000 / 1,000,000 | load-test (non-production cluster only) | bounded latency, no full scan |

## Verification status

- Runtime performance: **NOT TESTED**.
- Spatial index presence: **ABSENT** (static).
