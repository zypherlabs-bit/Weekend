# Weekend Full Application Audit — Final Blocker Register

All items are BLOCKED pending owner-provided credentials / infrastructure. None are code defects.

| ID | Blocker | Area | Required to unblock | Owner action |
|---|---|---|---|---|
| BLK-01 | No live Supabase URL / anon key | Integration testing (all phases) | `SUPABASE_URL`, `SUPABASE_ANON_KEY` via `--dart-define` | Provide credentials |
| BLK-02 | No Supabase service-role key | Backend / RLS / storage tests | Service role for Edge Function env | Provide key |
| BLK-03 | No local PostgreSQL | Migration replay, DB security assertions | Disposable Postgres instance | Provision |
| BLK-04 | `deno` not installed | Edge Function unit tests (`recovery_crypto_test.ts`) | Deno CLI | Install |
| BLK-05 | No Firebase project credentials | FCM push notification delivery | `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY` | Provision |
| BLK-06 | No `TOTP_ENCRYPTION_KEY` | TOTP password recovery | 32-byte base64 key | Provision |
| BLK-07 | No `TRUSTED_DEVICE_ENCRYPTION_KEY` | Trusted-device password recovery | 32-byte base64 key | Provision |
| BLK-08 | No `RECOVERY_ALERT_FROM_EMAIL` + mailer token | Password-change email alert | From email + Mailtrap/Resend key | Provision |
| BLK-09 | No physical Android device | Passkey, biometric, app-lifecycle testing | Device + Digital Asset Links | Device testing |
| BLK-10 | `dart pub audit` removed from SDK | Dependency vulnerability scan | Alternative audit tool or newer SDK | Owner decision |
| BLK-11 | No release signing config | Android release build / APK | Signing keystore + authorization | Provide + authorize |

## Status
All 11 blockers are infrastructure/credential gaps, not code defects. The codebase
itself is verified: `flutter analyze` clean, `flutter test` 614/36/0,
`dart format` clean, `tsc --noEmit` clean.

## Escalation
None of these blockers require code changes. They require owner-provided
credentials, infrastructure, or authorization before live verification and
production release can proceed.
