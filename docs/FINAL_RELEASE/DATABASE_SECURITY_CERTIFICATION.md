# Weekend — Database Security Certification

**Execution date:** 2026-12-27  
**Branch:** `remediation/backend-verification-account-deletion`  
**HEAD:** `291039d7b9104090390964f4c4cb84935903eac6`  
**Target:** owner-confirmed Supabase project `ocypgybqfushqfzisnvs` (read-only verification only)

## Status: PARTIAL — READ-ONLY VERIFIED; FULL REPLAY BLOCKED

| Check | Status | Evidence / notes |
|---|---|---|
| Database connectivity | PASS | `GET /rest/v1/profiles`, `user_settings`, `preferences` (own id, Bearer JWT) → 200 |
| Required schema present | PASS | `profiles`, `user_settings`, `preferences` tables accessible via PostgREST |
| RLS read boundary | PASS | Own rows readable; nonexistent-id probe → 200 `[]` (no cross-user data returned) |
| Migration history 001–052 | NOT TESTED | Requires Docker + Postgres+PostGIS (BLK-03). Historical baseline (275/275 RLS, 16 PostgREST probes) not re-executed. |
| Migration 029 spatial_ref_sys | NOT TESTED | Same Docker dependency. |
| RLS policies (full 275-check suite) | BLOCKED | Requires disposable PostgreSQL 17 + PostGIS (BLK-03). |
| SECURITY DEFINER functions + pinned search paths | NOT TESTED | Requires live DB access + service-role probes (BLK-02/BLK-03). |
| Storage bucket config & access restrictions | NOT TESTED | Requires service-role key (BLK-02). |
| Realtime subscriptions | NOT TESTED | Requires live client/device testing (BLK-09). |
| Database constraints & indexes | PARTIAL | CHECK constraint behavior not re-executed against live DB (historical e2e covered H1/H2). |
| Authorization boundaries (IDOR) | PARTIAL | Read-only RLS negative probe passed; write/IDOR negative tests require service-role/test accounts (BLK-02). |

## Certification statement

Read-only database connectivity, schema presence, and RLS read-boundary were verified against the live project. A complete database security certification (full migration replay, 275-check RLS suite, PostgREST probes, SECURITY DEFINER function audit, storage/realtime/authorization-boundary testing) is BLOCKED on BLK-02 (service-role key) and BLK-03 (Docker). This document does NOT certify the database fully secure.

No production migrations were run and no production data was modified.
