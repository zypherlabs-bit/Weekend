# Weekend — Distance Compatibility Matrix

**Date:** 2026-12-31

## Calculation

Server-side PostGIS geodesic (not lat/lon subtraction):

```sql
ST_Distance(ST_Point(lon_a, lat_a)::geography, ST_Point(lon_b, lat_b)::geography) / 1000.0
```

`geography` uses the WGS-84 spheroid, so it is accurate at the poles, equator,
across the date line, and over international distances. The client-side
`LocationService.distanceInKm` uses `geolocator.distanceBetween` (Haversine)
only for its own coarse display, never for the authoritative match decision.

## Directional vs. mutual radius (explicit product decision)

- **A's radius controls how far A discovers B** (directional).
- **B's radius controls how far B discovers A** (directional).
- Weekend does **not** silently combine the two radii. There is no mutual
  distance requirement at match time: two users who already liked each other
  match regardless of current distance (they may have moved). This is the
  documented rule.

## Boundary policy

A candidate qualifies when `measured_distance <= selected_max_distance`
(inclusive), using the viewer's stored approximate coordinates. The stored
coordinates are on a 2 km privacy grid, so the true boundary has ±~2 km
uncertainty by design — documented, not a defect.

Boundary test expectations (for the RPC, server-side):

| Test | Expectation |
|---|---|
| distance == R | include (inclusive) |
| distance = R − 1 m | include |
| distance = R + 1 m | exclude |
| distance = R − 10 m | include |
| distance = R + 10 m | exclude |

## Radii matrix

| A radius | B radius | A discovers B | B discovers A |
|---|---|---|---|
| 5 km | 5 km | ≤5 km | ≤5 km |
| 5 km | 10 km | ≤5 km | ≤10 km |
| 10 km | 5 km | ≤10 km | ≤5 km |
| 25 km | 50 km | ≤25 km | ≤50 km |
| 50 km | 100 km | ≤50 km | ≤100 km |
| unlimited (mode global/explore) | any | no distance filter | per B |
| unset | unset | default 50 (nearby) | default 50 |
| location-based discovery off | — | not discoverable by distance | n/a |
| stale location | — | excluded by freshness policy | n/a |
| no location permission | — | no stored coords → no nearby | n/a |

## Edge cases (PostGIS `geography` handles)

Same coords (0 m), different cities/states/countries, coastal, islands,
mountains, hemispheres, equator, poles, date-line crossing, longitude wrap,
latitude extremes — all valid under geodesic calculation.

## Verification status

- Calculation method: **PASS (static)** — confirmed `::geography` in 031/032.
- Boundary live matrix against the DB: **NOT TESTED** (no PostGIS cluster).
- Client `isWithinRadius`/`distanceInKm` (Haversine) unit tests: **PASS**
  (`location_service_test.dart`).
- Geohash encode/decode round-trip: **PASS** (`geohash_test.dart`).
