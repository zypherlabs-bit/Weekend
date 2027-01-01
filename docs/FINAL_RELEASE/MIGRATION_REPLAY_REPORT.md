# Weekend — Migration Replay Report (Disposable Docker PostGIS)

**Date:** 2027-01-01
**Result:** **PASS** — full migration chain replays cleanly and reproducibly.

## Environment

Disposable Docker `postgis/postgis:17-3.7` (PostgreSQL 17.12, PostGIS 3.7.0),
database `weekend_replay`, host loopback port 5433. Supabase-compatible
bootstrap (`00_bootstrap.sql`) + replay-compat (`01_replay_compat.sql`) applied
before the real migrations, exactly as the repository's
`run_local_real_schema.ps1` harness does.

## Migration inventory

- 54 migrations present in `supabase/migrations/` (`001`–`055`).
- `029` is intentionally **absent** — it is the held
  `migrations-held/029_enable_rls_spatial_ref_sys.sql` (vendor action), skipped
  in the disposable replay as in production.
- Order follows the harness: `00_bootstrap` → `001`–`005` → `01_replay_compat`
  → `006` → `007`–`038` → fixture/probes → `039`–`048` → security suites →
  `049`–`052` → `053`/`054`/`055` → `75` verification → `90_summary`.

## Replay result

- **All 56 files applied cleanly (exit 0):** 54 migrations + 2 harness files.
- The staged migrations **053, 054, 055 each applied with exit 0**.

## Verification result (SQL harness)

`90_summary.sql` final line: **`LOCAL REAL-SCHEMA SUITE: PASS`**.

| Section | checks | passed | failed |
|---|---|---|---|
| 048 | 9 | 9 | 0 |
| AFTER-040 | 3 | 3 | 0 |
| BLOCKS | 22 | 22 | 0 |
| DELETION | 27 | 27 | 0 |
| DISCOVERY | 23 | 23 | 0 |
| F-022 | 21 | 21 | 0 |
| HARDEN | 7 | 7 | 0 |
| M052 | 5 | 5 | 0 |
| M053 | 7 | 7 | 0 |
| M053/054/055 | 1 | 1 | 0 |
| M054 | 5 | 5 | 0 |
| M055 | 5 | 5 | 0 |
| PRE-FIX | 9 | 9 | 0 |
| RLS | 79 | 79 | 0 |
| SEC-01 | 45 | 45 | 0 |
| UNMATCH | 6 | 6 | 0 |
| V-05/V-06 | 33 | 33 | 0 |
| **Total** | **307** | **307** | **0** |

## Defect found and fixed during verification

Migration **053** `ages_compatible()` referenced
`public.profiles.preferred_age_min/max`, but those columns live on
`public.user_settings`. Deferred name resolution let the `CREATE FUNCTION` pass
but it raised `column "preferred_age_min" does not exist` at runtime, aborting
the fixture (A↔B match) and cascading into 8 false failures.

**Fix:** `ages_compatible()` now reads `user_settings.preferred_age_min/max`
(joined by `user_id`), with an explicit 18..120 default for a missing settings
row. Re-verified: full suite 307/307 PASS.

## Reproducibility

The complete chain was replayed from a clean database **three times**
(initial + 2 clean re-runs), all passing. The final run's transcript is at
`C:\Users\Admin\AppData\Local\Temp\kilo\replay_transcript.txt` (disposable).

## Status of staged migrations

| Migration | WRITTEN | REPLAYED | VERIFIED | DEPLOYED |
|---|---|---|---|---|
| 053 mutual compatibility | ✅ | ✅ | ✅ | ❌ |
| 054 coordinate integrity/freshness | ✅ | ✅ | ✅ | ❌ |
| 055 spatial index + distance filter | ✅ | ✅ | ✅ | ❌ |

**DEPLOYED = ❌** — none were applied to production Supabase. Deployment
requires separate owner authorization.
