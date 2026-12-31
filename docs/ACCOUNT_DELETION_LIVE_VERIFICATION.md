# Weekend Account Deletion Live Verification

**Project:** Weekend (Flutter 3.41.9 / Dart 3.11.5, version 2.10.1+25)  
**Area:** App-initiated and web-initiated account deletion, lifecycle, storage cleanup, auth deletion  
**Verdict: NOT TESTED** — live integration not executed (no Supabase credentials / no service-role key / no storage access)

## Scope

Actual end-to-end account deletion tests. Each journey must reach its actual backend outcome (deletion request created, relational cleanup, storage cleanup, auth user deletion, status `completed`), not merely a successful screen transition.

Synthetic accounts only. Never real customer data.

## Test environment required (not provisioned)

| Requirement | Purpose | Blocker |
|-------------|---------|---------|
| `SUPABASE_URL` / `SUPABASE_ANON_KEY` | Client calls to Edge Function | BLK-01 |
| Supabase service-role key | `delete_user_account` RPC, `auth.admin.deleteUser` | BLK-02 |
| Storage bucket access | `profile-photos/${userId}/` cleanup | BLK-01, BLK-02 |
| Disposable PostgreSQL | Migration 047/052 replay | BLK-03 |
| Deployment URL | Web-initiated deletion flow | BLK-01 |

## Planned test cases

### 1. App-initiated deletion (`account-deletion` Edge Function)

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| DEL-01 | POST only; GET with JSON body rejected | 405 Method Not Allowed | NOT TESTED |
| DEL-02 | Caller JWT verified; `authUserId === userId` | 403 if mismatch | NOT TESTED |
| DEL-03 | Password re-authentication required | Session token alone insufficient (throwaway `signInWithPassword`) | NOT TESTED |
| DEL-04 | Generic failure on bad password | No account enumeration | NOT TESTED |
| DEL-05 | Session signed out immediately after re-auth | `signOut()` invoked | NOT TESTED |
| DEL-06 | Lifecycle record created (`identity_verified`) | `create_deletion_request` | NOT TESTED |
| DEL-07 | Confirmation consumed atomically (`deletion_in_progress`) | `consume_deletion_confirmation` single-use | NOT TESTED |
| DEL-08 | Relational cleanup via `delete_user_account` | Profiles, photos, matches, messages, blocks, reports, referrals deleted | NOT TESTED |
| DEL-09 | Storage cleanup fail-closed, paginated | Recursive walk depth <= 6, 5000 object cap; failure = deletion NOT completed | NOT TESTED |
| DEL-10 | Storage removed BEFORE auth deletion | Prevents orphaned private files | NOT TESTED |
| DEL-11 | Auth user deletion | `auth.admin.deleteUser(userId)`; "not found" = success (idempotent) | NOT TESTED |
| DEL-12 | Session revocation | `signOutAllSessions` feature-detected | NOT TESTED |
| DEL-13 | Completion recorded (`mark_deletion_result`, status `completed`) | Lifecycle terminal state | NOT TESTED |
| DEL-14 | Local cleanup | Device token revoked, `SecureStorageService.clearAll()`, image cache cleared | NOT TESTED |

### 2. Web-initiated deletion (`account-deletion-web` Edge Function)

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| DEL-15 | Public endpoint (`verify_jwt = false`) | No auth required for request | NOT TESTED |
| DEL-16 | Email + password verified server-side | Throwaway anon client `signInWithPassword` | NOT TESTED |
| DEL-17 | Request returns hashed token | Plaintext returned once, never logged | NOT TESTED |
| DEL-18 | Confirm consumes token atomically | Single-use `UPDATE ... WHERE ... RETURNING` | NOT TESTED |
| DEL-19 | Status endpoint safe state only | `get_deletion_status` returns no PII | NOT TESTED |
| DEL-20 | Rate limited per (IP, email/reference) | 5 hits / 3600s window via `check_deletion_rate_limit` | NOT TESTED |
| DEL-21 | Idempotent on already-completed | Repeat confirm/status is safe | NOT TESTED |

### 3. Database cleanup (`delete_user_account` RPC)

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| DEL-22 | Service-role-only | Revoked from `authenticated`/`anon`/`public` (migration 052) | NOT TESTED |
| DEL-23 | Deletes all user tables | referrals, verification_requests, plans, photos, device_tokens, sessions, matches, conversations, messages, blocks, reports, likes, passes, profile_photos storage, crossed_paths, opening_moves, user_interests, user_settings, auth_user_state, profiles, auth.users | NOT TESTED |
| DEL-24 | `user_id`/`email_hash` scrubbed to null on completion | No PII retained in audit table | NOT TESTED |
| DEL-25 | `status_token_hash` retained | Random digest for idempotent status checks | NOT TESTED |

### 4. Lifecycle state transitions (migration 047)

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| DEL-26 | `requested → identity_verified → deletion_queued → deletion_in_progress → completed` | Correct state machine | NOT TESTED |
| DEL-27 | Recoverable `failed` state | Can retry from failed | NOT TESTED |
| DEL-28 | Terminal `expired` state | Cannot resume after expiry | NOT TESTED |

### 5. Deletion limitations

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| DEL-29 | Phone-only / OAuth-only identity (no password) | Directed to support (409) — documented limitation, not a defect | NOT TESTED |
| DEL-30 | `revoke_user_sessions` degrades gracefully | Returns `false` on `insufficient_privilege`, honest degradation | NOT TESTED |

## Code-level verification (PASS, not repeated)

The following were verified by code review and unit tests during the audit and are NOT repeated here:
- Password re-authentication required (session token alone insufficient)
- Tokens: 32 random bytes, SHA-256 digest stored, plaintext returned once
- Single-use confirm token (atomic conditional UPDATE)
- Rate limiting (3600s window, 5 hits) via `check_deletion_rate_limit`
- No PII in audit table (event names + safe reason codes only)
- `user_id`/`email_hash` scrubbed to null on completion
- Service-role-only functions (047, 052)
- Storage removed BEFORE auth deletion (prevents orphaned private files)

See `docs/FULL_APPLICATION_AUDIT/ACCOUNT_DELETION_AUDIT.md`.

## Blocker register (account deletion)

| ID | Blocker | Required to unblock |
|----|---------|---------------------|
| BLK-01 | No live Supabase URL / anon key | Provide credentials via `--dart-define` |
| BLK-02 | No Supabase service-role key | Required for `delete_user_account` RPC and `auth.admin.deleteUser` |
| BLK-03 | No local PostgreSQL | Provision disposable instance for migration 047/052 replay |

## Conclusion

**Verdict: NOT TESTED** (retained within overall AMBER).

No account deletion test case has been executed against a live backend. Storage object deletion, auth user deletion, and the full deletion lifecycle have not been observed end-to-end. All 30 planned test cases require owner-provisioned Supabase credentials and service-role key. Code-level controls are verified PASS but do not constitute live integration evidence.
