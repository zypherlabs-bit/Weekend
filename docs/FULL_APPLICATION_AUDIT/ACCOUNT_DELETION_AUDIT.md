# Weekend Full Application Audit — Account Deletion Audit

**Verdict: VERIFIED (code-level). Live integration not tested (no Supabase credentials / no Deno).**

## Lifecycle (migration 047)

`requested -> identity_verified -> deletion_queued -> deletion_in_progress -> completed`
with recoverable `failed` and terminal `expired` states.

## Implementation

### App-initiated deletion (`account-deletion` Edge Function)
1. **POST only** — GET with JSON body rejected (405)
2. **Authentication** — caller's JWT verified; `authUserId === userId` required (403 otherwise)
3. **Re-authentication** — password verified via throwaway anon-key client (`signInWithPassword`); session signed out immediately. Generic failure (no enumeration)
4. **Lifecycle record** — `create_deletion_request` (identity_verified) → `consume_deletion_confirmation` (deletion_in_progress), single-use token consumed atomically
5. **Relational cleanup** — `delete_user_account` RPC (service_role-only, migration 052) deletes profiles, photos, matches, messages, blocks, reports, referrals
6. **Storage cleanup** — fail-closed, paginated recursive walk of `profile-photos/${userId}/` (depth <= 6, 5000 object cap); failure = deletion NOT completed
7. **Auth deletion** — `auth.admin.deleteUser(userId)` ("not found" = success for idempotency)
8. **Session revocation** — `signOutAllSessions` feature-detected (removed from newer auth-js typings)
9. **Completion recorded** — `mark_deletion_result(success=true)`; status `completed`
10. **Local cleanup** — device token revoked, `SecureStorageService.clearAll()`, image cache cleared

### Web-initiated deletion (`account-deletion-web` Edge Function)
- Public (`verify_jwt = false`); email + password verified server-side via throwaway anon client
- `request` → returns hashed confirm_token/status_token (plaintext returned once, never logged)
- `confirm` → `consume_deletion_confirmation` atomic single-use consume → deletion steps
- `status` → `get_deletion_status` (safe state only, no PII)
- Rate-limited per (IP, email/reference); idempotent on already-completed requests

### Database cleanup (`delete_user_account` RPC)
- Service-role-only (migration 052 revokes from `authenticated`/`anon`/`public`)
- Deletes: referrals, verification_requests, plans, photos rows, device_tokens, sessions, matches, conversations, messages, blocks, reports, likes, passes, profile_photos storage, crossed_paths, opening_moves, user_interests, user_settings, auth_user_state, profiles, auth.users

### Security properties
- ✅ Password re-authentication required (session token alone insufficient — fixes prior defect)
- ✅ Tokens: 32 random bytes, SHA-256 digest stored, plaintext returned once
- ✅ Single-use confirm token (atomic `UPDATE ... WHERE ... RETURNING`)
- ✅ Rate limiting (3600s window, 5 hits) via `check_deletion_rate_limit`
- ✅ No PII in audit table (event names + safe reason codes only)
- ✅ `user_id`/`email_hash` scrubbed to null on completion
- ✅ `status_token_hash` retained (random digest) for idempotent status checks
- ✅ Service-role-only functions (047, 052)
- ✅ Storage removed BEFORE auth deletion (prevents orphaned private files)

## Tests executed
- `auth_repository_test.dart` — `deleteAccountWithResult` result parsing
- Recovery/provider tests covering deletion state transitions

## Not verifiable locally
- End-to-end account deletion (no live Supabase project, no service-role key)
- Storage object deletion (no storage bucket access)
- Auth user deletion (no auth admin access)
- Web deletion flow (no deployment URL)

## Migration history
- `047_deletion_lifecycle.sql` — lifecycle tables + functions
- `048_remediation_F6R_race_notifications.sql` — unrelated (swipe/notification fixes)
- `052_delete_user_account_service_role_only.sql` — revokes `delete_user_account` from `authenticated`

## Limitations
- Phone-only / OAuth-only identities cannot delete here (no password credential) → directed to support (409). This is a documented limitation, not a defect.
- `revoke_user_sessions` returns `false` on `insufficient_privilege` rather than failing — honest degradation.
