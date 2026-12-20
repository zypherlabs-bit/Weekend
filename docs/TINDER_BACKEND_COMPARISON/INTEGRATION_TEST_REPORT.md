# Integration Test Report

**Date:** 2026-12-20
**Reality check:** Weekend has extensive **local, disposable** verification (migration replay + PostgREST RLS probes + SQL suites) that is fully reproducible and green. **Live** integration (staging Supabase, physical devices, FCM) is **BLOCKED** — no isolated staging credentials or devices exist in this environment, and production-safety constraints forbid touching live infrastructure.

---

## 1. What was executed (local, reproducible)

Command:
```
pwsh -NoProfile -ExecutionPolicy Bypass -File supabase/test/local/run_local_real_schema.ps1
```
Result: **LOCAL REAL-SCHEMA SUITE: PASS — 284/284 checks, 0 failed.**

The harness rebuilds a disposable PostgreSQL 17 + PostGIS database, replays the **real** migration chain 001–048 (twice, proving idempotency), seeds 12 identities, drives PostgREST over HTTP to exercise RLS/column grants exactly as a client would, then runs the SQL assertion suites.

### User journeys covered (local SQL/PostgREST)

| Journey | Coverage | Result |
|---|---|---|
| **1. Registration** → profile/settings/preferences auto-created by `handle_new_user` | fixture + RLS | PASS |
| **2. Discovery** → location → `get_nearby_profiles` filters (blocked/deleted/banned/inactive/snooze/incognito/adult) | `40_discovery_safety.sql`, `48` | PASS |
| **3. Matching** → A likes B → B likes A → match + conversation + members | fixture + `048` mutual-like | PASS |
| **4. Messaging** → send → recipient notification → read state | `30_rls.sql`, `notify_on_message` | PASS (schema; realtime not exercised locally) |
| **5. Blocking** → unwind match/conversation/likes/passes; unblock; report blocked target | `50_safety_blocks.sql` | PASS |
| **6. Reporting** → `submit_report` target eligibility + rate limit | `20_security.sql` (F-022) | PASS |
| **7. Account deletion** → `delete_user_account` + `auth.users` cascade | `60_account_deletion.sql` | PASS (SQL; HTTP edge-fn path BLOCKED) |
| **8. Security** → cross-account coordinates/photos/messages/matches, admin ops | `20/25/30/40`, PostgREST probes | PASS |

### Flutter integration status

- `flutter analyze` clean; **552 passed / 36 skipped (staging-only) / 0 failed** (code-level, per prior authoritative run).
- `test/database_contract_test.dart` statically asserts the Dart↔SQL RPC column contract (anti-drift).
- Backend error/empty/timeout handling is exercised by `live_wiring_test.dart` (repos throw, never fabricate) and screen-level tests.

## 2. What is NOT executed (and why)

| Item | Status | Blocker |
|---|---|---|
| Live staging auth/RLS/realtime/storage/edge/deletion | **BLOCKED** | no isolated staging project/credentials (EXT-01) |
| Physical-device verification (passkeys/biometrics/push/performance) | **BLOCKED** | no devices (EXT-02) |
| FCM push end-to-end | **BLOCKED** | no Firebase project |
| Account deletion over HTTP (edge fn + GoTrue + Storage) | **BLOCKED** | no disposable staging account |
| Backup/restore, production migration history | **BLOCKED** | no production access (EXT-03/05) |

The staging harness (`supabase/test/staging/`) and Flutter `test/integration/` suites exist and are fail-closed guarded (refuse production), but have never been run against a live project.

## 3. Verification status classification

- **Implemented locally:** all of migration 048 + harness.
- **Verified in isolated environment:** yes (disposable PG 17.11 + PostGIS 3.7 + PostgREST).
- **Deployment ready:** code-level; pending owner authorization.
- **Deployed:** no.
- **Verified live:** no.

## 4. Commands and results (exact)

```
pwsh -File supabase/test/local/run_local_real_schema.ps1
  ...
  LOCAL REAL-SCHEMA SUITE: PASS
  Evidence: reports/phase_k/evidence/local_real_schema_suite.txt

node --test supabase/test/staging/guard.test.mjs   # NOT RUN (no staging env)
python -m pytest                                   # NOT RUN this pass (see prior: 328/26/1, EXT-08)
flutter test                                       # NOT RUN this pass (prior: 552/36/0)
```
