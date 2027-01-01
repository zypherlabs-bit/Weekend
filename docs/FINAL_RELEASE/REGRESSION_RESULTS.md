# Weekend — Regression Results (Disposable PostGIS Verification)

**Date:** 2027-01-01

## SQL real-schema harness (disposable Docker PostGIS)

**Result: PASS — 307/307 checks (0 failed).**

Covers RLS (79), SEC-01 coordinate privacy (45), F-022 reporting (21), V-05/V-06
(33), discovery safety (23), blocks (22), unmatch (6), deletion (27), hardening
(7), 048 remediation (9), M052 (5), and staged migrations M053 (7), M054 (5),
M055 (5). See `MIGRATION_REPLAY_REPORT.md`.

## Flutter

| Command | Result |
|---|---|
| `flutter analyze` | **PASS** — 0 issues (82.5s) |

## Python (`tests/python/`)

| Command | Result |
|---|---|
| `python -m pytest -q` | **327 passed, 26 skipped, 2 failed** (8:56) |

Failed (environment/authorization, not code):
1. `test_release_apk_built` — release APK not present at the standard build path
   (artifacts live under `play_store_submission/`).
2. `test_latest_github_release_has_assets` — GitHub release asset check.

Skipped (26): device-dependent tests.

## Deno (Edge Functions)

| Command | Result |
|---|---|
| `deno test --allow-read supabase/functions/_shared/recovery_crypto_test.ts` | **7 passed, 0 failed** |

## Dependency / secret scanning (unchanged from prior runs)

- OSV-scanner (`pubspec.lock`, `admin/package-lock.json`): 0 issues.
- `npm audit`: 0 vulnerabilities.
- Secret scan (tracked source): 0 real hits.

## Location & matching (from the SQL harness)

- Coordinate privacy (SEC-01): 45/45 PASS (raw lat/lon not exposed).
- Discovery exclusions (blocked/deleted/banned/inactive): 23/23 PASS.
- Blocking/unmatch lifecycle: 28/28 PASS.
- 053 mutual age/gender compatibility: 7/7 PASS (including no-match for an
  age-incompatible mutual like).
- 054 coordinate range + jump detection: 5/5 PASS.
- 055 spatial index + `ST_DWithin` distance filter: 5/5 PASS (near pair within
  radius, ~850 km pair excluded).

## NOT TESTED

- Comprehensive distance boundary matrix (0 m, 1 m, 100 m, 1 km, 5 km, 50 km,
  500 km, international, dateline, polar) — only 50 km/near/far cases were
  exercised in M055; full matrix not automated here.
- Live HTTP/PostgREST REST probes — the disposable harness ran SQL-level
  assertions; PostgREST HTTP probes were not re-run against the Docker DB.
- Physical-device FCM delivery — NOT TESTED (no device requirement met here).
