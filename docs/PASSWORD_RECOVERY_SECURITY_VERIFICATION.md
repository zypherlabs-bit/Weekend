# Weekend — Password Recovery Security Verification

**Date:** 2026-12-21  
**Project:** `ocypgybqfushqfzisnvs` (production — read-only inspection only)  
**Note:** Security controls below are verified **in local source code** unless explicitly marked live-verified. Live production database/function verification is **BLOCKED** until migrations `049–051`, the 5 Edge Functions, and encryption secrets are deployed with owner authorization.

## Security Control Audit

| Control | Implementation | Local Code Verdict | Live Production Verdict |
|---|---|---|---|
| **Encryption at rest (TOTP & device keys)** | AES-GCM with 12-byte random IV via `importAesGcmKey()` decoding base64 to exact 16/24/32 bytes (`_shared/recovery_crypto.ts`). Plaintext never logged; TOTP secret returned once at enrolment. | PASS (Node v26 verified round-trip, tamper rejection, invalid-key rejection) | FAIL (secrets not set) |
| **TOTP correctness & skew** | RFC 6238 / HOTP RFC 4226 SHA-1, 6 digits, 30s period, `±1` step skew, constant-time string comparison. | PASS (all 6 RFC 6238 Appendix B vectors verified in Node v26) | NOT TESTED |
| **TOTP replay protection** | `last_used_totp_step` strictly greater than prior consumed step via atomic conditional `UPDATE` in `password-recovery-verify`, `authenticator` (`verify-enroll` and `disable`). | PASS (code-verified; fixed race in `authenticator`) | NOT TESTED |
| **Passkey token claim verification** | `userClient.auth.getUser()` verifies signature; checks `user.id === challenge.user_id`, `user.is_anonymous !== true`, `amr` contains `passkey` or `webauthn`, `iat` within `[createdAt - 60s, now + 60s]`, plus unique `evidence_used_hash` preventing cross-challenge replay inside the 60s window. | PASS (code-verified; migration 051 unique index) | BLOCKED (RP domain & device) |
| **Trusted-device cryptographic proof** | 256-bit CSPRNG key stored in `FlutterSecureStorage` (`encryptedSharedPreferences` / Keychain `first_unlock_this_device`); HMAC-SHA256 over `challengeId:timestamp`; checks `user_id`, `is_active`, `revoked_at IS NULL`, `expires_at`, and timestamp freshness. | PASS (unit tests pass in `trusted_device_service_test.dart`) | NOT TESTED |
| **Trusted-device registration gate** | `hasStrongAuth()` requires AAL2 if account has verified native MFA factors; **fixed fail-open bug** when `mfa.listFactors()` errors. | PASS | NOT TESTED |
| **Method binding** | `ch.method !== method` rejected through atomic `fail()` path; prevents satisfying a challenge issued for one method using another. | PASS | NOT TESTED |
| **Account / factor enumeration resistance** | `password-recovery-start` returns neutral shape for unknown accounts; **fixed `no_factor` oracle** in `password-recovery-verify` to return generic `'Invalid or expired code.'`. | PASS | NOT TESTED |
| **Atomic rate limiting & lockout** | `recovery_rate_limit_hit()` atomic SQL upsert (fails closed with 503): 5/15m on start, 30/15m per IP on verify & complete, 5/15m per user on authenticator `enroll`/`verify-enroll`/`disable`. `record_password_recovery_failure()` locks challenge after 5 failed attempts for 1 hour. | PASS | NOT TESTED |
| **Single-use reset token** | 256-bit CSPRNG hex token (upgraded from UUIDv4), stored as SHA-256 hash; claimed atomically by `claim_password_recovery_reset()` (`completed_at IS NULL`), released only if `updateUserById` fails, and `reset_token_hash` scrubbed to `NULL` on completion. | PASS | NOT TESTED |
| **Database RLS & grants** | Migrations `050` + `051` revoke all `anon` and `authenticated` privileges on all 5 recovery tables and all privileged helper RPCs (`service_role` only). | PASS (source-verified) | FAIL (not applied) |
| **Session revocation** | `password-recovery-complete` calls service-role `public.revoke_user_sessions(userId)` RPC (migration `051`) deleting `auth.refresh_tokens` and `auth.sessions`; reports `sessionsRevoked` honestly. Replaces non-existent `admin.signOutAllSessions`. | PASS (source-verified) | NOT TESTED |
| **Password policy consistency** | Shared `validateStrongPassword()` (10–128 chars, 3/4 character classes, common-password list) across `NewPasswordScreen`, `ResetPasswordScreen`, and `password-recovery-complete`. | PASS | NOT TESTED |
| **In-memory state isolation** | Reset token never written to disk or URL; `RecoveryNotifier` clears stale `challengeId`, `resetToken`, and `method` on account switch, new attempt, cancel, completion, and failed verify. | PASS (unit-tested) | NOT TESTED |
| **Audit logging safety** | Bounded event names and reason codes in `password_recovery_audit`; no emails, passwords, OTPs, TOTP secrets, private keys, or stack traces recorded. | PASS | NOT TESTED |
| **Retired passkey stubs** | `passkey-authenticate` and `passkey-register` are hard-disabled 410 stubs and are **not** deployed in production. | PASS | PASS |
| **No secrets in client code / logs** | Verified no embedded secrets in modified Dart or TS files; production secret values never inspected or printed. | PASS | PASS (names only checked) |

## Remaining Security Verification Items (Require Live Environment)

1. Execute `supabase/migrations/049`, `050`, and `051` against a real Postgres instance and verify `has_table_privilege` / `has_function_privilege` deny `anon` and `authenticated` and allow `service_role`.
2. Confirm `auth.sessions` / `auth.refresh_tokens` deletion inside `public.revoke_user_sessions()` succeeds under hosted Supabase `postgres` role permissions (if `insufficient_privilege`, function returns `false` honestly and an alternative GoTrue Admin API strategy must be enabled).
3. Run concurrent race tests for `recovery_rate_limit_hit`, `record_password_recovery_failure`, `claim_password_recovery_reset`, TOTP `last_used_totp_step`, and passkey `evidence_used_hash` against live Postgres.
4. Verify actual GoTrue passkey session `amr` claim shape (`method: "passkey"` vs `"webauthn"`) and `session_id` claim on a real Android device once RP domain is live.
5. Run `deno test` and `deno check` in CI or a host with Deno installed.
