# Weekend — Password Recovery UI Wiring Report

**Date:** 2026-12-21
**Auditor:** Cline (AI Coding Agent — Senior Flutter QA)
**Branch:** `remediation/backend-verification-account-deletion`

---

## Wiring Verification — Every Button, Every Action

### 1. Forgot Password Screen (`/forgot-password`)

| Element | Wired To | Action | Status |
|---------|----------|--------|--------|
| Email TextFormField | `_identifierController` | Input capture, validated on submit | PASS |
| "Recover using Passkey" card | `_start('passkey')` | `setIdentifier` → `startRecovery('passkey')` → navigate `/recover/passkey` | PASS |
| "Approve from Trusted Device" card | `_start('trusted_device')` | `setIdentifier` → `startRecovery('trusted_device')` → navigate `/recover/trusted-device` | PASS |
| "Verify using Authenticator App" card | `_start('totp')` | `setIdentifier` → `startRecovery('totp')` → navigate `/recover/totp` | PASS |
| Error banner | `recoveryProvider.error` | Displayed inline, neutral wording | PASS |
| "Back to sign in" TextButton | `context.go('/auth')` | Returns to sign-in screen | PASS |

**No decorative or disconnected buttons.** All three method cards invoke real repository methods via `AuthRepository.startRecovery()` → `password-recovery-start` Edge Function.

**Passkey card availability:** Gated by `PasskeyService.isSupportedPlatform` (Android/iOS = true, Web = false). When unavailable, card is disabled and shows "Not available on this device."

**Identifier validation:** Non-empty, contains `@` and `.`. Invalid input shows inline validation error and prevents submission.

**Loading state:** `_submitting` flag disables all buttons during start request. Error state displayed inline without revealing account existence.


---

### 2. Passkey Recovery Screen (`/recover/passkey`)

| Element | Wired To | Action | Status |
|---------|----------|--------|--------|
| "Verify passkey" button | `_recover()` | Full ceremony: `startAuthentication` → `getCredential` → `verifyAuthentication` → `verifyPasskey(accessToken)` | PASS |
| Loading indicator | `_verifying` | Button disabled, label "Verifying passkey…" | PASS |
| Error display | `_error` | Inline error from ceremony or backend | PASS |
| Back arrow | `context.go('/forgot-password')` | Returns to method selection | PASS |
| "Choose another method" | `context.go('/forgot-password')` | Returns to method selection | PASS |
| Support check (initState) | `AuthRepository.isPasskeySupported()` | Platform + Credential Manager init check | PASS |

**Execution path (verified):**
1. `client.auth.passkey.startAuthentication()` — GoTrue issues WebAuthn challenge (unauthenticated endpoint)
2. `PasskeyService.instance.getCredential(start.options)` — Android Credential Manager ceremony with user verification (`userVerification: 'required'`)
3. Ceremony failure → error shown, no fake success
4. `client.auth.passkey.verifyAuthentication(challengeId, credential)` — GoTrue validates signature, issues real session
5. No session → error shown
6. `recoveryProvider.verifyPasskey(session.accessToken)` → `password-recovery-verify` Edge Function
7. Backend checks `amr` contains `passkey`/`webauthn` and `iat` after challenge creation
8. On success: `resetToken` in `RecoveryProvider` memory → navigate `/recover/new-password`

**No simulated authentication:** `PasskeyCeremonyResult.success` is true only when the platform returns a real credential. Session comes from GoTrue, never fabricated.

**Unsupported device fallback:** Shows "Passkeys are not available on this device" with guidance to choose another method or add a passkey from Settings after signing in.


---

### 3. TOTP Recovery Screen (`/recover/totp`)

| Element | Wired To | Action | Status |
|---------|----------|--------|--------|
| 6-digit code TextFormField | `_codeController` | Input, digits-only, maxLength 6 | PASS |
| "Verify code" button | `_verify()` | `recoveryProvider.verifyTotp(code)` → `password-recovery-verify` | PASS |
| Loading indicator | `_verifying` | Button disabled, label "Verifying…" | PASS |
| Error display | `recoveryProvider.error` | Inline error from backend (verbatim) | PASS |
| Back arrow | `context.go('/forgot-password')` | Returns to method selection | PASS |
| "Choose another method" | `context.go('/forgot-password')` | Returns to method selection | PASS |

**Validation:** Exactly 6 digits required. Non-digit characters stripped on input change.

**No hardcoded OTP:** All verification goes to `password-recovery-verify` Edge Function which validates against the encrypted TOTP secret with replay protection.

---

### 4. Trusted Device Recovery Screen (`/recover/trusted-device`)

| Element | Wired To | Action | Status |
|---------|----------|--------|--------|
| Challenge ID display | `recoveryProvider.challengeId` | SelectableText, shown when available | PASS |
| Approval code TextFormField | `_signatureController` | Multi-line input for paste | PASS |
| "Submit approval" button | `_verify()` | `parseApproval()` → `verifyTrustedDevice(deviceId, signature, timestamp)` | PASS |
| Loading indicator | `_verifying` | Button disabled, label "Verifying…" | PASS |
| Error display | `recoveryProvider.error` | Inline error from backend | PASS |
| Back arrow | `context.go('/forgot-password')` | Returns to method selection | PASS |
| "Choose another method" | `context.go('/forgot-password')` | Returns to method selection | PASS |

**Payload validation:** `TrustedDeviceService.parseApproval()` requires exactly 3 colon-separated parts (`deviceId:timestampMs:signature`), all non-empty.

**Execution path:**
1. User pastes approval code from trusted device (produced by `TrustedDeviceService.approveChallenge()` on the approving device)
2. Screen parses payload into `deviceId`, `signature`, `timestamp`
3. Calls `recoveryProvider.verifyTrustedDevice(...)` → `password-recovery-verify`
4. Backend verifies HMAC-SHA256 with decrypted device key, checks device binding, active/revoked/expired status, timestamp window
5. On success: `resetToken` in memory → navigate `/recover/new-password`

**Manual copy/paste only:** No push notification flow (documented limitation).


---

### 5. New Password Screen (`/recover/new-password`)

| Element | Wired To | Action | Status |
|---------|----------|--------|--------|
| New password field | `_passwordController` | Validated: ≥10 chars, ≤128, ≥3 classes, not common | PASS |
| Confirm password field | `_confirmController` | Must match new password | PASS |
| Strength meter | `passwordStrengthOf()` | 0–4 visual feedback, mirrors server policy | PASS |
| "Update password" button | `_submit()` | `completePasswordReset(newPassword)` → `password-recovery-complete` | PASS |
| Loading indicator | `_submitting` | Button disabled, label "Updating…" | PASS |
| Success snackbar | — | "Password updated. Your sessions were revoked. Please sign in." | PASS |
| Failure snackbar | `recoveryProvider.error` | Error message from backend | PASS |
| Back arrow | `context.go('/forgot-password')` | Returns to recovery start | PASS |
| "Back to recovery" | `context.go('/forgot-password')` | Returns to recovery start | PASS |

**Token gating:** Without a `resetToken` in `RecoveryProvider`, shows "No recovery token. Please start over." and returns to `/forgot-password`. Token never appears in URL.

**Post-reset:** Local `signOut()`, `recoveryProvider.cancel()`, navigate to `/auth`.

---

### 6. Settings — Authenticator Management (`/settings/authenticator`)

| Element | Wired To | Action | Status |
|---------|----------|--------|--------|
| "Set up authenticator app" | `_enroll()` | `enrollAuthenticator()` → `authenticator` Edge Function (`action: enroll`) | PASS |
| QR code + secret display | `_enrollment.totpUri` / `.secret` | Shown once, never persisted | PASS |
| 6-digit code entry | `_codeController` | Initial verification code | PASS |
| "Enable recovery authenticator" | `_verifyEnrollment()` | `verifyAuthenticator()` → `action: verify-enroll` | PASS |
| "Turn off recovery authenticator" | `_disable()` | `disableAuthenticator()` → `action: disable` | PASS |
| Factor list (load) | `listAuthenticatorFactors()` | Metadata only, no ciphertext | PASS |

**No regression:** Uses the custom recovery factor (Edge Function), distinct from Supabase native login MFA.

---

### 7. Settings — Trusted Device Management (`/settings/trusted-devices`)

| Element | Wired To | Action | Status |
|---------|----------|--------|--------|
| Device list | `listTrustedDevices()` | Metadata only (name, status, dates) | PASS |
| Register device | `registerThisDevice()` | Key generated on-device, sent to server, stored in secure storage | PASS |
| Revoke device | `revokeTrustedDevice()` | Server revokes + local key forgotten | PASS |
| Approve recovery request | `approveChallenge()` | HMAC-SHA256 over `challengeId:timestamp`, payload to clipboard | PASS |
| "Copy approval code" | `Clipboard.setData()` | Copies `deviceId:timestampMs:signature` | PASS |

**Key handling:** Device key generated with `Random.secure()` (256-bit), stored in `flutter_secure_storage` (Android encrypted shared preferences / iOS keychain), keyed by server device ID. Deleted on revoke.

---

### 8. Router Guards — Recovery Routes

| Route | Guard Behavior | Status |
|-------|---------------|--------|
| `/forgot-password` | Guest screen, reachable unauthenticated | PASS |
| `/recover/passkey` | Exempt from authenticated→home, profile-setup, MFA redirects | PASS |
| `/recover/trusted-device` | Exempt from authenticated→home, profile-setup, MFA redirects | PASS |
| `/recover/totp` | Exempt from authenticated→home, profile-setup, MFA redirects | PASS |
| `/recover/new-password` | Exempt from redirects; requires reset token in provider memory | PASS |
| `/settings/authenticator` | Authenticated only (redirect guard) | PASS |
| `/settings/trusted-devices` | Authenticated only (redirect guard) | PASS |

**No screen is unreachable** due to router redirects or authentication guards. Recovery routes are explicitly exempted from the MFA challenge redirect and the authenticated→home redirect.

---

### 9. Settings Dialog Tiles

| Tile | Destination | Status |
|------|-------------|--------|
| "Authenticator app (recovery)" | `/settings/authenticator` | PASS |
| "Trusted devices" | `/settings/trusted-devices` | PASS |
| "Passkeys" | Passkey management (via `AuthNotifier.registerPasskey`) | PASS (pre-existing) |

**No unreachable settings screens.** Both recovery management screens are accessible from Settings.

---

## Summary

| Aspect | Status |
|--------|--------|
| All three methods visible on Forgot Password screen | PASS |
| Each method opens correct screen on tap | PASS |
| Navigation and back navigation work | PASS |
| Every button invokes correct service method | PASS |
| Correct recovery method sent to backend | PASS |
| Loading, success, failure states work | PASS |
| Invalid input produces understandable errors | PASS |
| Expired requests can be restarted | PASS (challenge TTL, new start required) |
| Users can cancel and retry | PASS (`recoveryProvider.cancel()`) |
| No screen unreachable due to router guards | PASS (`/recover/*` exempt) |
| No decorative/disconnected/dummy buttons | PASS |
| No hardcoded OTP / fake success / simulated auth | PASS |

