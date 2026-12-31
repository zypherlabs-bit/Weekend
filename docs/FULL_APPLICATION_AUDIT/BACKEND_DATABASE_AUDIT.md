# Weekend Full Application Audit — Backend & Database Audit

**Verdict: VERIFIED (code-level). Migration replay and RLS security tests not run (no local PostgreSQL / no Deno).**

## Schema overview (52 migrations)
Migrations `001` → `052` in `supabase/migrations/`. Forward-only, additive where possible. Key migration groups:
- `001–006`: initial schema, RLS, storage, security hardening
- `007–014`: ads, location, photo visibility, profile fields, plans, referrals, advanced search
- `015–025`: signup profile fields, user settings, referral integrity, edit-profile fixes, dating platform completion, MFA/recovery
- `026–033`: match lifecycle, spotlight, support, device tokens, adult enforcement, notifications
- `034–046`: search fixes, discovery entitlements, security advisor remediation, profile coordinates, report targeting, auth user state, ban exclusion, residual findings, photo read scope, master security remediation
- `047`: deletion lifecycle
- `048`: swipe race fix, notification fix, caller-blocked guard, unique index on conversations.match_id
- `049–051`: password recovery + hardening + security fixes
- `052`: delete_user_account service_role-only

## RLS policies
- ✅ RLS enabled on all user-data tables (`profiles`, `profile_photos`, `likes`, `passes`, `matches`, `conversations`, `conversation_members`, `messages`, `blocks`, `reports`, `notifications`, `device_tokens`, `user_settings`, `user_interests`, `trusted_devices`, `authenticator_factors`, `password_recovery_challenges`, `deletion_requests`, etc.)
- ✅ `anon` and `authenticated` explicitly REVOKED from privileged tables (deletion, password recovery, etc.)
- ✅ Access via `SECURITY DEFINER` functions pinned to `search_path = public, pg_temp`
- ✅ Own-row policies where client access is needed (`user_id = auth.uid()`)
- ✅ `assert_self(p_user_id)` helper used by discovery/match RPCs

## Triggers
- `check_mutual_like` (AFTER INSERT likes) — match creation, conversation, referral crediting
- `on_message_insert_rules` (BEFORE INSERT messages) — member check, symmetric block, initiation window, rate limit
- `settle_first_message_window` (AFTER INSERT messages) — clears expiry after first message
- `on_block_created_unwind` (AFTER INSERT blocks) — deletes match/likes/passes/messages/crossed_paths both directions
- `on_like_rate_limit` / `on_pass_rate_limit` (BEFORE INSERT) — 200 likes/hour actor, 150 inbound/hour flood
- `notify_on_like` / `notify_on_message` (AFTER INSERT) — notification centre rows
- `sync_profile_completion` (BEFORE INSERT/UPDATE profiles) — completion score
- `protect_verification_verdict` (BEFORE INSERT/UPDATE verification_requests) — moderation-only verdict
- `guard_interest_name_change` (BEFORE UPDATE interests) — immutable interest names
- `on_opening_move_validate` (BEFORE INSERT/UPDATE opening_moves) — slot uniqueness, photo ownership

## Functions / RPCs
All security-definer, `search_path = public, pg_temp`, granted to least privilege:
- `get_nearby_profiles`, `search_profiles`, `get_matches_for_user`, `get_received_likes`, `get_notifications`
- `record_like`, `record_pass`, `unmatch_match`, `extend_match`
- `submit_report`, `ensure_interest`
- `create_deletion_request`, `consume_deletion_confirmation`, `get_deletion_status`, `mark_deletion_result`, `delete_user_account`
- `find_user_by_identifier`, `create_password_recovery_challenge`, `claim_password_recovery_reset`, `release_password_recovery_claim`, `revoke_user_sessions`
- `recovery_rate_limit_hit`, `record_password_recovery_failure`
- `check_deletion_rate_limit`

## Edge Functions (17 total)
| Function | Auth | Privilege | Purpose |
|---|---|---|---|
| account-deletion | JWT (user's own) | service role + anon | Delete account with password re-auth |
| account-deletion-web | none (public) | service role + anon | Public web deletion (request/confirm/status) |
| password-recovery-{start,verify,complete} | none / JWT | service role | Three-factor password recovery |
| trusted-device | JWT | service role | Register/revoke/list trusted devices |
| authenticator | JWT | service role | Enroll/verify/disable TOTP factor |
| passkey-authenticate / passkey-register | — | — | RETIRED (hard 410); native WebAuthn used instead |
| photo-verification | JWT | service role | Gemini-based photo moderation |
| serve-ad | JWT | anon (forwarded) + service role (config) | Ad fetch + event recording |
| send-notification | JWT | service role | FCM push (blocked — no creds) |
| date-ideas / icebreaker / translate-message | JWT | service role | Gemini AI features |

### Security findings
- ✅ No service-role key in Flutter (only in Edge Function env)
- ✅ `passkey-authenticate` / `passkey-register` hard-retired (were unauthenticated / broken)
- ✅ `translate-message` re-derives conversation membership server-side (fixes broken access control)
- ✅ `get-photo-urls` verifies path ownership (row owner's folder) + visibility + blocks
- ✅ `serve-ad` validates destination URLs against allowlist (HTTPS only)
- ✅ `send-notification` callerMaySend re-derives relationship from DB (no trusted body claims)

## Not verifiable locally
- Migration replay on disposable PostgreSQL (no local Postgres)
- `deno check` / Deno tests (Deno not installed)
- RLS tests, storage authorization tests, Realtime authorization tests (no live project)
- Production migration history comparison (no dashboard access)

## Indexes
Key indexes: `idx_likes_liker_created`, `idx_likes_liked_created`, `idx_passes_user_created`,
`idx_matches_user_a/b`, `idx_matches_expires`, `idx_notifications_user_unread`,
`idx_messages_conversation_created`, `idx_conversations_match`, `idx_reports_reporter_created`,
`conversations_match_id_unique` (unique), deletion/password-recovery hash indexes.
