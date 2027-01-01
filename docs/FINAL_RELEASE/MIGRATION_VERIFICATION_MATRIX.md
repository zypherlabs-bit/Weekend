# Weekend — Migration Verification Matrix

**Date:** 2027-01-01
**Environment:** disposable Docker `postgis/postgis:17-3.7` (PostgreSQL 17.12,
PostGIS 3.7.0), database `weekend_replay`.

Status vocabulary (independent): **WRITTEN** (file exists) → **REPLAYED**
(applied cleanly from a clean baseline) → **VERIFIED** (replay + behavioural
assertions + regression pass) → **DEPLOYED** (applied to production, needs
owner authorization).

## Baseline migrations (001–052)

| Scope | Result |
|---|---|
| 001–038 (+ held 029 skipped) | REPLAYED + VERIFIED (exit 0 each) |
| 039–048 | REPLAYED + VERIFIED (exit 0; security suites pass) |
| 049–052 | REPLAYED + VERIFIED (exit 0; M052 suite passes) |

## Staged migrations

| Migration | Purpose | WRITTEN | REPLAYED | VERIFIED | DEPLOYED |
|---|---|---|---|---|---|
| 053 | mutual age/gender compatibility at match | ✅ | ✅ | ✅ (7/7) | ❌ |
| 054 | coordinate range CHECKs + jump detection + freshness | ✅ | ✅ | ✅ (5/5) | ❌ |
| 055 | `location` geography column + GiST index + `ST_DWithin` filter | ✅ | ✅ | ✅ (5/5) | ❌ |

## Behavioural assertions added (`75_migrations_053_054_055.sql`)

- **M053 (7):** default age/gender ranges compatible; age restriction either
  direction → incompatible; `interested_in` asymmetry → incompatible; an
  age-incompatible mutual like creates **no** match.
- **M054 (5):** latitude >90 / <-90 / longitude >180 rejected by CHECK; a
  >1000 km move within 1 hour rejected (jump detection); small move allowed.
- **M055 (5):** GiST index exists; geography column exists; 50 km deck excludes
  an ~850 km candidate; `ST_DWithin` true for ~50 m and false for ~850 km.

## Defect found and fixed during verification

053 `ages_compatible()` read `preferred_age_min/max` from `profiles` instead of
`user_settings` (deferred resolution hid it at `CREATE FUNCTION`; it raised at
runtime). Fixed to read `user_settings`; full suite re-verified 307/307.

## Conclusion

All three staged migrations are **REPLAYED + VERIFIED** on disposable
infrastructure. None are **DEPLOYED** to production Supabase.
