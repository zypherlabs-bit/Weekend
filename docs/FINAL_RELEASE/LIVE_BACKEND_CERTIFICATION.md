# Weekend — Live Backend Certification

**Execution date:** 2026-12-27  
**Target Supabase project:** `ocypgybqfushqfzisnvs` (`https://ocypgybqfushqfzisnvs.supabase.co`) — owner-confirmed as the intended live project  
**Anon key:** present, non-placeholder (key_len 208) — value not disclosed  
**Mode:** read-only verification only; no production data modified, no migrations replayed, no Edge Functions deployed

## Result: LIVE BACKEND CONNECTIVITY + AUTH + DB READ — PASS (read-only)

| Check | Result | Evidence |
|---|---|---|
| SUPABASE_URL format / project ref | PASS | `ocypgybqfushqfzisnvs.supabase.co`; not placeholder/loopback |
| SUPABASE_ANON_KEY valid | PASS | Accepted by Supabase endpoints |
| Supabase project reachable | PASS | `GET /auth/v1/settings` → HTTP 200 |
| Auth login (synthetic probe account) | PASS | `POST /auth/v1/token?grant_type=password` → 200; access_token + user id issued |
| Database connectivity | PASS | `GET /rest/v1/profiles`, `user_settings`, `preferences` (own id, Bearer JWT) → 200 |
| RLS read boundary | PASS | Own rows readable; nonexistent-id probe → 200 `[]` (no cross-user read) |

## Not executed (requires owner input / would mutate production)

- Full database security/RLS replay (275 checks) — requires Docker + Postgres+PostGIS (BLK-03, BLOCKED); historical baseline reported 275/275 PASS but was not re-executed in this session.
- PostgREST authorization probes (16) — requires the disposable DB harness (BLK-03).
- Edge Function status / env vars / CORS — requires service-role key for privileged probes (BLK-02, not provided) and deployment checks.
- Storage bucket config and write tests — requires service-role key (BLK-02).
- Realtime subscriptions — live client testing requires physical devices (BLK-09).
- Account deletion — requires `auth.admin.deleteUser` via service-role key (BLK-02).
- `scripts/live_supabase_e2e.py` — MUTATES live production (owner-level SQL, deletes, storage writes); fenced behind `WEEKEND_ALLOW_PROD_E2E=1` + typed flag; NOT run.

## Certification statement

The confirmed Supabase project `ocypgybqfushqfzisnvs` is reachable, the public anon key is valid, authentication issues real sessions, and the database read path enforces RLS for the authenticated synthetic probe account. These are read-only checks; they do not constitute a full production security or authorization certification. Remaining live verification (deployment status, storage, realtime, deletion, full RLS replay) is blocked on BLK-02/BLK-03/BLK-09.
