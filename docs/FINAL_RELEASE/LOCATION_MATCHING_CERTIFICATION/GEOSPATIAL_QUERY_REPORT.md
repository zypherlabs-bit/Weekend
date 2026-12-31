# Weekend — Geospatial Query Report

**Date:** 2026-12-31

## Column / type / SRID

- `profiles.latitude` / `longitude` are `double precision` holding a
  **2 km-grid approximate** WGS-84 coordinate (client self-obfuscation).
- Distance uses `ST_Point(lon,lat)::geography` (SRID 4326, WGS-84 spheroid).
- `user_location_buckets.geohash_7` (precision 7, ~150 m) for crossed-paths.

## Index / plan audit

| Concern | Status |
|---|---|
| Geography vs geometry | geography used for the display distance (correct, geodesic) |
| SRID consistency | 4326 throughout |
| GiST spatial index on coordinates | **NOT PRESENT** — `profiles.latitude/longitude` are raw doubles with no spatial index; `get_nearby_profiles` computes `ST_Distance` per candidate row (no indexed bounding pre-filter) |
| Geohash index | `user_location_buckets` geohash used only for crossed-paths, not for the nearby deck |
| Query plan | full scan of eligible `profiles` filtered post-hoc by `ST_Distance` (see PERFORMANCE_REPORT) |

## Recommendation (documented, not applied)

For a candidate set beyond a few thousand rows, `get_nearby_profiles` should
apply an indexed bounding pre-filter (e.g. a `geography(Point,4326)` column +
`ST_DWithin` with a GiST index, or a geohash-prefix pre-filter) before the
`ST_Distance` ordering. The current implementation is correct but not
index-optimised.

## Vendor-managed objects

`public.spatial_ref_sys` and the PostGIS extension are vendor-owned; not
modified (see EXT-04 / `SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md`).

## Verification status

- Calculation method + approximate-grid privacy: **PASS (static)**.
- Spatial index / `ST_DWithin` pre-filter: **NOT PRESENT** (perf gap).
- Live query plan / latency measurement: **NOT TESTED** (no cluster).
