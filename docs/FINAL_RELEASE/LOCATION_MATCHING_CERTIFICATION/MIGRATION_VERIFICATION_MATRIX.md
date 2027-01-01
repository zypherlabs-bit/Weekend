# Weekend — Migration Verification Matrix

**Date:** 2026-12-31
**Status:** all three migrations **WRITTEN**, **not REPLAYED**, **not VERIFIED** —
**BLOCKED** on a runnable disposable PostgreSQL 17 + PostGIS cluster
(`0xC0000142` — see `POSTGRES_ENVIRONMENT_RECOVERY.md`).

Status vocabulary: WRITTEN (file exists) → REPLAYED (applied cleanly from a
clean baseline) → VERIFIED (replay + post-migration assertions + regression
suite pass). Each is independent.

## The three staged migrations

| # | File | Purpose | Objects | Order |
|---|---|---|---|---|
| 053 | `053_mutual_compatibility_enforcement.sql` | Enforce mutual age/gender compatibility at match time (D1/D2) | `ages_compatible(uuid,uuid)`, `genders_compatible(uuid,uuid)`, `check_mutual_like` rewrite | after 052 |
| 054 | `054_coordinate_integrity_and_freshness.sql` | Coordinate range CHECK + jump detection + `location_updated_at` + `location_is_fresh` (G1/G2) | `profiles` CHECK constraints + column, `track_location_update` trigger, `location_is_fresh` | after 053 |
| 055 | `055_spatial_index_and_distance_filter.sql` | Indexed `location` geography column + GiST + `ST_DWithin` distance filter (G3 + D3) | `profiles.location`, `idx_profiles_location_gist`, `track_location_update` rewrite, `get_nearby_profiles` rewrite | after 054 |

Dependencies: all three depend on the baseline schema 001–052 (PostGIS required
for 054/055; PostGIS is present in the disposable toolchain, absent in the
system install).

## Status

| Migration | WRITTEN | REPLAYED | VERIFIED | Note |
|---|---|---|---|---|
| 053 | ✅ | ❌ BLOCKED | ❌ | cannot run a cluster |
| 054 | ✅ | ❌ BLOCKED | ❌ | cannot run a cluster |
| 055 | ✅ | ❌ BLOCKED | ❌ | cannot run a cluster |

## Reproduction commands (to run once a cluster is available)

```powershell
$pg = 'C:\Users\Admin\AppData\Local\Temp\opencode\pgsql17\bin'
$fresh = 'C:\Users\Admin\AppData\Local\Temp\kilo\replay'
& "$pg\initdb.exe" -D $fresh -U postgres --auth=trust --no-locale
& "$pg\pg_ctl.exe" -D $fresh -l "$fresh\log.txt" -o '-p 55433' -w start
& "$pg\psql.exe" -h 127.0.0.1 -p 55433 -U postgres -d postgres `
    -c "CREATE EXTENSION IF NOT EXISTS postgis;"
# Replay migrations 001..052 in order, then:
& "$pg\psql.exe" -h 127.0.0.1 -p 55433 -U postgres -d postgres `
    -f supabase/migrations/053_mutual_compatibility_enforcement.sql
& "$pg\psql.exe" -h 127.0.0.1 -p 55433 -U postgres -d postgres `
    -f supabase/migrations/054_coordinate_integrity_and_freshness.sql
& "$pg\psql.exe" -h 127.0.0.1 -p 55433 -U postgres -d postgres `
    -f supabase/migrations/055_spatial_index_and_distance_filter.sql
```

Each migration must be replayed **twice from a clean baseline** to prove
idempotency and reproducibility before any VERIFIED status is assigned.

## Not verified

The location/matching regression suite (Step 6) and the two-account security
suite (Step 7) remain **NOT TESTED** — they require the migrated schema on a
running cluster. No assertions were weakened; no result is fabricated.
