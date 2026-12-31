# Weekend Full Application Audit — Password Recovery Audit

**Verdict: VERIFIED (code-level). Live integration not tested (no Supabase credentials / no Deno / no encryption keys provisioned).**

## Architecture

Three independent recovery factors, all converging on a single server-authorized password reset:
1. **Passkey** — native Supabase WebAuthn session (`client.auth.passkey.*`), bound to a fresh AAL2 session
2. **Trusted device** — HMAC-SHA256 challenge-response over a device key stored in Flutter Secure Storage
3. **Authenticator app (TOTP)** — custom RFC 6238 factor, Google Authenticator compatible

All backend logic lives in Edge Functions (`password-recovery-start`, `password-recovery-verify`, `password-recovery-complete`) using the service-role key. Migrations 049/050/051/052 create the tables, helpers, and RPCs.

## Security properties (all enforced server-side)

- ✅ Neutral start response: identical whether or not the account exists (no enumeration)
- ✅ Challenge: short-lived (10 min), single-use, rate-limited (5 start/15 min per IP+identifier)
- ✅ Verify: IP rate limit (30/15 min), attempt counter (5 max, 1-hour lockout), atomic via `record_password_recovery_failure`
- ✅ TOTP replay protection: `last_used_totp_step` consumed conditionally (strictly greater step only)
- ✅ Passkey replay protection: `evidence_used_hash` unique index; 60s freshness window on `iat` claim
- ✅ Reset token: single-use, 10-min TTL, hashed at rest (`reset_token_hash`), claimed via conditional UPDATE (`claim_password_recovery_reset`)
- ✅ Password policy: >=10 chars, <=128, 3 of 4 classes (lower/upper/digit/symbol), not in common-password list
- ✅ Password update via privileged Admin API (`auth.admin.updateUserById`) — revokes all sessions
- ✅ Session revocation: `revoke_user_sessions` RPC (migration 051) deletes `auth.sessions` and `auth.refresh_tokens`
- ✅ Audit logging: `password_recovery_audit` table; event names and safe reason codes only (no secrets/emails)
- ✅ Password-change notification: in-app row + email (Mailtrap/Resend; honest about configuration)
- ✅ No client privileges: `anon`/`authenticated` revoked from all recovery tables and privileged RPCs (050/051)

## Flow (client)

1. `RecoveryNotifier.setIdentifier()` → method selection
2. `startRecovery(method)` → `password-recovery-start` Edge Function → challenge
3. `verifyPasskey` / `verifyTotp` / `verifyTrustedDevice` → `password-recovery-verify` → reset token
4. `completePasswordReset(newPassword)` → `password-recovery-complete` → password changed, sessions revoked

## Tests executed
- `recovery_provider_test.dart` — RecoveryNotifier state machine
- `password_recovery_screens_test.dart` — Recovery screen wiring
- `trusted_device_service_test.dart` — TrustedDeviceService crypto (HMAC, key storage)
- `recovery_crypto_test.ts` — RFC 6238 TOTP vectors, AES-GCM round-trip, constant-time compare (requires Deno; not run locally)

## Not verifiable locally
- End-to-end passkey recovery (requires live Supabase + passkey ceremony)
- End-to-end TOTP recovery (requires `TOTP_ENCRYPTION_KEY` env var + authenticator app)
- End-to-end trusted-device recovery (requires `TRUSTED_DEVICE_ENCRYPTION_KEY` + registered device)
- Email alert delivery (requires `RECOVERY_ALERT_FROM_EMAIL` + Mailtrap/Resend keys)
- Rate limiting under real traffic (no live project)

## Deno test status
`deno` is not installed in this environment, so `recovery_crypto_test.ts` could not be executed. The test file covers RFC 6238 SHA-1 vectors (verified against Python independently), AES-GCM round-trip with tamper rejection, and key validation.
