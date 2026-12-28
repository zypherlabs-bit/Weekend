# Weekend Account Deletion Verification

**Product:** Weekend  
**Branch:** `fix/weekend-final-production-readiness`  
**Version:** 2.9.3+23  
**Date:** Tue Dec 08 2026  
**Application ID:** `com.zypherlabs.weekend`  

---

## 1. Verification status: NOT_EXECUTED (mandatory gate)

End-to-end account deletion was **not verified** because no disposable staging account exists and destructive testing against production accounts is prohibited. This is a **BLOCKED** mandatory production gate (BLK-006).

Nothing in this report is reported as PASS. Every check below is either a static code review or a test to be executed against staging once credentials are available.

---

## 2. Account-deletion implementation (reviewed statically, not live-tested)

| Element | Location | Status | Notes |
|---|---|---|---|
| In-app deletion entry point | `lib/features/settings/settings_dialog.dart` (`_showDeleteAccountDialog`) | Present | Settings → Account → Delete Account |
| Deletion provider call | `lib/providers/auth_provider.dart` → `AuthRepository.deleteAccount` | Present | Forwards caller's own access token |
| Deletion repository | `lib/repositories/auth_repository.dart` (`deleteAccount`) | Present | Invokes `account-deletion` Edge Function with `{userId, reason, password}` |
| Deletion Edge Function | `supabase/functions/account-deletion/index.ts` | Present | Authenticates caller JWT, rejects cross-account (`authUserId !== userId`), re-authenticates with password |
| Re-authentication | Edge Function Step 0 | Present | Real `signInWithPassword` check; throws 401 without valid password |
| Auth identity deletion | Edge Function Step 2 (`auth.admin.deleteUser`) | Present | Requires service role |
| Database cleanup | `supabase/migrations/009_account_deletion_service_role.sql` (`delete_user_account` RPC) | Present | Security definer; service_role or assert_self; cascade deletes profile, photos, matches, messages, blocks, reports, etc. |
| Storage cleanup | Edge Function Step 3 (`profile-photos` bucket remove) | Present | Lists and removes `userId/*` objects; failures are logged, not fatal |
| Session revocation | Edge Function Step 4 (`auth.admin.signOutAllSessions`) | Present | Failure logged, not fatal |
| Rate limiting / idempotency | Server-side | Reviewed | Not live-tested |
| Cannot delete another account | Edge Function guard + `assert_self` | Present | Cross-account deletion refused at two layers |

### Public account-deletion mechanism (Play Store requirement)

A publicly accessible account-deletion mechanism (web URL or instructions) is required for the Play Store listing. Not verified in this session — no public account-deletion URL confirmed (BLK-005/BLK-006). Owner must confirm the live public URL.

---

## 3. Test plan (to execute against a disposable staging account only)

Create one disposable Staging D account through the app, then run:

| # | Check | Expected | Staging evidence |
|---|-------|----------|------------------|
| D1 | User can initiate deletion | Deletion flow starts from Settings → Account → Delete Account | — |
| D2 | Clear warnings presented | User informed of irreversible data loss | — |
| D3 | Required re-authentication works | Deletion refused (401) without correct password; accepted with correct password | — |
| D4 | Edge Function authorizes correct account | Request with `userId` ≠ caller returns 403 | — |
| D5 | Cannot delete another account | Staging D cannot delete Staging A/B/C | — |
| D6 | Account actually deleted | `auth.users` row removed; session invalidated | — |
| D7 | Database cleanup | `profiles`, `profile_photos`, `matches`, `messages`, `blocks`, `reports`, `likes`, `passes`, `conversations`, `conversation_members`, `referrals`, `verification_requests`, `moderation_events`, `plans`, `plan_participants` removed for the user (documented retention exceptions only) | — |
| D8 | Storage cleanup | `profile-photos` bucket objects under `userId/*` removed | — |
| D9 | Session revocation | All sessions for the user revoked; sign-in with old credentials fails | — |
| D10 | No unintended active account remains | The disposable account cannot sign in afterward | — |
| D11 | Clear failure states | Errors surfaced to UI, no silent failure | — |

### Retention exceptions (documented)

Any data the platform is legally required to retain (e.g. anonymized moderation records, transaction/receipt logs where applicable) must be listed here by the owner after the staging run. The `delete_user_account` RPC inserts a `moderation_events` row (`action = 'delete'`) before cleanup; whether that row is itself retained or cascade-removed is a documented retention decision, not a defect.

---

## 3.1 Executable harness authored (NOT executed)

`test/integration/staging_account_deletion_integration_test.dart` implements
D1–D11 against the real `account-deletion` Edge Function and the staging
database/Storage. It re-authenticates as Staging D, verifies the wrong-password
path throws, invokes the function with Staging A's id to prove the cross-account
403 guard, then deletes D with the correct password and asserts that the auth
identity, protected-table rows and `profile-photos` objects are gone and old
credentials can no longer sign in. Passwords come only from `WK_D_PASSWORD`
(dart-define) and are never logged.

Harness self-checks actually executed locally (these are **not** deletion passes):

| Check | Command | Result |
|-------|---------|--------|
| Suite compiles | `flutter analyze test/integration` | PASS — no issues |
| Gate with no staging | `flutter test test/integration/` | All 7 deletion tests skipped with `NOT_EXECUTED`; **0 passed** |

Destructive constraints: the suite targets only the disposable Staging D, and
Account D must be recreated before a re-run. It must never be pointed at the
production project or a real user. The D7 table checks use the `id` column as a
proxy; on the first live run, confirm those column names against the staging
schema and adjust only the verification query — never the deletion RPC.
`AUTH-01` in the auth suite also creates one extra disposable signup-probe
account; include it in teardown.

## 4. Production protection

- Production user data, photographs, messages, matches and identities: **NOT touched**.
- Deletion tested ONLY against a disposable staging account (not yet provisioned).
- RLS and moderation restrictions NOT weakened to make deletion tests pass.

---

## 5. Owner action required

1. Provision a staging Supabase project (see `docs/WEEKEND_STAGING_SETUP.md`, Section 1).
2. Create a disposable staging account (Staging D).
3. Execute checks D1–D11 against staging and record actual logs.
4. Confirm the public account-deletion URL for the Play Store listing.
5. Update this report with `PASS`/`FAIL` and evidence per check.

Until then, BLK-006 remains **BLOCKED_BY_OWNER**.

---

## Phase J re-review (2026-12-13)

Static re-review of `supabase/functions/account-deletion/index.ts` confirms the
security gates are present in code: bearer-token authentication, caller must
equal the requested `userId`, password re-authentication through a throwaway
anon client, service-role cleanup RPC, auth-user deletion, storage cleanup and
session revocation. No weakening was introduced by Phase J.

Execution remains **BLOCKED**: no disposable staging account exists and the
production probe accounts must not be deleted. No PASS is claimed from code
inspection alone.
