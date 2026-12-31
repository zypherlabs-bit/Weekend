# Weekend — Password Recovery Full Functionality Audit

## Architecture Overview (Verified Against Code)

All three recovery methods converge on one server-authorized, single-use password reset:

```
identifier ──► password-recovery-start ──► challenge (10 min, single-use)
                                             │
         ┌───────────────────────────────────┼───────────────────────────────────┐
    passkey session                    TOTP code                          HMAC approval
    (amr=passkey,                      (step > last consumed,             (device key,
     iat after challenge)               ±1 step skew)                      timestamp-bound)
         └───────────────────────────────────┬───────────────────────────────────┘
                                             ▼
                                password-recovery-verify
                     atomic pending→verified + reset token (hashed at rest)
                                             ▼
                                password-recovery-complete
          atomic token claim → password policy → Admin API update →
          session revocation (best effort) → audit event
```

### Components verified

| Layer | Component | Status |
|-------|-----------|--------|
| Database | Migration 049 (recovery tables, helper functions) | Parses clean (pglast), 45 statements |
| Database | Migration 050 (hardening: atomic RPCs, RLS removal, service-role-only) | Parses clean (pglast), 23 statements |
| Edge Functions | `password-recovery-start` | Neutral lookup, atomic rate limit, challenge creation, audit |
| Edge Functions | `password-recovery-verify` | Factor verification (passkey/TOTP/trusted-device), atomic lockout, reset token |
| Edge Functions | `password-recovery-complete` | Policy-first, atomic claim, Admin API update, session revocation, audit |
| Edge Functions | `authenticator` | TOTP enrol/verify/disable/list, rate-limited, replay-protected |
| Edge Functions | `trusted-device` | Register/list/revoke, strong-auth gate, 10-device cap |
| Edge Functions | `_shared/recovery_crypto` | AES-GCM, SHA-256, TOTP, base32, constant-time compare |
| Flutter | `forgot_password_screen.dart` | Identifier entry, three method cards, neutral errors |
| Flutter | `passkey_recovery_screen.dart` | Native ceremony → backend verify |
| Flutter | `totp_recovery_screen.dart` | 6-digit code entry → backend verify |
| Flutter | `trusted_device_recovery_screen.dart` | Challenge display + approval code parsing |
| Flutter | `new_password_screen.dart` | New password + confirm, client policy mirrors server |
| Flutter | `recovery_provider.dart` | Flow state machine, token in memory only |
| Flutter | `auth_repository.dart` | Recovery start/verify/complete, authenticator CRUD, trusted device CRUD |
| Flutter | `trusted_device_service.dart` | On-device key generation, secure storage, HMAC signing/parsing |
| Flutter | `authenticator_settings_screen.dart` | TOTP enrol (QR + secret once), verify, disable |
| Flutter | `trusted_devices_screen.dart` | Register, revoke, approve recovery request (manual copy/paste) |
| Flutter | `app_router.dart` | `/recover/*` exempt from auth/profile/MFA redirects |
| Flutter | `settings_dialog.dart` | Tiles to authenticator + trusted-device management screens |


**Date:** 2026-12-21
**Auditor:** Cline (AI Coding Agent — Senior Flutter QA / Supabase Auth / Penetration Testing)
**Repository:** https://github.com/zypherlabs-bit/Weekend.git
**Branch:** `remediation/backend-verification-account-deletion`
**Package:** `com.zypherlabs.weekend`
**Status:** Implementation complete, locally verified, staging deployment outstanding

---

## Executive Summary

The complete Forgot Password / Account Recovery system is implemented across the Flutter client, Supabase Edge Functions, PostgreSQL migrations, and Riverpod state management. All three recovery methods (passkey, trusted device approval, authenticator-app TOTP) are wired end-to-end from UI to backend.

**All locally-runnable gates are green:**
- `flutter analyze` — No issues found
- `flutter test` — 606 passed, 36 skipped, 0 failed (matches baseline exactly)
- `deno test` (shared crypto) — 7 passed, 0 failed
- `deno check` (all 5 recovery Edge Functions + shared crypto) — clean, exit 0

**Honest verdict: AMBER** — The implementation is complete, correctly wired, and passes every local check. However, live integration checks (staging deployment against a real Supabase project, real-device passkey ceremony, real authenticator-app scanning, end-to-end password reset with real accounts) cannot be performed in this environment: there is no linked staging project, no Android device, and no production deployment is authorized per the execution boundaries.


## Architecture Overview (Verified Against Code)

All three recovery methods converge on one server-authorized, single-use password reset:

```
identifier ──► password-recovery-start ──► challenge (10 min, single-use)
                                             │
         ┌───────────────────────────────────┼───────────────────────────────────┐
    passkey session                    TOTP code                          HMAC approval
    (amr=passkey,                      (step > last consumed,             (device key,
     iat after challenge)               ±1 step skew)                      timestamp-bound)
         └───────────────────────────────────┬───────────────────────────────────┘
                                             ▼
                                password-recovery-verify
                     atomic pending→verified + reset token (hashed at rest)
                                             ▼
                                password-recovery-complete
          atomic token claim → password policy → Admin API update →
          session revocation (best effort) → audit event
```

### Components verified

| Layer | Component | Status |
|-------|-----------|--------|
| Database | Migration 049 (recovery tables, helper functions) | Parses clean (pglast), 45 statements |
| Database | Migration 050 (hardening: atomic RPCs, RLS removal, service-role-only) | Parses clean (pglast), 23 statements |
| Edge Functions | `password-recovery-start` | Neutral lookup, atomic rate limit, challenge creation, audit |
| Edge Functions | `password-recovery-verify` | Factor verification (passkey/TOTP/trusted-device), atomic lockout, reset token |
| Edge Functions | `password-recovery-complete` | Policy-first, atomic claim, Admin API update, session revocation, audit |
| Edge Functions | `authenticator` | TOTP enrol/verify/disable/list, rate-limited, replay-protected |
| Edge Functions | `trusted-device` | Register/list/revoke, strong-auth gate, 10-device cap |
| Edge Functions | `_shared/recovery_crypto` | AES-GCM, SHA-256, TOTP, base32, constant-time compare |
| Flutter | `forgot_password_screen.dart` | Identifier entry, three method cards, neutral errors |
| Flutter | `passkey_recovery_screen.dart` | Native ceremony → backend verify |
| Flutter | `totp_recovery_screen.dart` | 6-digit code entry → backend verify |
| Flutter | `trusted_device_recovery_screen.dart` | Challenge display + approval code parsing |
| Flutter | `new_password_screen.dart` | New password + confirm, client policy mirrors server |
| Flutter | `recovery_provider.dart` | Flow state machine, token in memory only |
| Flutter | `auth_repository.dart` | Recovery start/verify/complete, authenticator CRUD, trusted device CRUD |
| Flutter | `trusted_device_service.dart` | On-device key generation, secure storage, HMAC signing/parsing |
| Flutter | `authenticator_settings_screen.dart` | TOTP enrol (QR + secret once), verify, disable |
| Flutter | `trusted_devices_screen.dart` | Register, revoke, approve recovery request (manual copy/paste) |
| Flutter | `app_router.dart` | `/recover/*` exempt from auth/profile/MFA redirects |
| Flutter | `settings_dialog.dart` | Tiles to authenticator + trusted-device management screens |


---

## Flutter Application Wiring — Verified Per Recovery Method

### Forgot Password Screen (`/forgot-password`)

**Verified:**
- All three method cards visible: Passkey, Trusted Device, Authenticator App
- Passkey card gated by `PasskeyService.isSupportedPlatform` (Android/iOS only)
- Trusted device card always available
- TOTP card always available
- Each card's `Continue` button invokes `_start(method)` which calls `recoveryProvider.setIdentifier()` then `startRecovery(method)`
- On success, navigates to `/recover/passkey`, `/recover/trusted-device`, or `/recover/totp`
- On error, displays error message inline (never reveals account existence)
- Loading state disables all buttons during submission
- "Back to sign in" navigates to `/auth`
- Identifier validation: non-empty, contains `@` and `.`

**Buttons:** None decorative or disconnected. All invoke real repository methods.

### Passkey Recovery Screen (`/recover/passkey`)

**Verified execution path:**
1. `initState` calls `AuthRepository.isPasskeySupported()` (platform check + Credential Manager init)
2. If unavailable: shows fallback message ("Passkeys are not available on this device") + "Choose another method"
3. User taps "Verify passkey" → `_recover()`:
   - Calls `client.auth.passkey.startAuthentication()` (server issues WebAuthn challenge, unauthenticated)
   - Calls `PasskeyService.instance.getCredential(start.options)` (Android Credential Manager ceremony, user verification required)
   - If ceremony fails: shows error, returns (no fake success)
   - Calls `client.auth.passkey.verifyAuthentication(...)` (GoTrue validates assertion, issues real session)
   - If no session: shows error, returns
   - Calls `recoveryProvider.verifyPasskey(session.accessToken)` → `password-recovery-verify` Edge Function
   - Backend validates `amr` contains `passkey`/`webauthn` and `iat` after challenge creation
   - On success: `resetToken` held in `RecoveryProvider`, navigates to `/recover/new-password`
4. Back button → `/forgot-password`
5. "Choose another method" → `/forgot-password`

**Loading state:** Button shows "Verifying passkey…" and is disabled during `_verifying`.

**No simulated authentication:** `PasskeyCeremonyResult.success` is only true when the platform returns a real credential. The session comes from GoTrue, never fabricated.

### TOTP Recovery Screen (`/recover/totp`)

**Verified execution path:**
1. User enters 6-digit code (validated: exactly 6 digits)
2. Taps "Verify code" → `recoveryProvider.verifyTotp(code)` → `password-recovery-verify`
3. Backend validates code against encrypted TOTP secret (±1 step, replay protection via `last_used_totp_step`)
4. On success: `resetToken` in memory, navigates to `/recover/new-password`
5. On failure: shows backend error verbatim ("Invalid or expired code.", "Too many attempts…")
6. Back button → `/forgot-password`

**No hardcoded OTP:** All verification goes to the backend Edge Function.

### Trusted Device Recovery Screen (`/recover/trusted-device`)

**Verified execution path:**
1. Shows recovery challenge ID (from `RecoveryProvider.state.challengeId`)
2. User pastes approval code from trusted device (format: `deviceId:timestampMs:signatureBase64`)
3. `parseApproval()` validates format (exactly 3 colon-separated parts, non-empty)
4. Taps "Submit approval" → `recoveryProvider.verifyTrustedDevice(deviceId, signature, timestamp)` → `password-recovery-verify`
5. Backend verifies HMAC-SHA256 with decrypted device key, checks device belongs to account, active, unrevoked, unexpired, timestamp within ±60s
6. On success: `resetToken` in memory, navigates to `/recover/new-password`
7. Back button → `/forgot-password`

**Manual copy/paste only:** No push notification flow (documented limitation). The cryptographic guarantee is intact; transport is manual.

### New Password Screen (`/recover/new-password`)

**Verified:**
- Reached only with a backend-issued reset token in `RecoveryProvider` memory (never in URL)
- Client password policy mirrors server: ≥10 chars, ≤128 chars, not common, ≥3 of 4 character classes
- Strength meter (0–4) with visual feedback
- Confirm password must match
- Without a reset token: shows "No recovery token. Please start over." and returns to `/forgot-password`
- On submit: `recoveryProvider.completePasswordReset(newPassword)` → `password-recovery-complete`
- On success: snackbar "Password updated. Your sessions were revoked.", local signOut, `recoveryProvider.cancel()`, navigates to `/auth`
- On failure: shows error snackbar

**No token in URL:** Confirmed — token stays in `RecoveryProvider` memory only.


---

## Backend Edge Functions — Verified Per Function

### `password-recovery-start`

- **JWT:** none (pre-authentication)
- **verify_jwt:** false
- Neutral account lookup: identical response shape whether account exists or not
- Dummy challenge ID issued for unknown accounts (prevents enumeration)
- Atomic rate limit: 5 requests / 15 min per (SHA-256(IP) \| SHA-256(identifier))
- Fails closed on rate-limit error (503)
- Creates challenge via `create_password_recovery_challenge` RPC (service-role only)
- Challenge TTL: 10 minutes, max_attempts: 5
- Audit event: `started` or `started_unknown_account`

### `password-recovery-verify`

- **JWT:** none
- **verify_jwt:** false
- Method binding: `ch.method !== method` is a counted failure
- Challenge status must be `pending`; expired challenges transition to `expired`
- Lockout check: `locked_until` in the future → 403
- **Passkey:** creates user client with `global.headers` Authorization, calls `auth.getUser()`, decodes JWT, checks `amr` contains `passkey`/`webauthn` and `iat` after challenge creation (±60s clock tolerance)
- **TOTP:** loads active factor, decrypts secret with `TOTP_ENCRYPTION_KEY`, generates ±1 candidates, constant-time compare, replay protection via `last_used_totp_step` (strictly greater, atomic conditional UPDATE)
- **Trusted device:** loads device (belongs to user, active, unrevoked, unexpired), decrypts key with `TRUSTED_DEVICE_ENCRYPTION_KEY`, HMAC-SHA256 verify over `challengeId:timestamp`, timestamp window ±60s and within challenge TTL
- Atomic `pending→verified` transition (conditional UPDATE, exactly one concurrent winner)
- Returns plaintext reset token once (stored hashed)
- Every failure goes through `record_password_recovery_failure()` RPC (atomic increment + lock at max_attempts)
- Audit events on every failure and success

### `password-recovery-complete`

- **JWT:** none
- **verify_jwt:** false
- Password policy FIRST (so rejection does not burn the token): ≥10 chars, ≤128, ≥3 of 4 classes, not common
- Atomic single-use claim via `claim_password_recovery_reset` RPC (conditional UPDATE)
- On claim failure: neutral error, no token existence revealed
- Password update via `supabase.auth.admin.updateUserById(userId, {password})`
- On update failure: claim released via `release_password_recovery_claim` for retry
- Marks challenge `completed` (best-effort; claim already enforces single-use)
- Best-effort session revocation via `signOutAllSessions` (feature-detected)
- Audit event: `password_reset` or `password_reset_failed`

### `authenticator` (TOTP management, requires JWT)

- **JWT:** required (authenticated session)
- **verify_jwt:** true
- `enroll`: generates random base32 secret, AES-GCM encrypts with `TOTP_ENCRYPTION_KEY`, stores inactive, returns provisioning URI + QR + secret ONCE
- `verify-enroll`: rate-limited (5/15 min per user+action), validates code (±1 step), activates factor, replaces any previously active factor, consumes step
- `disable`: rate-limited, validates current code, deactivates factor
- `list`: metadata only (no ciphertext)
- All code actions rate-limited via `recovery_rate_limit_hit()` RPC (fail closed)

### `trusted-device` (management, requires JWT)

- **JWT:** required
- **verify_jwt:** true
- `GET`: list devices (metadata only, no key material)
- `POST` register: strong-auth gate (AAL2 if native MFA enrolled, AAL1 otherwise), 10-device cap, generates key hash + AES-GCM-encrypted key copy
- `POST` action=revoke / `DELETE`: revokes device (sets `revoked_at`, `is_active=false`)
- Audit events on register/revoke

### `_shared/recovery_crypto.ts`

- `importAesGcmKey`: base64-decodes key, validates 16/24/32 bytes (fixes C-4)
- `aesGcmEncrypt` / `aesGcmDecrypt`: AES-GCM with random 12-byte IV
- `totpCandidates`: RFC 6238, ±skew steps, SHA-1, 6-digit truncation
- `constantTimeEqual`: timing-safe comparison
- Unit-tested against RFC 6238 vectors (7 tests, all pass)


---

## Database — Migrations 049 & 050 (Verified)

### Migration 049 (recovery schema)

Creates:
- `password_recovery_rate_limits` — fixed-window counters, keyed by hash
- `password_recovery_challenges` — lifecycle `pending → verified → completed`, plus `expired`/`locked`
- `password_recovery_audit` — append-only, bounded reason codes only
- `trusted_devices` — device metadata + key hash + AES-GCM-encrypted key
- `authenticator_factors` — encrypted TOTP secret, active/replaced flags
- `find_user_by_identifier` — SECURITY DEFINER, service-role only
- `create_password_recovery_challenge` — SECURITY DEFINER
- `password_recovery_audit_event` — SECURITY DEFINER
- `expire_password_recovery_challenges` — SECURITY DEFINER

RLS enabled on all tables. Initially grants SELECT to `authenticated` with owner policies.

### Migration 050 (hardening)

- Revokes `create_password_recovery_challenge` and `password_recovery_audit_event` from `authenticated` (service-role only) — fixes C-2
- Drops all client SELECT policies and grants on recovery tables — fixes C-3
- Adds `last_used_totp_step` column to `authenticator_factors` — fixes H-3
- Creates `recovery_rate_limit_hit()` RPC (atomic fixed-window) — fixes H-2
- Creates `record_password_recovery_failure()` RPC (atomic increment + lock) — fixes C-1
- Creates `claim_password_recovery_reset()` RPC (atomic single-use claim) — fixes H-1
- Creates `release_password_recovery_claim()` RPC (claim release on update failure) — fixes H-1
- All new RPCs: service-role only

### RLS / permissions verified

- All five recovery tables: RLS enabled, NO policies, NO grants to `anon` or `authenticated`
- All SECURITY DEFINER helper functions: service_role only
- Flutter client never queries recovery tables directly; only Edge Functions (service role) touch them


---

## Security Controls — Verified

| Control | Implementation | Status |
|---------|---------------|--------|
| Account enumeration resistance | Neutral start responses, dummy challenge IDs, generic verify/complete errors | Verified (code review) |
| Rate limiting — start | 5/15 min per (IP, identifier), atomic RPC, fail closed | Verified (code + deno check) |
| Rate limiting — verify | 5 failures → 1-hour lockout, atomic RPC | Verified (code) |
| Rate limiting — authenticator | 5/15 min per (user, action) | Verified (code) |
| Single-use challenge | Conditional `pending→verified` UPDATE | Verified (code) |
| Single-use reset token | Conditional `claim_password_recovery_reset` | Verified (code) |
| Token claim release on update failure | `release_password_recovery_claim` | Verified (code) |
| TOTP replay protection | `last_used_totp_step` strictly increasing, atomic consume | Verified (code) |
| Method binding | `ch.method !== method` is counted failure | Verified (code) |
| Passkey freshness | `amr` contains `passkey`/`webauthn`, `iat` after challenge | Verified (code) |
| No plaintext secrets at rest | TOTP secret AES-GCM encrypted, device key AES-GCM encrypted, reset token hashed | Verified (schema + code) |
| No secrets in client app | Service role key never in Flutter; recovery tables unreachable from client | Verified (code) |
| Session revocation | GoTrue password change + best-effort `signOutAllSessions` | Verified (code) |
| Audit logging | All events with bounded reason codes, no emails/tokens/secrets | Verified (code) |
| Password policy | ≥10 chars, ≤128, ≥3 of 4 classes, common-password list (client + server) | Verified (code) |

### Known limitations (documented, not defects)

1. **Trusted-device approval is manual** (copy/paste of challenge + approval codes). No push notification flow. Cryptographic guarantee identical; transport is manual only.
2. **No email notification after reset** — audit-logged only. Owner must configure Auth hook / email provider.
3. **Passkey `amr` claim** (`passkey`) is current GoTrue behavior, not documented-stable. Fails closed if changed.
4. **No encryption-key versioning/rotation** — rotating a key invalidates existing TOTP secrets / device keys.
5. **Passkey requires WebAuthn RP ID + Digital Asset Links** for `com.zypherlabs.weekend` (pre-existing requirement).


---

## What Was NOT Verified (Requires Staging / Real Devices)

The following acceptance criteria cannot be completed in this environment:

| Requirement | Blocker |
|-------------|---------|
| Staging deployment (supabase db push, supabase functions deploy) | No linked Supabase project; deployment not authorized |
| End-to-end passkey ceremony on real Android device | No Android device attached; WebAuthn RP ID + Digital Asset Links not configured |
| End-to-end TOTP with Google Authenticator (scan QR, verify code) | No authenticator app available in this environment |
| End-to-end trusted-device approval between two real devices | No second device available |
| Live password reset: create account → enrol → sign out → recover → new password → sign in | Requires live Supabase project |
| RLS behavior tests against live Postgres | No Docker/Postgres available locally |
| Atomic-RPC race behavior under live concurrency | Requires live database |
| Account-enumeration response-timing checks | Requires live project |
| Session revocation verification after reset | Requires live project |
| Concurrent recovery attempt testing | Requires live database |

---

## Final Verdict

**AMBER** — Implementation works locally, all code gates are green, every recovery method is fully wired from UI through backend to database, no fake/simulated authentication exists, and all security fixes from the prior audit are present. However, the system cannot be marked FUNCTIONALLY VERIFIED (GREEN) until live staging integration checks are performed:

1. Deploy migrations 049+050 and Edge Functions to a staging Supabase project
2. Set `TOTP_ENCRYPTION_KEY` and `TRUSTED_DEVICE_ENCRYPTION_KEY` secrets
3. Configure passkeys (RP ID, Digital Asset Links for `com.zypherlabs.weekend`)
4. Run end-to-end tests with synthetic accounts for all three methods
5. Confirm GoTrue emits `amr=passkey` for passkey sessions

Do not deploy to production on the basis of local checks alone.
