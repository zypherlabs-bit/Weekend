# Backend Handoff Report

**Date:** 2026-12-20 (updated with staging verification pass)

**No backend file was modified in this mission.** Backend work is outside the frontend boundary and requires an explicitly authorised backend session. No Supabase deploy, migration, Edge Function deploy, live probe, DNS, or production operation was run.

## 2026-12-20 update — local migration replay executed

- **Fresh local replay of migrations 001–048 PASSED** on a disposable
  PostgreSQL 17.11 + PostGIS 3.7 cluster (no Supabase / no production):
  284 checks / 284 passed / 0 failed (sections: 048, AFTER-040, BLOCKS,
  DELETION, DISCOVERY, F-022, HARDEN, PRE-FIX, RLS, SEC-01, UNMATCH,
  V-05/V-06). Evidence:
  `reports/phase_k/evidence/local_real_schema_suite_20261220.txt`.
- **Staging project still does not exist.** The 36 Flutter staging tests and
  the Node staging suites remain credential-gated and were NOT executed.
- Migration replay above is **local**, not live schema verification. See
  `STAGING_VERIFICATION_REPORT.md`, `ACCOUNT_DELETION_CERTIFICATION.md`,
  `BACKEND_SECURITY_VERIFICATION.md`.

## Repository / change preservation evidence (this session)

- Current branch (`git branch --show-current`): `remediation/backend-verification-account-deletion`.
- Recent history (`git log --oneline -15`): HEAD chain ends at `291039d fix(backend): close match race, referral crediting, lost match notifications, banned-caller browse (048)`.
- `git status` (this session) confirms preserved pre-existing work:
  - Modified: `docs/pages/delete-account.html`, `docs/pages/policy.css`, `lib/core/widgets/molecules/profile_viewer_sheet.dart`, `lib/features/settings/settings_dialog.dart`, `lib/providers/auth_provider.dart`, `lib/repositories/auth_repository.dart`, `pubspec.lock`, `pubspec.yaml`, `supabase/config.example.toml`, `supabase/config.toml`, `supabase/functions/account-deletion/index.ts`
  - Untracked: `docs/frontend-autonomy/*` reports, `docs/pages/deletion-config.js`, `supabase/functions/account-deletion-web/`, `supabase/migrations/047_deletion_lifecycle.sql`, `test/profile_viewer_sheet_test.dart`
- No staged changes; no reset, revert, discard, commit, push, or rebase performed.
- `supabase/migrations/048_remediation_F6R_race_notifications.sql` present (committed in `291039d`).
- `supabase/migrations/047_deletion_lifecycle.sql` present (untracked owner work).
- Account-deletion Edge Functions present: `supabase/functions/account-deletion/index.ts` and `supabase/functions/account-deletion-web/index.ts`.
- Account-deletion webpage present: `docs/pages/delete-account.html` + `docs/pages/deletion-config.js`.
- All 10 Tinder backend comparison reports present under `docs/TINDER_BACKEND_COMPARISON/` (including `FINAL_BACKEND_COMPARISON.md`, `SECURITY_AUDIT.md`, `REMAINING_ISSUES_AND_OWNER_ACTIONS.md`).

## Static inspection performed read-only

### `supabase/migrations/047_deletion_lifecycle.sql`
- Creates `deletion_requests`, `deletion_audit`, `deletion_rate_limits` with RLS enabled and no client policies; revokes all from `anon, authenticated`.
- Creates SECURITY DEFINER helpers with pinned `search_path`: `deletion_audit_event`, `deletion_sha256`, `check_deletion_rate_limit` (advisory lock), `create_deletion_request` (32-byte random tokens stored only as SHA-256 hashes), `consume_deletion_confirmation` (atomic single-use token update), `get_deletion_status`, `mark_deletion_result` (bounded safe failure reasons; scrubs `user_id`/`email_hash` on completion).
- Revokes execute from `public, anon, authenticated`; grants only to `service_role`. View `admin_deletion_request_queue` restricted to `service_role`.
- **PASS (fresh local replay 2026-12-20)**: migration replay + SQL assertions (DELETION 27/27). Runtime behaviour against a live hosted project remains NOT TESTED (no staging).

### `supabase/migrations/048_remediation_F6R_race_notifications.sql`
- Drops stale triggers `on_like_insert` and `referrals_updated_at`.
- Adds `user_wants_notification` helper (service_role only) and rewrites `notify_on_like` (two `new_match` rows honouring preferences; one-sided like honours `new_like`/`super_like`), `notify_on_message` (block-race suppression + `notify_new_message`).
- Rewrites `check_mutual_like` to credit a pending referral for either participant.
- Rewrites `record_like` with per-pair `pg_advisory_xact_lock`, adult/block/deleted/banned guards, note validation, server-computed priority weight, idempotent like upsert.
- Rewrites `get_nearby_profiles` with `caller_account_blocked` guard and deleted/banned candidate exclusions; rewrites `get_received_likes` to exclude `auth_user_state` likers.
- Adds unique index `conversations_match_id_unique`; catalog-driven revoke of TRUNCATE/REFERENCES/TRIGGER from authenticated/anon/public; fail-closed invariant `do` block.
- **PASS (fresh local replay 2026-12-20)**: migration replay + SQL assertions (048 9/9, concurrency/referral/notification/banned-user remediation). Hosted runtime behaviour remains NOT TESTED.

### Edge Functions
- `supabase/functions/account-deletion/index.ts`: POST-only; verifies own-account authored user; password re-authentication via throwaway anon session; blocks accounts without password credentials; creates/consumes 047 lifecycle record with graceful degradation; calls `delete_user_account`; marks deletion result. Static read only — **NOT TESTED**.
- `supabase/functions/account-deletion-web/index.ts`: public endpoint; `request` (server-side password verification, generic failures, 30-min token, rate limit keyed by hashed IP|email|action), `confirm` (idempotent completed check, single-use consume), `status` (hashed status token); rate limit uses `check_deletion_rate_limit` with 8 hits/hour. Static read only — **NOT TESTED**.
- `docs/pages/delete-account.html` references `deletion-config.js` and fetches an endpoint. Publication/deployment state is **NOT VERIFIED**; the public page is not known to be published, so live deletion remains **IMPLEMENTED — NOT DEPLOYED / NOT VERIFIED**.

## Backend verification checklist (required in an authorised backend session)

All executable items below are **NOT TESTED**; none may be claimed as passed from static reading. Use a disposable local PostgreSQL/PostGIS database — never production, never live records.

| # | Area | Required checks | Status |
|---|---|---|---|
| 1 | **Migration replay** | Clean replay of migrations `001`–`048` on disposable PostgreSQL + PostGIS; run replay twice for idempotency where supported; verify no destructive statements; confirm `047`/`048` dependency ordering (`auth_user_state` from 041, `referrals` columns, etc.); verify `conversations.match_id` duplicate precondition fails closed. | **NOT TESTED** |
| 2 | **RLS** | Cross-user denial suite; deletion tables have RLS enabled and no client policies; direct `anon`/`authenticated` select/insert/update/delete denied; storage bucket ownership/content-type/size/delete policies; profile/photo read scope; admin view inaccessible to clients. | **NOT TESTED** |
| 3 | **RPC permissions** | `anon`/`PUBLIC` revoked on sensitive RPCs; `authenticated` granted only on intended functions (`record_like`, `get_nearby_profiles`, `get_received_likes`); 047 functions + `user_wants_notification` service_role only; SECURITY DEFINER `search_path` pinned; TRUNCATE/REFERENCES/TRIGGER revokes verified in catalog; function signature grant checks. | **NOT TESTED** |
| 4 | **Referral logic** | Pending referral credited for either participant on mutual match (both like orderings); referral credited once; `referrals_updated_at` trigger absent; duplicate `on_like_insert` absent; `credited_at` set. | **NOT TESTED** |
| 5 | **Matching concurrency** | Concurrent reciprocal `record_like` calls produce exactly one match and one conversation; per-pair advisory lock verified under load; unique `conversations.match_id` enforced; duplicate-like idempotency; rematch window rules. | **NOT TESTED** |
| 6 | **Notifications** | Mutual match creates two `new_match` rows honouring `notify_new_match`; one-sided like creates `new_like`/`super_like` honouring preference and block check; `new_message` honours preference and block-race suppression; no duplicate notifications from removed trigger. | **NOT TESTED** |
| 7 | **Banned-user restrictions** | Banned/deleted caller rejected by `get_nearby_profiles` with `42501`; banned/deleted candidates excluded from discovery and received likes; `record_like` rejects blocked/deleted/banned targets; equivalent guards on search/city/distance RPCs; ban expiry (`banned_until > now()`) behaviour. | **NOT TESTED** |
| 8 | **Edge Function rate limits / security** | Verify per-user rate limits on Gemini functions, account-deletion-web 8/hour limit and hashed-key storage, request size/input validation, auth/ownership, CORS, secret handling, error redaction. | **NOT TESTED** |
| 9 | **Account deletion** | Full password re-auth lifecycle; status checks; token hashing/single-use/expiry; idempotent completed path; cleanup of profiles/photos/matches/messages; `auth_user_state` behaviour; client-access denial to deletion tables; public webpage deployment status. | **NOT TESTED** |
| 10 | **Schema hygiene** | FK/index gaps (`matches(user_a_id,user_b_id)`, `user_interests.interest_id` GIN); duplicate triggers/functions; `spatial_ref_sys` vendor grants; vocabulary/CHECK drift. | **NOT TESTED** |

## Independently verified vs untested

**Independently verified (repository/static evidence, this session):**
- File existence and static content of `047`, `048`, both account-deletion Edge Functions, `delete-account.html` and its `deletion-config.js` reference.
- Working-tree status and absence of staged changes; preservation of pre-existing backend/user modifications.
- Presence of all 10 Tinder backend comparison reports.
- The frontend clamp fix and its 8 tests (formatter/analyzer/tests actually executed — see `FRONTEND_TEST_REPORT.md`).
- Fresh local migration replay 001–048 (284/284 checks) — see `STAGING_VERIFICATION_REPORT.md` and `reports/phase_k/evidence/local_real_schema_suite_20261220.txt`.

**Not independently verified / NOT TESTED:**
- Any runtime backend behaviour (migration replay, RLS, RPC grants at runtime, referral crediting, concurrency, notifications, ban enforcement, rate limiting, deletion execution).
- Whether migrations 047/048 are applied to any environment.
- Prior audit claim of 284/284 backend checks is historical and **NOT re-verified**.
- Deployment state of Edge Functions and public deletion page.
