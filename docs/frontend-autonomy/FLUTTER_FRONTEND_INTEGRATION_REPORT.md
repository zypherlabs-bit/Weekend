# Flutter Frontend Integration Report

**Date:** 2026-12-20
**Status:** PASS for the changed account-deletion contract; broader backend
behaviour NOT TESTED at runtime (see handoff).

## Scope

This report verifies the Flutter (client) contract against the existing
repository's backend source and documentation, focusing on the account
deletion flow touched by this remediation. No database schema, RLS, Edge
Function, or storage bucket was modified by this mission.

## Authentication contract verification

- `AuthRepository` uses `client.auth.signUp` / `signInWithPassword` /
  `signInAnonymously` / `signOut` / `resetPasswordForEmail` /
  `updateUser` — all standard Supabase Auth (`gotrue` 2.27.2) APIs.
- Backend is accessed only through `SupabaseConfig.client`, which returns
  `null` when no `--dart-define` credentials are present, and every
  live-only path throws `StateError` rather than fabricating a session.
  This is unchanged owner behaviour and matches the "no invented state"
  contract.
- MFA (TOTP enroll/challenge/verify), recovery codes, and passkeys use the
  documented Supabase Auth surface. No contract mismatch observed.

## Account-deletion frontend verification

**Call site** — `lib/repositories/auth_repository.dart:232`:

```dart
await client.functions.invoke(
  'account-deletion',
  body: {'userId': userId, 'reason': reason, 'password': password},
);
```

**Backend** — `supabase/functions/account-deletion/index.ts` destructures
`{userId, password, reason}` from `req.json()` and:
- rejects non-POST (405),
- verifies the caller's bearer token matches `userId` (403 otherwise),
- requires a password credential and re-authenticates with a throwaway anon
  session (401 on `reauth_failed` / `password_required`),
- creates/consumes the 047 lifecycle record with graceful degradation,
- runs `delete_user_account`, removes `profile-photos` storage, deletes the
  auth user, then returns.

**Contract match:** the Flutter body keys (`userId`, `reason`, `password`)
match the backend destructuring exactly. `userId` is the authenticated
user's own id, satisfying the server-side ownership check.

**Response shape match:**
- Success (200): `{success: true, userId, reference, status: 'completed',
  message: 'Account deleted successfully', cleanedUp}`.
- Errors (4xx/5xx): `{success: false, reference, status, error: '...'}`.

`AccountDeletionResult.fromBody` reads `body['error'] ?? body['message']`,
so it correctly consumes the backend's `error` field on failures and the
`message` field on success, and normalises `reference`/`status` including
the `"null"` string sentinel. A non-2xx whose body is non-Map (transport /
relay failure) falls back to a generic failure carrying `FunctionException
.status` — the corrected property.

**Conclusion:** the frontend account-deletion contract matches the backend
source. No mismatch found. No backend change required.

## Profile and image handling

- Storage bucket `profile-photos` (`SupabaseConfig.storageBucket`) matches
  the Edge Function's `supabase.storage.from('profile-photos')` and the
  verification flow (`verification/<uid>/...`). No mismatch.
- `ProfileRepository.normalizeImageForUpload` re-encodes to a
  bucket-allowed format and rejects oversized/polyglot input (covered by
  `test/security_regressions_test.dart`).
- `ProfileViewerSheet` empty-photo guard preserved.

## Discovery and matching / Messaging / Notifications

These flows are unchanged by this mission and their RPC/table/realtime
contracts are covered by the pre-existing audits
(`docs/frontend-autonomy/FRONTEND_REPOSITORY_AUDIT.md`,
`FRONTEND_ARCHITECTURE_REPORT.md`,
`BACKEND_HANDOFF_REPORT.md`). Representative RPC names in `lib/`
(`get_nearby_profiles`, `record_like`, `record_pass`, `get_received_likes`,
notification RPCs, recovery-code RPCs, etc.) were scanned for
well-formedness; no new mismatch was introduced. Runtime RLS/RPC/realtime
behaviour remains NOT TESTED and is owned by the backend session.

## Backend mismatches

None introduced by this remediation.

## Owner / backend handoffs

- Staging integration tests require owner-provisioned `--dart-define`
  staging credentials; until then they remain SKIPPED.
- Runtime verification of migrations 047/048, RLS, RPC grants, referral
  crediting, matching concurrency, notifications, ban enforcement, and the
  account-deletion-web public page deployment are backend-owned and NOT
  TESTED here — see `docs/frontend-autonomy/BACKEND_HANDOFF_REPORT.md`.
