# Database Security Audit — Weekend (Supabase/PostgreSQL)

**Date:** 2026-12-14 · **Scope:** migrations 001–046 (046 added this pass), `supabase/functions/*`, storage policies, local/staging/production harnesses. Method: static review of every migration + execution of the full chain and 275-check local suite on disposable PostgreSQL 17 + PostGIS (twice: apply + idempotent re-apply), 2026-12-14.

## Final-effective-state highlights

- **RLS:** enabled on every application table (creation or 038 sweep; `profile_requirements` fixed by 044). Deny-by-default tables (`moderation_events`, `crossed_paths_log`, `discovery_surges`, email/rate-limit registries) have no client policies. Sole exception: vendor-owned `public.spatial_ref_sys` (F10/EXT-04).
- **Column least-privilege:** profiles coordinates unselectable (039); UPDATE editable-only (043); INSERT editable-only + own-id (045, V-05); DOB/referral SELECT revoked (046, F7).
- **Photos (V-06 + F1/F8):** private bucket; storage policies `TO authenticated` with owner-state/block predicate `can_view_profile_media` (045); 046 adds path-ownership trigger, partial UNIQUE(`storage_path`), folder==owner storage condition, and a state-aware `profile_photos` SELECT policy.
- **Discovery:** `get_nearby_profiles` (042) and `search_profiles` (046) both enforce active/not-deleted/activated/18+/not-banned/not-blocked/snooze/incognito; `search_profiles` 034 regression (F4) repaired in 046.
- **RPC ownership:** `assert_self` on user-scoped RPCs; SECURITY DEFINER with `search_path` pinned; EXECUTE grants authenticated-only (024/036/038/044/046 sweeps).
- **Caller-state enforcement (F6):** likes/messages INSERT triggers reject deleted/banned callers (046, incl. through definer RPCs since `auth.uid()` reads the JWT); search/city/distance RPCs check the caller. Residual: `get_nearby_profiles` caller check → F6-R (migration 047).
- **Direct-write lockdown (F5):** INSERT revoked from API roles on `likes`, `reports`, `referrals`, `ad_impressions`, `ad_clicks`, `ad_events`; `messages` UPDATE limited to `is_read` + content-immutability trigger; notification content server-assigned; support tickets forced `open`; verification verdict metadata client-forgeries discarded.
- **Storage:** bucket private with MIME/size limits (004/018, re-asserted 045); traversal-segment rejection in policies (045) + DB trigger (046).

## Findings disposition

| ID | Sev | Status |
|---|---|---|
| F1 forged storage_path | High | **Fixed (046 + edge)** — local suite 25_v05_v06 046 checks |
| F4 search_profiles filters | Med-High | **Fixed (046)** — suite 40 checks inactive-F exclusion |
| F5 direct-write bypasses | Medium | **Fixed (046)** — suite 30 checks |
| F6 caller bans | Medium | **Partial** — triggers + search RPCs (046); `get_nearby_profiles` → F6-R/047 |
| F7 profiles SELECT exposure | Medium | **Fixed (046)** — policy + revokes + RPCs; suite 30 checks |
| F8 photo-row visibility | Med-Low | **Fixed (046)** |
| F9 referral-code ownership/determinism | Med-Low | Ownership **fixed**; deterministic codes → F9-R |
| F10 spatial_ref_sys | Low-Med | **Vendor** (EXT-04); held 029 deliberately not applied |
| F11 EXECUTE oracles | Low | **Fixed (046 sweep)** |
| F12 default-ALL grants | Low | **Partial** — sensitive tables scoped; global TRUNCATE/etc sweep → 047 |
| F13 misc integrity | Low | **Fixed** (status/verdict/notification/device-delete); conversations UNIQUE(match_id) intentionally skipped (existing duplicates would fail the index build; client resolves one conversation per match) |
| F15 MFA hash SELECT / free entitlements | Low | SELECT **fixed**; entitlements = product decision (register) |

## Migration 029 / spatial_ref_sys

`public.spatial_ref_sys` is owned by `supabase_admin` in hosted projects; the customer `postgres` role cannot `ENABLE ROW LEVEL SECURITY` (42501) and customer REVOKEs are no-ops. Held migration `supabase/migrations-held/029…` is **not** applied by `db push` and must not be applied as written (enabling RLS could also deny PostGIS reads to definer functions owned by `postgres`). The table holds EPSG reference metadata only (~8.5k rows, zero user data). Path forward is vendor action or written exception: `docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md` (EXT-04). 044/045 record the state with warnings; 046 does not touch it.

## Harnesses

- **Local (CI gate):** `supabase/test/local/run_local_real_schema.ps1` — bootstrap → replay 001–038 → fixture → pre-fix probes → 039–046 → idempotency → SQL suites (20/25/30/40/50/60/90) + PostgREST probes. 275 checks, all passing 2026-12-14 (local SQL replay; REST probes run in CI).
- **Staging:** `supabase/test/staging/` guard + runner + 10 suites (manual, environment-protected). Suites aligned to 046 this pass (matching RPC likes, storage visibility design, edge-function auth expectations). Never yet executed against a live project (EXT-01).
- **Production:** guard + typed-APPLY workflow; no test suite runs in the deploy job (by design — staging evidence is the gate, now requiring a SHA/URL pointer).
- Legacy `rls_test.sql` / `security_advisor_remediation_test.sql` remain unwired historical scripts (undefined helpers) — superseded by the local suite; retained for history, not executed anywhere.

## Residuals

F6-R, F9-R, F12 sweep (047), F14-R edge limits, EXT-01/03/04 live verifications. See `SECURITY_RISK_REGISTER.md`.
