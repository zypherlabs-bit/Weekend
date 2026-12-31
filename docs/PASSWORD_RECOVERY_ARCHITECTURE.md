# Weekend — Password Recovery Architecture

Status: **implemented, not deployed**. No migration or Edge Function in this
document has been applied to any hosted Supabase project by this change.
See `PASSWORD_RECOVERY_SETUP.md` for staging deployment steps and owner
actions, and `PASSWORD_RECOVERY_TEST_REPORT.md` for what was actually
executed.

## Overview

Forgot Password offers exactly three recovery methods. All three converge on
one server-authorized, single-use password reset:

1. **Passkey** — WebAuthn/FIDO2 via Supabase Auth's native passkey API
   (`client.auth.passkey.*`) and Android Credential Manager.
2. **Trusted device approval** — HMAC-SHA256 challenge–response with a
   per-device 256-bit key generated on the approving device.
3. **Authenticator app** — RFC 6238 TOTP (Google Authenticator compatible),
   verified by an Edge Function against an AES-GCM-encrypted secret.

The Flutter client can never change a password on its own authority. Every
step is authorized by the backend:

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

## Components

### Database (migrations 049 + 050)

| Object | Purpose |
|---|---|
| `password_recovery_challenges` | One row per attempt. Lifecycle `pending → verified → completed`, plus `expired`/`locked`. Stores only hashes (identifier, reset token, IP), attempt counter, lockout and expiry timestamps. |
| `password_recovery_audit` | Append-only security events with bounded reason codes (no emails, tokens or secrets). |
| `password_recovery_rate_limits` | Fixed-window counters keyed by SHA-256 of `(IP hash, identifier hash)` or `(user id, action)`. |
| `trusted_devices` | Device metadata + salted key hash + AES-GCM-encrypted device key. |
| `authenticator_factors` | AES-GCM-encrypted TOTP secret, active/replaced flags, `last_used_totp_step` for replay protection. |

SECURITY DEFINER helpers (all `service_role`-only since migration 050):
`find_user_by_identifier`, `create_password_recovery_challenge`,
`password_recovery_audit_event`, `expire_password_recovery_challenges`,
`recovery_rate_limit_hit`, `record_password_recovery_failure`,
`claim_password_recovery_reset`, `release_password_recovery_claim`.

RLS is enabled on all five tables with **no client policies and no client
grants** (migration 050 revoked the owner-SELECT access from 049). The
Flutter client never queries these tables; only the Edge Functions (service
role) touch them.

### Edge Functions (`supabase/functions/`)

| Function | JWT | Role |
|---|---|---|
| `password-recovery-start` | none | Neutral account lookup (identical response whether or not the account exists; a dummy challenge id is issued for unknown accounts), atomic rate limit (5 / 15 min per IP+identifier), challenge creation, audit. |
| `password-recovery-verify` | none | Verifies the factor bound to the challenge: passkey session `amr`/`iat` claims, TOTP step + replay consumption, trusted-device HMAC. Every failure path increments the atomic attempt counter and locks at `max_attempts` (default 5, 1-hour lock). Success atomically moves `pending → verified` and returns the plaintext reset token once (stored hashed). |
| `password-recovery-complete` | none | Password policy first (so a rejection does not burn the token), then atomic single-use claim, Admin API password update, best-effort global session revocation, audit. On update failure the claim is released for retry. |
| `authenticator` | required | Recovery-TOTP management: `enroll` (secret returned once, stored inactive), `verify-enroll` (initial OTP required; replaces any active factor; consumes the step), `disable` (valid current code required), `list` (metadata only). Code-verification actions are rate-limited (5 / 15 min per user+action). |
| `trusted-device` | required | `GET` list (metadata only), register (authenticated; AAL2 required when the account has a verified native MFA factor; max 10 active devices), revoke. |
| `_shared/recovery_crypto.ts` | — | Shared AES-GCM (base64-decoded 32-byte keys), SHA-256, RFC 6238 TOTP, base32, constant-time compare. Unit-tested against RFC vectors. |

Secrets needed by the functions (set as Edge Function secrets, never in the
app): `TOTP_ENCRYPTION_KEY`, `TRUSTED_DEVICE_ENCRYPTION_KEY` — each the
base64 of 32 random bytes (`openssl rand -base64 32`). Rotating a key makes
existing TOTP secrets / device keys unreadable (users must re-enroll /
re-register); there is no key-versioning yet.

### Flutter

| Piece | Role |
|---|---|
| `lib/features/auth/forgot_password_screen.dart` | Entry: identifier + three method cards. |
| `lib/features/auth/passkey_recovery_screen.dart` | Native passkey ceremony → backend verify. |
| `lib/features/auth/totp_recovery_screen.dart` | 6-digit code entry → backend verify. |
| `lib/features/auth/trusted_device_recovery_screen.dart` | Shows the challenge code; parses the approval payload from the trusted device. |
| `lib/features/auth/new_password_screen.dart` | New + confirm password with strength meter; client policy mirrors the server. Reached only with a backend-issued token in memory (never in the URL). |
| `lib/providers/recovery_provider.dart` | Flow state machine (`identifier → verifying → resetPassword → completed`); holds the reset token in memory only. |
| `lib/repositories/auth_repository.dart` | `startRecovery`, `verifyPasskeyRecovery`, `verifyTotpRecovery`, `verifyTrustedDeviceRecovery`, `completePasswordReset`, authenticator enrol/list/disable, trusted-device register/list/revoke. Existing login/registration/passkey/MFA/account-deletion APIs unchanged. |
| `lib/services/trusted_device_service.dart` | Generates the device key (`Random.secure`), stores it in `flutter_secure_storage` keyed by server device id, computes approval HMACs, parses approval payloads. |
| `lib/services/passkey_service.dart` | Pre-existing Android Credential Manager plumbing. |
| `lib/features/settings/authenticator_settings_screen.dart` | Enrol (QR + secret shown once), verify, replace (disable→enrol or enrol→verify replaces), disable. |
| `lib/features/settings/trusted_devices_screen.dart` | Register this device, revoke, and **approve a recovery request** (paste challenge code → approval code). |
| `lib/routing/app_router.dart` | `/recover/*` routes; recovery is exempt from the authenticated→home, profile-setup and native-MFA redirects (a passkey ceremony creates a session mid-flow). |
| `lib/features/settings/settings_dialog.dart` | Tiles linking to both management screens (previously unreachable). |

## Factor details

### Passkey

Registration/management while signed in uses the pre-existing
`AuthRepository.registerPasskey/listPasskeys/deletePasskey` (Supabase native
API; requires passkeys enabled on the project, a WebAuthn RP ID and Digital
Asset Links for `com.zypherlabs.weekend` — see setup doc). Recovery performs
an unauthenticated passkey ceremony; the backend accepts the resulting
session only if the (signature-verified) token's `amr` contains `passkey`
(or `webauthn`) **and** its `iat` is after the challenge was created. A
password session therefore cannot satisfy passkey recovery. RP-ID/origin and
signature validation are performed by GoTrue during the WebAuthn ceremony.

### Trusted device

Registration requires an authenticated session (AAL2 if the account has
native MFA). The device generates a 256-bit key locally; the server stores a
SHA-256 lookup hash and an AES-GCM copy. Approval payload format:
`deviceId:timestampMs:base64(HMAC-SHA256(key, "challengeId:timestampISO"))`.
The server checks the device belongs to the challenged account, is active,
unrevoked and unexpired, the timestamp falls inside the challenge window
(±60 s tolerance), and the HMAC verifies with the decrypted key. Approval is
manual copy/paste between devices (see Limitations).

### Authenticator app

Standard `otpauth://totp/` provisioning (issuer `Weekend`, digits=6,
period=30). The custom factor exists because Supabase Auth MFA is
session-bound and cannot verify a pre-authentication recovery attempt; it is
for **password recovery only** and is distinct from the native login MFA.
Codes are accepted for steps `centre−1 … centre+1`; a matched step must be
strictly greater than `last_used_totp_step`, which is consumed atomically —
the same code cannot be replayed in a second challenge.

## Security controls summary

- Account-enumeration resistance: neutral start responses, dummy challenge
  ids, generic verify/complete errors, audit reasons never returned.
- Rate limits: start 5/15 min per (IP, identifier); verify locks a challenge
  after 5 failures for 1 hour; authenticator management code checks 5/15 min
  per (user, action). All enforced by single atomic SQL updates.
- Single-use guarantees are conditional UPDATEs (`pending→verified`,
  token claim), so concurrent requests cannot both win.
- No plaintext passwords, OTPs, TOTP secrets, device keys or reset tokens at
  rest; secrets never appear in logs (audit uses bounded reason codes).
- No service-role key or privileged credential in the Flutter app; the
  recovery tables are unreachable from the client.
- Password change revokes sessions (GoTrue password update + best-effort
  global sign-out) and is audit-logged. Owner notification relies on the
  project's email/Auth-hook configuration — see Limitations.

## Limitations (honest list)

1. **Trusted-device approval is manual** (copy/paste of challenge and
   approval codes between devices). There is no push-notification approval
   flow; `flutter_local_notifications`/FCM are not wired for this. The
   cryptographic guarantee is identical; only the transport is manual.
2. **Owner notification after reset** is audit-logged but no email is sent by
   these functions. Configure an Auth hook / email provider, or accept the
   audit trail, before production.
3. **Passkey `amr` value** (`passkey`) is empirically emitted by current
   GoTrue but is not yet a documented-stable claim. Staging must confirm it
   (setup doc, step 6); if it changes, `password-recovery-verify` must be
   updated — it fails closed until then.
4. **Same-device approval**: if a device that previously registered a trusted
   key is used while logged out, possession of that key is the factor. The
   intended flow is approval from a second, signed-in device.
5. **No encryption-key versioning/rotation** for TOTP secrets or device keys.
6. Rate-limit and lockout state is per-challenge/per-key in Postgres, not a
   distributed WAF; deploy behind Supabase's platform protections as usual.
7. Legacy email-link reset (`resetPasswordForEmail`, existing
   `/reset-password` screen) still exists for the standard flow; the three
   methods above are additionally available from Forgot Password. The legacy
   path is unchanged.
