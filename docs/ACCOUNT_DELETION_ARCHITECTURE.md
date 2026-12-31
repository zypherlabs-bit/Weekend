# Account Deletion Architecture — Weekend

**Date:** 2026-12-20 · **Status: IMPLEMENTED — DEPLOYMENT REQUIRED (047 +
functions + page not yet deployed; public URL not yet verified live).**

## Lifecycle

```
requested → identity_verified → deletion_queued → deletion_in_progress → completed
                                                              └→ failed (safe reason; fresh verification required to retry)
```

Implemented in migration `047_deletion_lifecycle.sql`:
`public.deletion_requests` (state machine), `public.deletion_audit`
(event log, no personal data), `public.deletion_rate_limits` (hashed keys).

Server-side RPCs (service-role only, SECURITY DEFINER, pinned `search_path`):
`create_deletion_request`, `consume_deletion_confirmation` (atomic,
single-use), `get_deletion_status`, `mark_deletion_result`,
`check_deletion_rate_limit`, `deletion_sha256`, `deletion_audit_event`.

Tokens: 32 random bytes (Postgres `gen_random_bytes`), stored as SHA-256
digests; confirm token TTL 30 min (web) / 10 min (in-app consume-immediately);
status token retained (digest only) after completion for read-only checks.

## Path A — Mobile app (authenticated, synchronous execution)

1. Settings → Delete Account (prominent, destructive styling).
2. Dialog explains deletions + limited-retention exception; requires
   password + typed `DELETE` + acknowledgement checkbox. Repeated submit is
   blocked (`deleting` guard); dialog is not barrier-dismissible mid-flight.
3. `AuthRepository.deleteAccountWithResult` invokes `account-deletion` with
   the caller's JWT + password.
4. Edge Function: JWT self-check → password re-auth via throwaway anon
   client (session killed) → open lifecycle record (`in_app_password`) and
   consume it server-side → `delete_user_account` RPC (cascades + explicit
   deletes) → paginated recursive storage removal (**fail-closed**) → auth
   user delete (`not found` = success) → session revoke best-effort →
   `mark_deletion_result(completed)`. Any step failure →
   `mark_deletion_result(failed, safe_reason)` + failure response carrying
   `reference`/`status`; success is reported **only** after all steps pass.
5. Provider: records reference/status, revokes device token, local
   `signOut()`, `SecureStorageService.clearAll()`, clears PaintingBinding
   image cache + `DefaultCacheManager().emptyCache()`, drops to
   unauthenticated state. UI shows the reference (snackbar) and navigates to
   onboarding; failures stay on the dialog with inline reference/status.

Legacy compatibility: if migration 047 is absent, step 4’s lifecycle calls
degrade to a logged no-op (reference null); deletion still executes.

## Path B — Public webpage (unauthenticated caller, server-verified)

Page: `docs/pages/delete-account.html` (+ `deletion-config.js` — public URL
only, no secrets; `policy.css` form styles). Endpoint:
`supabase/functions/account-deletion-web` (`verify_jwt=false` by design;
identity is proven server-side, see below).

1. `request`: email + password → server-side `signInWithPassword` (anon key,
   throwaway, always signed out) → on success `create_deletion_request`
   returns `{reference, confirm_token, status_token, expires_at}` once.
   Unknown email and wrong password return the **identical** generic error
   (no enumeration). Rate limit: 8/hour per (IP, email/object) hashed key.
2. `confirm`: reference + single-use confirm token → atomic consume →
   same three execution steps as Path A (cleanup RPC → storage → auth
   delete) → `mark_deletion_result`. Already-`completed` requests return
   `completed` without re-executing (idempotent). Failures record safe
   reasons (`cleanup_failed`, `storage_failed`, `auth_delete_failed`) and
   require a **new** verified request to retry (token already spent).
3. `status`: reference + status token → safe lifecycle state only
   (`not_found` for any mismatch).

Privileged key handling: `SUPABASE_SERVICE_ROLE_KEY` is read only from the
Edge Function environment; it never appears in Flutter, page JS, bundles or
reports (verified by scan).

## What deletion covers (execution order)

1. `delete_user_account` RPC: moderation audit insert, referrals (both
   directions), verification_requests, plans; FK cascades remove profile,
   photos rows, likes/passes, matches, conversations/memberships, messages
   sent, blocks, reports, settings/preferences, device tokens,
   notifications, support tickets and other user-linked rows (001 chain).
   `handle_user_deletion` trigger on `auth.users` cleans crossed_paths,
   verification_requests, moderation_events.
2. Storage: every object under `<user_id>/` in `profile-photos` (recursive,
   paginated). Failure aborts before auth deletion.
3. Auth: `admin.deleteUser` (+ best-effort session revocation).

## Retention (documented, limited — implementation matches disclosure)

Profile/account data, photos, messages, matches etc. are deleted. The only
exceptions are records required for an active safety investigation, fraud
prevention or legal obligation: minimum necessary, direct identifiers
removed/anonymised where not required, restricted to authorised personnel.
Reports/moderation records subject to such duties follow the same rule;
`SET NULL` report/photo references in the schema preserve the *other* party’s
record without the deleted user’s identifiers where the FK design allows.

**Owner/counsel must still set:** the exact retention period(s) and legal
basis/jurisdiction, then publish them on the deletion page + privacy policy.
No period or legal basis has been invented in code or copy (OA-17).

## Administrator visibility

`public.admin_deletion_request_queue` (service-role/SQL only) exposes:
request reference, status, created/verified/started/completed times, safe
failure reason, attempts. No tokens, passwords, emails or user ids. The
admin panel UI is **not** wired to it in this change (owner decision on
exposure path); querying requires service-role/server-side access only.

## Failure & retry semantics

- Network/timeout mid-confirm: token consumption is atomic; a retry with the
  same token cannot double-execute. Execution steps are idempotent
  (re-cleanup = no-ops; re-walk storage = survivors only; auth `not found` =
  success).
- Partial failure states are terminal `failed` with a safe reason; retry =
  new verified request (web) or re-running the in-app flow (account still
  exists because auth deletion is last). Completion is claimed only after
  all three steps succeed and the result is recorded.
- Operational logs carry safe reason codes/messages only — no emails,
  tokens, passwords or user ids beyond pre-existing server logs.
