# Weekend Authentication Live Verification

**Project:** Weekend (Flutter 3.41.9 / Dart 3.11.5, version 2.10.1+25)  
**Area:** Registration, OTP, login, profile creation, photo upload, location discovery, password recovery (3 factors)  
**Verdict: NOT TESTED** — live integration not executed (no Supabase credentials / no encryption keys / no physical device)

## Scope

Actual integration tests for each authentication/recovery journey. Each journey must reach its actual backend outcome (user created in `auth.users`, profile row created, photo stored, challenge issued/verified, password reset), not merely a successful screen transition.

Synthetic accounts only: User A, User B, User C. Never real customer data.

## Test environment required (not provisioned)

| Requirement | Purpose | Blocker |
|-------------|---------|---------|
| `SUPABASE_URL` / `SUPABASE_ANON_KEY` | Client auth / profile / storage | BLK-01 |
| Supabase service-role key | RLS / privileged RPC assertions | BLK-02 |
| Disposable PostgreSQL | `handle_new_user` trigger replay | BLK-03 |
| `TOTP_ENCRYPTION_KEY` | TOTP recovery | BLK-06 |
| `TRUSTED_DEVICE_ENCRYPTION_KEY` | Trusted-device recovery | BLK-07 |
| `RECOVERY_ALERT_FROM_EMAIL` + mailer token | Password-change email alert | BLK-08 |
| Physical Android device | Passkey ceremony, biometrics | BLK-09 |
| Firebase credentials | FCM (not part of auth core) | BLK-05 |

## Planned test cases

### 1. Registration and OTP

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| AUTH-01 | Register email/password | User created in `auth.users`; email confirmation required (`mailer_autoconfirm = false`) | NOT TESTED |
| AUTH-02 | `handle_new_user` trigger creates profile row | `profiles` + `user_settings` rows created automatically | NOT TESTED |
| AUTH-03 | Neutral registration response | Identical whether or not account exists (no enumeration) | NOT TESTED |
| AUTH-04 | Email confirmation link required | Unconfirmed user cannot sign in | NOT TESTED |
| AUTH-05 | Resend confirmation | New confirmation link issued | NOT TESTED |

### 2. Login

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| AUTH-06 | Login with valid credentials | `signInWithPassword` returns session; JWT issued | NOT TESTED |
| AUTH-07 | Login with invalid credentials | `invalid_credentials` error (no enumeration) | NOT TESTED |
| AUTH-08 | GoTrue rate limiting on failed logins | Account/IP temporarily throttled | NOT TESTED |
| AUTH-09 | Session restore via auth stream | Session restored on cold start; AAL1 step-up | NOT TESTED |
| AUTH-10 | MFA/TOTP login challenge (AAL1 → AAL2) | Step-up required for sensitive operations | NOT TESTED |

### 3. Profile creation

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| AUTH-11 | Create profile (display name, DOB, gender) | `profiles` INSERT via RLS; `user_id = auth.uid()` | NOT TESTED |
| AUTH-12 | `id` never from client payload | Server sets id from `auth.uid()` | NOT TESTED |
| AUTH-13 | CHECK constraints enforced | Adult (>=18), valid gender, etc. | NOT TESTED |
| AUTH-14 | Edit profile (own row only) | UPDATE allowed only for `user_id = auth.uid()` | NOT TESTED |

### 4. Photo upload

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| AUTH-15 | Upload profile photo | Storage `profile-photos/${userId}/` + `profile_photos` row | NOT TESTED |
| AUTH-16 | Image normalized (EXIF stripped, resized <=2048px, <=10MB) | Stored image meets constraints | NOT TESTED |
| AUTH-17 | RLS folder policy `auth.uid()` folder | User can only write own folder | NOT TESTED |
| AUTH-18 | Photo ordering / deletion / set primary | Server-side ownership checked | NOT TESTED |
| AUTH-19 | Minimum-photos guard | Cannot delete below minimum | NOT TESTED |

### 5. Location discovery

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| AUTH-20 | Store approximate location (~2km grid) | `profiles` coordinates + `user_location_buckets` upsert | NOT TESTED |
| AUTH-21 | Coordinates never leave database | Client receives only `distance_km` | NOT TESTED |
| AUTH-22 | Geohash bucket computation | Crossed paths computed server-side | NOT TESTED |
| AUTH-23 | Location permission gating | Discovery blocked without permission | NOT TESTED |

### 6. Password recovery — Passkey

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| REC-01 | Passkey recovery start | Neutral response; challenge issued (10-min TTL, single-use) | NOT TESTED |
| REC-02 | Passkey verify (native WebAuthn session) | Fresh AAL2 session; 60s `iat` freshness; single-use evidence hash | NOT TESTED |
| REC-03 | Passkey replay protection | `evidence_used_hash` unique index rejects replay | NOT TESTED |
| REC-04 | Passkey requires physical device + Credential Manager | Ceremony completes on real device | NOT TESTED |

### 7. Password recovery — Trusted device

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| REC-05 | Trusted-device recovery start | Challenge issued; HMAC-SHA256 over device key | NOT TESTED |
| REC-06 | Trusted-device verify | Challenge-response validated; timestamp window | NOT TESTED |
| REC-07 | Requires `TRUSTED_DEVICE_ENCRYPTION_KEY` | Key provisioned in Edge Function env | NOT TESTED |
| REC-08 | Registered device required | Device must be in `trusted_devices` table | NOT TESTED |

### 8. Password recovery — TOTP (Authenticator app)

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| REC-09 | TOTP recovery start | Challenge issued; rate-limited (5 start/15min per IP+identifier) | NOT TESTED |
| REC-10 | TOTP verify (RFC 6238) | Valid 6-digit code from Google Authenticator-compatible app | NOT TESTED |
| REC-11 | TOTP replay protection | `last_used_totp_step` consumed conditionally (strictly greater step) | NOT TESTED |
| REC-12 | Requires `TOTP_ENCRYPTION_KEY` | Key provisioned in Edge Function env | NOT TESTED |
| REC-13 | Attempt counter / lockout | 5 max attempts, 1-hour lockout via `record_password_recovery_failure` | NOT TESTED |

### 9. Password reset completion (all factors converge)

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| REC-14 | Complete password reset | `password-recovery-complete` changes password via privileged Admin API | NOT TESTED |
| REC-15 | Single-use reset token | Conditional UPDATE claims token; 10-min TTL | NOT TESTED |
| REC-16 | Password policy enforced | >=10 chars, <=128, 3 of 4 classes, not common | NOT TESTED |
| REC-17 | Sessions revoked on reset | `revoke_user_sessions` deletes `auth.sessions` + refresh tokens | NOT TESTED |
| REC-18 | Audit logged | `password_recovery_audit` row (event names + safe reason codes only) | NOT TESTED |
| REC-19 | Password-change email alert | In-app row + email (Mailtrap/Resend) | NOT TESTED |

### 10. Recovery rate limiting and security

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| REC-20 | Recovery start rate limit | 5 start / 15 min per IP + identifier | NOT TESTED |
| REC-21 | Verify rate limit | 30 / 15 min per IP | NOT TESTED |
| REC-22 | No client privileges on recovery tables | `anon`/`authenticated` revoked; service-role only | NOT TESTED |

## Code-level verification (PASS, not repeated)

The following were verified by code review and unit tests during the audit and are NOT repeated here:
- Three recovery factors converge on single server-authorized reset
- Neutral start response (no enumeration)
- Challenge single-use, short-lived, rate-limited
- TOTP replay protection via conditional UPDATE
- Reset token single-use conditional UPDATE, hashed at rest
- Password update via `auth.admin.updateUserById` (revokes all sessions)
- `anon`/`authenticated` revoked from all recovery tables and privileged RPCs

See `docs/FULL_APPLICATION_AUDIT/PASSWORD_RECOVERY_AUDIT.md` and `docs/FULL_APPLICATION_AUDIT/SECURITY_AUDIT.md`.

## Blocker register (authentication)

| ID | Blocker | Required to unblock |
|----|---------|---------------------|
| BLK-01 | No live Supabase URL / anon key | Provide credentials via `--dart-define` |
| BLK-02 | No Supabase service-role key | Provide key for RLS/storage tests |
| BLK-03 | No local PostgreSQL | Provision disposable instance for trigger replay |
| BLK-05 | No Firebase project credentials | FCM (not required for auth core) |
| BLK-06 | No `TOTP_ENCRYPTION_KEY` | 32-byte base64 key |
| BLK-07 | No `TRUSTED_DEVICE_ENCRYPTION_KEY` | 32-byte base64 key |
| BLK-08 | No `RECOVERY_ALERT_FROM_EMAIL` + mailer token | From email + Mailtrap/Resend key |
| BLK-09 | No physical Android device | Device for passkey ceremony |

## Conclusion

**Verdict: NOT TESTED** (retained within overall AMBER).

No authentication or recovery test case has been executed against a live backend. All three recovery methods (passkey, trusted-device, TOTP) require owner-provisioned credentials/keys and, for passkey, a physical Android device. No real password reset has been completed. Code-level controls are verified PASS but do not constitute live integration evidence.
