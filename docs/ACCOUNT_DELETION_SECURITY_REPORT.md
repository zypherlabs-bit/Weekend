# Account Deletion Security Report — Weekend

**Date:** 2026-12-20 · Scope: mobile + web deletion paths (migration 047,
`account-deletion`, `account-deletion-web`, Flutter UI/provider/repository,
public page). **Status: IMPLEMENTED — deployment + live verification pending.**

## Controls verified in code/local tests

| Area | Control | Evidence |
|---|---|---|
| Identity proof (web) | Password verified server-side via throwaway anon `signInWithPassword`; session always signed out; plaintext never stored/logged | `account-deletion-web` request flow; local lifecycle assertions |
| Identity proof (app) | Caller JWT must equal `userId`; fresh password re-auth with id comparison; phone/OAuth-only accounts refused with support routing (409) | `account-deletion` Step 0 |
| Enumeration resistance | Unknown email ≡ wrong password ≡ malformed input (identical 401 body); status checks return `not_found` for any mismatch | Web handler; local assertion 7 |
| Tokens | 32-byte CSPRNG (`gen_random_bytes`), SHA-256 at rest, single-use atomic consume, TTL enforced in SQL (`confirm_token_expires_at > now()`) | 047; local assertions 2–5, 9 (wrong/replay/expired rejected) |
| Authorisation | All lifecycle RPCs/tables: `service_role` EXECUTE only; anon/authenticated revoked; RLS on, zero client policies | 047 grants; local assertion 10 (anon denied), 11 (RLS) |
| Privilege boundary | SECURITY DEFINER functions pin `search_path` (`public, extensions, pg_temp` etc.); `delete_user_account` keeps self-assertion for authenticated callers, service-role path only via functions | 047; migration 009 |
| Rate limiting | Web: 8/hour per hashed (IP+email) / (IP+reference), advisory-lock serialised, fail-closed on RPC error. Mobile: authenticated + password re-auth required (no RPC limiter — see residual) | `check_deletion_rate_limit`; local assertion 1 (8 pass, 9th denied) |
| Audit without PII | Audit rows: event + bounded safe reason only (≤80 chars, allow-listed codes sanitised in `mark_deletion_result`) | Local assertion 6 |
| Data minimisation | On completion `user_id`/`email_hash`/confirm digest scrubbed; only reference + status digest remain | Local assertion 8 |
| Fail-closed execution | Storage list/remove/depth/cap failures abort before auth deletion; completion recorded only after cleanup+storage+auth succeed | Both functions |
| Idempotency / concurrency | Atomic token consume (row-lock recheck), completed-request short-circuit, auth `not found` = success, idempotent re-walk/re-cleanup | 047 + handlers |
| Secret isolation | Service-role key only in Edge Function env; scan of `lib/`, `docs/pages/`, admin src: no key material, no JWT literals; page config holds only the public HTTPS endpoint | `git grep` scans 2026-12-20 |
| Local device hygiene | Post-deletion: local signOut, secure-storage wipe, memory+disk image-cache clear, device-token revoke attempt | `auth_provider.deleteAccount` |

## Negative tests (local replay DB, PostgreSQL 17)

Wrong confirm token, replayed confirm token, expired confirm token, wrong
status token, unsafe-reason sanitisation, 9th rate-limit hit, anon RPC
execution — all correctly rejected (`047_LIFECYCLE_TESTS_OK`). Cross-account
deletion (403) and wrong-password refusal are covered by the staging suite
`staging_account_deletion_integration_test.dart` (skipped here: no isolated
staging config on this machine — see test report).

## Residual risks / hardening backlog

1. **No AAL2 step-up:** deletion requires fresh password proof but not a TOTP
   step-up for MFA-enrolled accounts. Recommended hardening post-deployment.
2. **Mobile rate limiting:** no per-user RPC limiter on `account-deletion`
   (authenticated + password-gated; Auth itself rate-limits sign-ins).
   Add `check_deletion_rate_limit` keyed by user digest if abuse appears.
3. **Status token has no expiry** (digest retained indefinitely for completed
   checks). Impact is limited to revealing `completed/not_found` for a known
   reference+token pair; consider expiring after counsel-set retention (OA-17).
4. **`x-forwarded-for` trust:** IP used only hashed for rate limiting; behind
   Supabase’s gateway this is the platform-provided value. Spoofing degrades
   limiting granularity, not authorisation.
5. **`CORS *`** (pre-existing across functions): endpoints require credentials
   or tokens and set no credentialed CORS; restrict when a canonical origin
   exists (OA-01).
6. **Popup/app-link caveat:** none — deletion page is plain HTTPS, no app
   reinstall required.

## Verdict

Design + local evidence support the controls above. **Not yet live-verified:**
no production/staging deployment exists to attack-test, so this report does
not claim live penetration results.
