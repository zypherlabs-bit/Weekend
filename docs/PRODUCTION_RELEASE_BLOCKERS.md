# Weekend Production Release Blockers

**Project:** Weekend (Flutter 3.41.9 / Dart 3.11.5, version 2.10.1+25)  
**Branch:** `remediation/backend-verification-account-deletion`  
**Release verdict: BLOCKED** — cannot proceed to production release without owner authorization and credential provisioning

## Release gates (not executed; require owner authorization)

| Gate | Status | Required | Authorization needed |
|------|--------|----------|----------------------|
| RG-01 | `flutter build apk --release` | Not run (no signing config) | Owner: signing keystore + authorization |
| RG-02 | Android release build validation | Not run | Owner: signing keystore + authorization |
| RG-03 | Migration deployment to production | NOT authorized | Owner: explicit approval (must not be done without it) |
| RG-04 | Edge Function deployment | NOT authorized | Owner: explicit approval |
| RG-05 | Production configuration changes | NOT authorized | Owner: explicit approval |
| RG-06 | DNS, signing keys, secrets, Google Play settings | NOT changed | Owner: explicit approval |

## Release blocker register

| ID | Blocker | Area | Severity | Required to unblock | Owner action |
|----|---------|------|----------|---------------------|--------------|
| BLK-01 | No live Supabase URL / anon key | Integration testing (all phases) | Critical | `SUPABASE_URL`, `SUPABASE_ANON_KEY` via `--dart-define` | Provide credentials |
| BLK-02 | No Supabase service-role key | Backend / RLS / storage tests | Critical | Service role for Edge Function env | Provide key |
| BLK-03 | No local PostgreSQL | Migration replay, DB security assertions | High | Disposable Postgres instance | Provision |
| BLK-04 | `deno` not installed | Edge Function unit tests | High | Deno CLI | Install |
| BLK-05 | No Firebase project credentials | FCM push notification delivery | High | `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY` | Provision |
| BLK-06 | No `TOTP_ENCRYPTION_KEY` | TOTP password recovery | High | 32-byte base64 key | Provision |
| BLK-07 | No `TRUSTED_DEVICE_ENCRYPTION_KEY` | Trusted-device password recovery | High | 32-byte base64 key | Provision |
| BLK-08 | No `RECOVERY_ALERT_FROM_EMAIL` + mailer token | Password-change email alert | Medium | From email + Mailtrap/Resend key | Provision |
| BLK-09 | No physical Android device | Passkey, biometric, app-lifecycle testing | High | Device + Digital Asset Links | Device testing |
| BLK-10 | `dart pub audit` removed from SDK | Dependency vulnerability scan | Medium | Alternative audit tool or newer SDK | Owner decision |
| BLK-11 | No release signing config | Android release build / APK | Critical | Signing keystore + authorization | Provide + authorize |

All 11 blockers are **infrastructure/credential gaps, not code defects**. None require code changes.

## Production deployment guards (fail-closed)

The following must NOT be changed without explicit owner authorization:
- Production Supabase project configuration
- Migration deployment to production (001–052)
- Edge Function deployment (all 17 functions)
- Environment variables / secrets (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, service role, FCM keys, encryption keys, mailer token)
- DNS, signing keys, keystore, Google Play settings
- Android release signing configuration
- Production database (RLS policies, triggers, functions)

## Verification status vs. GREEN criteria

GREEN requires **actual evidence** that critical user journeys work against the intended live backend:

| Critical journey | Live evidence? | Status |
|------------------|----------------|--------|
| Swipe/matching (two-user + multi-user) | No | NOT TESTED |
| Messaging (Realtime delivery) | No | NOT TESTED |
| Passkey recovery | No | NOT TESTED |
| Trusted-device recovery | No | NOT TESTED |
| TOTP recovery | No | NOT TESTED |
| Account deletion (end-to-end) | No | NOT TESTED |

Until all six critical journeys have actual live-backend evidence, the release remains **BLOCKED** and the overall verdict is **AMBER**.

## Code quality status (verified, not a blocker)

| Check | Status | Evidence |
|-------|--------|----------|
| `flutter analyze` | PASS | 0 issues |
| `flutter test` | PASS | 614 passed, 36 skipped, 0 failed |
| `dart format` | PASS | 0 changed |
| `tsc --noEmit` (admin) | PASS | 0 errors |
| Defects remediated | PASS | 3 type defects fixed |

## Recommendation

To reach GREEN and authorize production release, the owner should:

1. Provide live `SUPABASE_URL` / `SUPABASE_ANON_KEY` (+ service role) so integration tests can run.
2. Provision Firebase credentials (`FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY`) if remote push is required.
3. Publish `TOTP_ENCRYPTION_KEY` and `TRUSTED_DEVICE_ENCRYPTION_KEY` to the Edge Function environment.
4. Provision `RECOVERY_ALERT_FROM_EMAIL` + mailer token for password-change alerts.
5. Run migration replay and RLS/security tests against a disposable PostgreSQL.
6. Install Deno and run Edge Function unit tests (`recovery_crypto_test.ts`).
7. Perform physical-device testing for passkeys and biometrics (Digital Asset Links).
8. Provide signing keystore + authorize Android release build.
9. Authorize migration deployment and Edge Function deployment to production.
10. Execute the live verification checklist and produce PASS evidence for all critical journeys.

No migrations, Edge Functions, or production configuration have been deployed or modified in this session. No commits, pushes, merges, or publishes performed.
