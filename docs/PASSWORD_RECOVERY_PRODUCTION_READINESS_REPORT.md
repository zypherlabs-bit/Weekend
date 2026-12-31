# Weekend — Password Recovery Production Readiness Report

**Date:** 2026-12-21  
**Repository:** `https://github.com/zypherlabs-bit/Weekend.git`  
**Production Supabase project:** `ocypgybqfushqfzisnvs` (`weekend`, production)  
**Overall Production Verdict:** **RED** (cannot execute password recovery in live production today: migrations, Edge Functions, encryption secrets, release APK/AAB, passkey RP domain, and email SMTP are not deployed/configured)  
**Local Codebase Verdict (after defect fixes):** **AMBER** (all confirmed local defects fixed and unit/widget/crypto verified; awaiting owner authorization for deployment, secrets, domain/SMTP, synthetic account creation, and physical-device E2E testing)

## Executive Summary

Inspection of both the local repository and the live production Supabase project `ocypgybqfushqfzisnvs` (read-only CLI checks) revealed a critical gap between local code and production deployment, plus multiple real defects in the local implementation. All confirmed local defects have been fixed and covered with regression tests without modifying production, committing, pushing, or disturbing existing uncommitted owner modifications.

### Live Production Reality (`ocypgybqfushqfzisnvs`)

| Component | Local | Production (`ocypgybqfushqfzisnvs`) | Status |
|---|---|---|---|
| Migration `049_password_recovery.sql` | Present | **Not applied** (`remote: ""`) | FAIL |
| Migration `050_password_recovery_hardening.sql` | Present | **Not applied** (`remote: ""`) | FAIL |
| Migration `051_password_recovery_security_fixes.sql` (new) | Present | **Not applied** (awaiting owner authorization) | BLOCKED |
| Edge Function `password-recovery-start` | Present | **Not deployed** | FAIL |
| Edge Function `password-recovery-verify` | Present | **Not deployed** | FAIL |
| Edge Function `password-recovery-complete` | Present | **Not deployed** | FAIL |
| Edge Function `trusted-device` | Present | **Not deployed** | FAIL |
| Edge Function `authenticator` | Present | **Not deployed** | FAIL |
| Retired stubs `passkey-authenticate` / `passkey-register` | 410 stubs | Not deployed (intended) | PASS |
| Secret `TOTP_ENCRYPTION_KEY` | Required | **Not set** | FAIL |
| Secret `TRUSTED_DEVICE_ENCRYPTION_KEY` | Required | **Not set** | FAIL |
| Android release `v2.10.1+25` APK/AAB | Built `2026-12-20 21:22–21:27` | Recovery Dart code written `2026-12-21 11:30–12:04` | FAIL |
| WebAuthn RP ID / Digital Asset Links | `ocypgybqfushqfzisnvs.supabase.co` | Cannot serve `/.well-known/assetlinks.json` | BLOCKED |
| SMTP / Email alert delivery | Mailtrap/Resend hook added (unconfigured) | Built-in mailer only (2 emails/hr); no SMTP/API secrets | BLOCKED |
| Physical Android devices (`adb devices -l`) | None attached | 0 devices | BLOCKED |

### Results Matrix

Using only `PASS`, `FAIL`, `BLOCKED`, or `NOT TESTED`:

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

*Matrix basis:*
- **UI wiring = PASS** locally (widget-tested routes, screens, buttons, formatters, missing-challenge guards, and repository method wiring after fixing `listTrustedDevices()` POST→GET, `FunctionException` parsing, stale `RecoveryNotifier` state, and TOTP cursor jump).
- **Backend integration = FAIL** in production because migrations `049–051`, all 5 Edge Functions, and both AES-GCM secrets are absent on `ocypgybqfushqfzisnvs`.
- **Enrolment / Identity verification / Password update / New login / Old rejection = BLOCKED** pending owner authorization to create a synthetic account and deploy to production, plus physical Android device(s), Google Authenticator app, and WebAuthn RP domain.
- **Replay protection / Lockout / Session handling = NOT TESTED** live (implemented and hardened locally in SQL/Edge Functions/unit checks, not yet executed against live Postgres/GoTrue).

## Local Verification Summary

- `flutter analyze`: **No issues found** (exit code 0).
- `flutter test` (full suite): **613 passed, 36 skipped, 1 failed** (previous reported baseline: 606 passed, 36 skipped, 0 failed).
  - The 1 failure was a newly added assertion in `test/password_recovery_screens_test.dart` expecting `'easy to guess'` for `'password'` (8 chars), whereas the length check (`>= 10`) runs first — matching server validation in `password-recovery-complete/index.ts`.
  - After fixing that assertion, `flutter test test/password_recovery_screens_test.dart`: **9/9 passed** (exit code 0).
- **All 36 skipped tests** are the `stagingTest(...)` cases in `test/integration/` (7 account deletion, 6 auth, 4 discovery, 5 likes/matches, 4 messaging/realtime, 4 profile, 2 RLS negative, 4 safety), skipped because no `SUPABASE_URL` / `SUPABASE_ANON_KEY` / `WK_A..D_*` staging dart-defines are configured. None are counted as passed.
- **Recovery crypto tests (`recovery_crypto.ts`):** Deno CLI is **not installed** on this host, so `deno test` / `deno check` were **NOT TESTED**; all 8 assertions (base32, 6 RFC 6238 SHA-1 vectors, skew ordering, random secret entropy, AES-GCM round-trip + tamper rejection, bad-key rejection, `constantTimeEqual`, `sha256Hex`) passed in **Node v26.13.0 native TypeScript**.
- **Edge Function syntax check:** All 6 TypeScript files (`_shared/recovery_crypto.ts` + 5 recovery functions) passed `stripTypeScriptTypes` + JS syntax parsing in Node v26.13.0.
- **Migration balance check:** `049`, `050`, and `051` passed parenthesis and dollar-quote balance checks. Live PostgreSQL execution was **NOT TESTED** (local Postgres `:5432` requires credentials; production deployment awaits owner authorization).

## Deployment Plan (Do NOT Execute Without Owner Authorization)

1. Confirm target project ref: `ocypgybqfushqfzisnvs`.
2. Generate and set Edge Function secrets (never commit or print):
   - `TOTP_ENCRYPTION_KEY` (`openssl rand -base64 32`)
   - `TRUSTED_DEVICE_ENCRYPTION_KEY` (`openssl rand -base64 32`)
   - Optional (for email security alerts on reset): `RECOVERY_ALERT_FROM_EMAIL` and either `MAILTRAP_API_TOKEN` or `RESEND_API_KEY`.
3. Apply migrations `049_password_recovery.sql`, `050_password_recovery_hardening.sql`, and `051_password_recovery_security_fixes.sql` (via `supabase db push` or reviewed SQL execution).
4. Deploy the 5 Edge Functions (with `verify_jwt` matching `supabase/config.toml`):
   - `password-recovery-start` (`--no-verify-jwt`)
   - `password-recovery-verify` (`--no-verify-jwt`)
   - `password-recovery-complete` (`--no-verify-jwt`)
   - `trusted-device` (JWT verified)
   - `authenticator` (JWT verified)
5. Verify `supabase migration list`, `supabase functions list`, and `supabase secrets list` (names only).
6. Build a new signed Android release APK/AAB containing the recovery implementation (current `v2.10.1+25` predates it).
7. Provision controlled domain + `webauthn_rp_id` + `/.well-known/assetlinks.json` for passkey recovery, and Mailtrap SMTP for email delivery.
8. With explicit owner authorization, create the dedicated synthetic test account and execute `docs/PASSWORD_RECOVERY_LIVE_E2E_TEST_REPORT.md` on real Android device(s).

## Prior Doc Corrections

Existing uncommitted report `docs/PRODUCTION_PASSWORD_RECOVERY_CONFIGURATION.md` contained inaccurate claims that contradicted both migration `050` and live production state (claiming all 5 Edge Functions were deployed and authenticated users had `SELECT` on recovery tables and `EXECUTE` on `password_recovery_audit_event`). Treat this report set as authoritative.
