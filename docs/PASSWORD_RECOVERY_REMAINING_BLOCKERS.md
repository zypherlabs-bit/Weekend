# Weekend — Password Recovery Remaining Blockers

**Date:** 2026-12-21
**Auditor:** Cline (AI Coding Agent — Senior Flutter QA / Supabase Auth / Penetration Testing)
**Branch:** `remediation/backend-verification-account-deletion`
**Overall Verdict: AMBER**

---

## Summary

The implementation is complete and all locally-runnable checks pass. However, the system cannot be marked FUNCTIONALLY VERIFIED (GREEN) until the following blockers are resolved. All blockers require a live Supabase staging project and/or physical devices, neither of which is available in this environment.

Per the strict execution boundaries, no production deployment, no staging deployment, no migration application to production, and no DNS/Auth configuration changes are permitted.


---

## Blocker List

### B-1: No Staging Supabase Project (BLOCKS ALL live integration tests)

**Severity:** Critical
**Affects:** All three recovery methods (passkey, trusted device, TOTP)
**Root cause:** No `supabase link` project reference configured; no deployment authorized.

**What cannot be tested:**
- Migration replay (049 + 050) against live Postgres
- RLS policy enforcement against live database
- Atomic RPC race behavior under live concurrency
- Edge Function invocation against real Supabase infrastructure
- End-to-end password reset: create account → enrol → sign out → recover → new password → sign in
- Session revocation verification after reset
- Account-enumeration response-timing checks
- GoTrue `amr=passkey` claim confirmation

**Required to unblock:**
1. Owner provisions an isolated staging Supabase project
2. `supabase link --project-ref <staging-ref>`
3. `supabase db push` (applies 049 then 050)
4. Generate and set `TOTP_ENCRYPTION_KEY` and `TRUSTED_DEVICE_ENCRYPTION_KEY` secrets
5. `supabase functions deploy password-recovery-start password-recovery-verify password-recovery-complete authenticator trusted-device`
6. Configure passkeys: enable in Auth → Providers → Passkeys, set WebAuthn RP ID
7. Publish Digital Asset Links at `https://<rp-id>/.well-known/assetlinks.json` naming `com.zypherlabs.weekend` + certificate fingerprint

### B-2: No Physical Android Device (BLOCKS passkey end-to-end)

**Severity:** Critical for passkey certification
**Affects:** Passkey recovery
**Root cause:** No Android device attached to this workstation. Emulator-only results are explicitly insufficient per the requirements.

**What cannot be tested:**
- Real Android Credential Manager passkey ceremony (fingerprint/face/PIN)
- Digital Asset Links verification on a real device
- Application signing certificate fingerprint matching
- Passkey enrolment and recovery on physical hardware

**Required to unblock:**
- Physical Android device (Android 13+, Google Play services, screen lock enrolled)
- Staging project with passkeys enabled and RP ID configured
- Digital Asset Links published for the staging RP ID

### B-3: No Authenticator App Available (BLOCKS TOTP end-to-end)

**Severity:** Critical for TOTP certification
**Affects:** Authenticator app recovery
**Root cause:** No Google Authenticator, Authy, or Microsoft Authenticator available in this environment.

**What cannot be tested:**
- Scanning the QR code with a real authenticator app
- TOTP code generation and verification end-to-end
- Clock-skew handling with a real device clock
- Lockout after 5 failed attempts against a live project

**Required to unblock:**
- A real TOTP authenticator app (Google Authenticator, Authy, Microsoft Authenticator, etc.)
- Staging project with TOTP_ENCRYPTION_KEY set and authenticator Edge Function deployed

### B-4: No Second Device for Trusted Device Testing (BLOCKS cross-device approval)

**Severity:** High
**Affects:** Trusted device approval
**Root cause:** Only one development environment available; trusted-device approval requires a second enrolled device.

**What cannot be tested:**
- Cross-device approval flow (start recovery on device A, approve on device B)
- Device revocation and re-registration
- Expired device rejection against live server


### B-6: No Email Notification After Reset (Documented limitation, not a blocker for AMBER)

**Severity:** Medium
**Affects:** Post-reset owner notification
**Root cause:** The Edge Functions audit-log the reset but do not send email. Owner notification relies on project email/Auth-hook configuration.

**Required to unblock (owner decision):**
- Configure Supabase Auth hook, custom SMTP, or transactional email provider
- Or accept audit-trail-only notification

---

## Acceptance Condition Status

The final acceptance condition requires each method to independently complete:

> Open app → Forgot Password → Select recovery method → Verify identity → Authorize password reset → Set new password → Successfully log in using the new password.

| Step | Passkey | Trusted Device | TOTP |
|------|---------|----------------|------|
| Open app | PASS (local) | PASS (local) | PASS (local) |
| Forgot Password screen | PASS | PASS | PASS |
| Select recovery method | PASS | PASS | PASS |
| Verify identity | NOT TESTED (no device) | NOT TESTED (no second device) | NOT TESTED (no authenticator app) |
| Authorize password reset | NOT TESTED | NOT TESTED | NOT TESTED |
| Set new password | NOT TESTED | NOT TESTED | NOT TESTED |
| Log in with new password | NOT TESTED | NOT TESTED | NOT TESTED |

---

## What Is Verified (Local Gates, All Green)

| Check | Result |
|-------|--------|
| `flutter analyze` | No issues found |
| `flutter test` | 606 passed, 36 skipped, 0 failed (baseline match) |
| `deno test` (recovery_crypto) | 7 passed, 0 failed |
| `deno check` (5 Edge Functions + shared crypto) | Clean, exit 0 |
| Code inspection — all 3 methods wired UI→backend→DB | PASS |
| Code inspection — no fake/hardcoded/simulated auth | PASS |
| Code inspection — all security fixes (C-1–C-6, H-1–H-4, M-1–M-7) present | PASS |
| Code inspection — atomic rate limiting, lockout, single-use claims | PASS |
| Code inspection — no secrets in client app | PASS |
| Code inspection — RLS removed from recovery tables | PASS |
| Code inspection — service-role-only RPCs | PASS |

---

## Path to GREEN

To move from AMBER to GREEN, the owner must:

1. Provision an isolated staging Supabase project
2. Apply migrations 049 and 050
3. Deploy all 5 recovery Edge Functions with encryption-key secrets
4. Configure passkeys (RP ID, Digital Asset Links)
5. Run end-to-end tests with synthetic accounts for all three methods
6. Confirm GoTrue `amr=passkey` claim
7. Verify session revocation after reset
8. Confirm audit events exist in `password_recovery_audit`

Do not deploy to production until all blockers are resolved and live integration checks pass.

**Required to unblock:**
- Second Android/iOS device with Weekend installed
- Both devices enrolled as trusted devices against the staging project

### B-5: Passkey `amr` Claim Not Confirmed (BLOCKS passkey verification)

**Severity:** High (fails closed, not insecure)
**Affects:** Passkey recovery verification
**Root cause:** GoTrue's `amr=passkey` claim is current behavior but not documented-stable. Cannot confirm without a live project.

**Risk:** If GoTrue changes the `amr` value, `password-recovery-verify` will fail closed (reject all passkey sessions). The check must be updated to match the actual claim.

**Required to unblock:**
- Staging project with passkeys enabled
- Decode a passkey session's access token and confirm the `amr` method string
- Update `password-recovery-verify/index.ts` allow-list if different from `passkey`/`webauthn`
