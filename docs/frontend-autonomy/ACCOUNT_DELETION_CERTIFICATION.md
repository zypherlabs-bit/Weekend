# Account Deletion Certification

**Date:** 2026-12-20

## Overall status: BLOCKED for live certification; PASS for static + local SQL verification.

The deletion lifecycle is fully implemented and correct by static review, and
its SQL layer passed a fresh local replay (`DELETION` 27/27 checks, `048`
9/9). Live end-to-end certification (Edge Function over HTTP against a real
project) is **BLOCKED** because no isolated staging project exists and
production must not be used for destructive testing.

## Lifecycle

`requested -> identity_verified -> deletion_queued -> deletion_in_progress -> completed | failed | expired`

Implemented in migration `047_deletion_lifecycle.sql`, driven by two Edge
Functions:

- `supabase/functions/account-deletion/index.ts` — mobile path (signed-in
  user, password re-auth required).
- `supabase/functions/account-deletion-web/index.ts` — public webpage path
  (`request` / `confirm` / `status` actions).

## Verification matrix

| # | Case | Static review | Local SQL | Live (staging) |
|---|---|---|---|---|
| 1 | Valid confirmation | PASS — `consume_deletion_confirmation` atomically transitions `identity_verified -> deletion_in_progress` | PASS (DELETION suite) | BLOCKED |
| 2 | Invalid confirmation | PASS — token digest mismatch returns `null` (no transition) | PASS | BLOCKED |
| 3 | Expired token | PASS — `confirm_token_expires_at > now()` guard | PASS | BLOCKED |
| 4 | Reused token | PASS — single-use; hash nulled on consume; second call no-match | PASS | BLOCKED |
| 5 | Duplicate requests | PASS — `public_reference` unique; `create` mints fresh tokens per request | PASS | BLOCKED |
| 6 | Rate limiting | PASS — `check_deletion_rate_limit` (advisory-lock serialised); web 8/hr, mobile gated by password re-auth | PASS | BLOCKED |
| 7 | Database cleanup | PASS — `delete_user_account` (service-role RPC, cascades + explicit deletes) | PASS (27 DELETION checks incl. ownership guards) | BLOCKED |
| 8 | Storage cleanup | PASS — fail-closed paginated walk (`profile-photos` prefix, depth<=6, 5000 cap) | PASS (logic only) | BLOCKED |
| 9 | Supabase Auth deletion | PASS — `auth.admin.deleteUser`; "not found" treated as success (idempotent) | PASS (`auth.users` cascade) | BLOCKED |
| 10 | Safe failure + retry | PASS — `mark_deletion_result` records safe reason code (`cleanup_failed`/`storage_failed`/`auth_delete_failed`/`partial_failure`); failed request can re-enter `deletion_queued` | PASS | BLOCKED |
| 11 | Audit trail / retention | PASS — `deletion_audit` records bounded event names only (no PII); `user_id`/`email_hash` scrubbed on completion; opaque `public_reference` + `status_token_hash` retained for terminal verification | PASS | BLOCKED |
| 12 | Public webpage + Edge Function behaviour | PASS (static: server-side re-auth, generic failures, hashed tokens, no service-role key in browser) | n/a | BLOCKED — not deployed/verified |

## Security properties confirmed (static)

- All 047 functions are `SECURITY DEFINER` with pinned `search_path`, revoked
  from `public/anon/authenticated`, granted only to `service_role`.
- RLS enabled on `deletion_requests`, `deletion_audit`,
  `deletion_rate_limits` with **no** client policies (client access only via
  the guarded functions).
- Tokens: `gen_random_bytes(32)` stored only as SHA-256 digests; plaintext
  returned exactly once.
- No user-enumeration: the public endpoint returns the same generic
  `Those credentials could not be verified.` for unknown email and wrong
  password; `get_deletion_status` returns `not_found` for any bad token.
- No service-role key ever reaches a client or is embedded in a bundle.

## What remains to certify (owner/backend session, disposable staging only)

1. Provision isolated staging project + disposable accounts (see
   `docs/WEEKEND_STAGING_SETUP.md`).
2. Apply migrations 001–048 to staging; deploy `account-deletion` and
   `account-deletion-web`; set `SUPABASE_SERVICE_ROLE_KEY` /
   `SUPABASE_ANON_KEY` as function secrets.
3. Publish the public deletion page and verify its `deletion-config.js`
   endpoint resolves to the deployed `account-deletion-web` function.
4. Execute the live lifecycle end-to-end against a disposable account and
   confirm: auth user removal, profile/photos/matches/messages removal,
   storage object removal, terminal `completed` status, audit rows, and the
   retention exceptions (active safety investigation / fraud / legal hold).

Until then, account deletion is **IMPLEMENTED — NOT LIVE-CERTIFIED**.
