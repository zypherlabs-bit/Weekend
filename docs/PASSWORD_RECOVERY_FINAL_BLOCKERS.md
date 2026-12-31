# Weekend — Password Recovery Final Blockers

**Date:** 2026-12-21  
**Production Supabase project:** `ocypgybqfushqfzisnvs`  
**Overall Production Verdict:** **RED** (production deployment missing) / **Local Code:** **AMBER**

## Blocker Register

| # | Blocker | Severity | Affected Methods | Owner Action Required | Status |
|---|---|---|---|---|---|
| B-01 | **Migrations `049`, `050`, `051` not applied in production** | CRITICAL | All 3 | Explicitly authorize applying migrations `049_password_recovery.sql`, `050_password_recovery_hardening.sql`, and `051_password_recovery_security_fixes.sql` to `ocypgybqfushqfzisnvs`. | BLOCKED |
| B-02 | **5 recovery Edge Functions not deployed in production** | CRITICAL | All 3 | Explicitly authorize deploying `password-recovery-start`, `password-recovery-verify`, `password-recovery-complete` (`--no-verify-jwt`), `trusted-device`, and `authenticator`. | BLOCKED |
| B-03 | **Encryption secrets missing in production** | CRITICAL | Authenticator, Trusted device | Generate and set `TOTP_ENCRYPTION_KEY` and `TRUSTED_DEVICE_ENCRYPTION_KEY` (`openssl rand -base64 32`) in Supabase Edge Function secrets for `ocypgybqfushqfzisnvs`. | BLOCKED |
| B-04 | **No explicit authorization for synthetic production test account** | CRITICAL | All 3 | Confirm `ocypgybqfushqfzisnvs` target and authorize creation of one owner-controlled synthetic account (non-disposable email + owner-controlled phone) and live password changes on that account only. | BLOCKED |
| B-05 | **Release APK/AAB (`v2.10.1+25`) does not contain recovery code** | HIGH | All 3 | Build and sign a new Android release APK/AAB after the `2026-12-21` recovery changes. | BLOCKED |
| B-06 | **No physical Android device attached** | HIGH | Passkey, Trusted device, Authenticator | Connect 1 physical Android 13+ device (2 devices for true cross-device trusted-device test) with Google Play services and screen lock/biometrics. | BLOCKED |
| B-07 | **WebAuthn RP ID / Digital Asset Links unconfigured** | HIGH | Passkey | Choose a Weekend-owned domain, set `webauthn_rp_id` in Supabase Auth settings, publish `/.well-known/assetlinks.json` for `com.zypherlabs.weekend` + release signing SHA-256, and build with matching `PASSKEY_RP_ID`. | BLOCKED |
| B-08 | **Email notification delivery not configured** | HIGH | All 3 (security alerts) + email reset | Provision Mailtrap (or Resend) sending domain, DNS (SPF/DKIM/DMARC), Supabase Auth SMTP credentials, and Edge Function secrets `RECOVERY_ALERT_FROM_EMAIL` + `MAILTRAP_API_TOKEN` (or `RESEND_API_KEY`). | BLOCKED |
| B-09 | **Deno CLI not installed on this workstation** | MEDIUM | Edge Functions CI | Install Deno (or run `deno test` / `deno check` in GitHub Actions) to execute `recovery_crypto_test.ts` and strict Deno type checks. (All 8 assertions were verified locally via Node v26 native TS.) | BLOCKED |
| B-10 | **36 staging integration tests skipped** | MEDIUM | Full app regression | Supply staging `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `WK_A..D_*` dart-defines against a dedicated staging project. | NOT TESTED |
| B-11 | **Local PostgreSQL `:5432` requires auth** | LOW | Local DB migration tests | Provide local dev Postgres credentials or run migration + RLS privilege test script on staging before production. | NOT TESTED |

## Clear Distinction: Completed vs. Blocked

- **Completed locally (no production mutation):**
  - Full read-only inspection of local code and live production `ocypgybqfushqfzisnvs` state.
  - Fixed critical `listTrustedDevices()` `POST`→`GET` defect, `FunctionException` error swallowing, stale `RecoveryNotifier` state across accounts, non-existent `admin.signOutAllSessions`, missing `notifications` insert & email alert hook, `no_factor` enumeration oracle, missing IP rate limits, passkey cross-challenge replay protection, fail-open `hasStrongAuth()`, un-rate-limited `authenticator` `enroll`, concurrent `authenticator` verify/disable races, TOTP cursor-jump bug, missing `challengeId` guards, passkey sign-out on failure, trusted-device revoke confirmation & copy button, and `ResetPasswordScreen` password policy mismatch.
  - Added regression tests (`test/recovery_provider_test.dart`, `test/password_recovery_screens_test.dart`).
  - Verified `flutter analyze` (0 issues), full `flutter test` (`613` passed, `36` skipped, `1` fixed assertion → `9/9` passed in targeted re-run), Node v26 native TS crypto vectors (`8/8` passed), TS syntax checks (`6/6` passed), and SQL balance checks (`049–051`).
  - Preserved every existing uncommitted owner modification; made zero commits, pushes, deployments, secret changes, or production account changes.
- **Blocked (requires owner input / authorization / hardware):** B-01 through B-11 above.

## Exact Criteria to Move from RED → AMBER → GREEN

- **RED → AMBER:** Complete B-01, B-02, B-03, and B-05 (deploy migrations `049–051`, deploy the 5 Edge Functions, set both encryption secrets, rebuild APK/AAB).
- **AMBER → GREEN:** Complete B-04, B-06, B-07, B-08, B-09, and B-10, run all 3 recovery methods end-to-end against real passwords on real Android device(s) (including replay, lockout, session revocation, and real email alert delivery), and confirm zero critical/high defects remain.
