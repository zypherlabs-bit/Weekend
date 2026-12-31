# Weekend — Password Recovery Live E2E Test Report

**Date:** 2026-12-21  
**Target Supabase project (confirmed via `supabase/.temp/project-ref` and CLI):** `ocypgybqfushqfzisnvs` (`weekend`, production)  
**Overall Live E2E Verdict:** **BLOCKED** (zero live password changes or account creations performed)

## Authorization Gate

Per Section 2 and Section 14, **no synthetic account was created** and **no production credential was modified**. Before any live production test can begin, explicit owner authorization is required covering:

- Target project: `ocypgybqfushqfzisnvs` (production).
- Synthetic test identity: owner-controlled email address (non-disposable, clearly marked synthetic) and owner-controlled phone number.
- Credentials stored securely outside the repository (never printed or logged).
- Expected side effects: recovery challenges, audit events in `password_recovery_audit`, in-app `safety_alert` notifications, session revocation, and password changes on the synthetic account only.
- Notification destination: owner-controlled inbox.
- Cleanup: revoke temporary trusted devices, passkeys, and authenticator factors; remove temporary challenges; **retain** the synthetic account until owner authorizes deletion.

## Pre-Test Production Readiness Checks (Read-Only, Executed 2026-12-21)

- `supabase functions list --project-ref ocypgybqfushqfzisnvs`: **9 active functions** (`photo-verification`, `account-deletion-web`, `send-notification`, `icebreaker`, `serve-ad`, `get-photo-urls`, `translate-message`, `account-deletion`, `date-ideas`). **All 5 recovery functions are missing.**
- `supabase migration list --project-ref ocypgybqfushqfzisnvs`: Migrations `001`–`048` applied remotely. **Migrations `049`, `050` (and new `051`) are NOT applied.**
- `supabase secrets list --remote=ocypgybqfushqfzisnvs`: Only the 7 default `SUPABASE_*` secrets exist. **`TOTP_ENCRYPTION_KEY` and `TRUSTED_DEVICE_ENCRYPTION_KEY` are missing.**
- `adb devices -l`: **0 connected Android devices.**
- Release artifact timestamps: `release/Weekend-v2.10.1-build25.apk` / `.aab` built `2026-12-20 21:22–21:27`; recovery screens created `2026-12-21 11:30–12:04` (**recovery code is NOT in the shipped APK/AAB**).

## Results Matrix

| Test | Passkey | Trusted device | Authenticator |
|---|---|---|---|
| Enrolment | BLOCKED | BLOCKED | BLOCKED |
| UI wiring | PASS | PASS | PASS |
| Backend integration | FAIL | FAIL | FAIL |
| Identity verification | BLOCKED | BLOCKED | BLOCKED |
| Actual password update | BLOCKED | BLOCKED | BLOCKED |
| New password login | BLOCKED | BLOCKED | BLOCKED |
| Old password rejection | BLOCKED | BLOCKED | BLOCKED |
| Replay protection | NOT TESTED | NOT TESTED | NOT TESTED |
| Lockout | NOT TESTED | NOT TESTED | NOT TESTED |
| Session handling | NOT TESTED | NOT TESTED | NOT TESTED |

## Method-by-Method Live Test Status

### 1. Passkey Recovery — **BLOCKED**
- Physical Android device with Credential Manager & biometrics: **unavailable (`adb devices -l` empty)**.
- WebAuthn RP domain + `/.well-known/assetlinks.json`: **not configured** (`ocypgybqfushqfzisnvs.supabase.co` cannot serve Asset Links).
- Recovery Edge Functions + migrations `049–051`: **not deployed**.
- Synthetic account authorization: **pending**.

### 2. Trusted-Device Recovery (manual copy/paste workflow) — **BLOCKED**
- Two separate physical devices required for genuine cross-device enrolment + approval: **unavailable**.
- Critical local bug **D-04** (`listTrustedDevices()` sent `POST` instead of `GET`) is now **fixed locally**, so after deployment the manual copy/paste workflow is ready for live testing.
- Recovery Edge Functions + migrations `049–051` + `TRUSTED_DEVICE_ENCRYPTION_KEY`: **not deployed/set**.
- Synthetic account authorization: **pending**.

### 3. Authenticator App Recovery (Google Authenticator-compatible TOTP) — **BLOCKED**
- Real Google Authenticator-compatible app + synthetic account: **awaiting owner authorization**.
- Recovery Edge Functions + migrations `049–051` + `TOTP_ENCRYPTION_KEY`: **not deployed/set**.
- RFC 6238 SHA-1 crypto vectors verified locally in Node v26 native TS (`recovery_crypto.ts` matches all 6 Appendix B vectors).

## Negative & Security Scenario Live Status

All 18 live negative scenarios (unknown account, incorrect passkey, incorrect TOTP, expired challenge, replayed challenge, replayed recovery token, wrong method for challenge, untrusted device, revoked device, >5 failed attempts, concurrent verification attempts, concurrent password-reset requests, network interruption, backend unavailable, app closed during recovery, user switching accounts during recovery, unauthorized direct Edge Function invocation, password update without valid recovery authorization) are **NOT TESTED live** because the backend recovery stack is not deployed and synthetic account creation is not yet authorized.

Locally covered via unit/widget tests:
- App closed / missing `challengeId` on TOTP and Trusted Device screens → returns to `/forgot-password` cleanly (**PASS**).
- User switching accounts during recovery (`RecoveryNotifier.setIdentifier` / `startRecovery` / verification failure) → clears stale `challengeId`, `resetToken`, and `method` (**PASS**).
- Password update without reset token (`NewPasswordScreen` / `RecoveryNotifier.completePasswordReset`) → rejected (**PASS**).
- Password policy consistency between `NewPasswordScreen` and `ResetPasswordScreen` → enforced (**PASS**).

## Notification Verification Distinction

| Stage | Status | Evidence |
|---|---|---|
| Audit event recorded | NOT TESTED live (implemented in `password-recovery-complete`) | Calls `password_recovery_audit_event(..., 'password_reset', null)` |
| In-app notification queued | NOT TESTED live (implemented in `password-recovery-complete`) | Inserts `safety_alert` row into `public.notifications` (best-effort) |
| Email sent | **NOT CONFIGURED** | `MAILTRAP_API_TOKEN` / `RESEND_API_KEY` + `RECOVERY_ALERT_FROM_EMAIL` not set; Supabase Auth SMTP also unconfigured |
| Email delivered | **BLOCKED** | Blocked on custom email provider + sending domain + DNS |
| Delivery verified in inbox | **BLOCKED** | Blocked on above |

## Regression Suite Executed Locally

- `flutter analyze`: **No issues found** (exit 0).
- `flutter test`: **613 passed, 36 skipped, 1 failed** (baseline: 606 passed, 36 skipped, 0 failed). Single failure fixed in `test/password_recovery_screens_test.dart` (`'password'` length check runs before common-password check).
- `flutter test test/password_recovery_screens_test.dart`: **9/9 passed** (exit 0).
- `36 skipped`: all `stagingTest(...)` cases in `test/integration/` (no staging dart-defines configured). Never classified as passed.
