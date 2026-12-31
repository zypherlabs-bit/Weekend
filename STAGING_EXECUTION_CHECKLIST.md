# Weekend — Password Recovery Staging Execution Checklist

**Verdict: AMBER** — Do not deploy or modify any environment until the owner explicitly authorizes the target staging project and operation.  
**Do not commit, push, merge, or publish.**  
**Do not use production credentials, real customer accounts, or production data.**  
**Do not label blocked tests as passed.**

---

## Pre-Flight (verify before anything else)

- [ ] Staging guard tests pass: `node --test supabase/test/staging/guard.test.mjs` (14/14)
- [ ] Production guard tests pass: `node --test supabase/test/production/guard.test.mjs` (10/10)
- [ ] Local unit tests green: `flutter test` (606 passed, 36 skipped, 0 failed)
- [ ] `flutter analyze` — no issues
- [ ] `deno check` (5 Edge Functions + shared crypto) — clean, exit 0
- [ ] Owner has explicitly authorized the target staging project and operation (in writing)
- [ ] Confirm target is NOT production project `ocypgybqfushqfzisnvs`

---

## Phase 1 — Owner provisions staging project

- [ ] O1: Separate, non-production Supabase project provisioned (e.g. `weekend-staging`)
- [ ] O2: `SUPABASE_URL` and `SUPABASE_ANON_KEY` recorded (Dashboard → Settings → API)
- [ ] O3: `SUPABASE_SERVICE_ROLE_KEY` recorded (Dashboard → Settings → API → Service Role)
- [ ] O4: Realtime, Storage, PostGIS enabled
- [ ] O5: `profile-photos` Storage bucket created (private, 10 MB, jpeg/png/webp)
- [ ] O6: Auth redirect URLs configured (e.g. `weekend://auth/callback`)

---

## Phase 2 — Configure staging environment variables

- [ ] `STAGING_SUPABASE_URL=https://<staging-ref>.supabase.co`
- [ ] `STAGING_SUPABASE_ANON_KEY=<staging-anon-key>`
- [ ] `STAGING_SUPABASE_SERVICE_ROLE_KEY=<staging-service-role-key>`
- [ ] `STAGING_ALLOWED_PROJECT_REFS=<staging-ref>`
- [ ] `STAGING_DB_URL=<staging-database-url>` (optional, for migration push)
- [ ] `TOTP_ENCRYPTION_KEY=$(openssl rand -base64 32)` → Edge Function env
- [ ] `TRUSTED_DEVICE_ENCRYPTION_KEY=$(openssl rand -base64 32)` → Edge Function env

---

## Phase 3 — Apply migrations to staging (in order)

- [ ] Migrations 001 → 028 applied in sequence (skip 029 — held, vendor action)
- [ ] Migrations 030 → 048 applied in sequence
- [ ] **049_password_recovery.sql** applied (recovery tables, helpers, RLS)
- [ ] **050_password_recovery_hardening.sql** applied (atomic rate limiter, failure counter, single-use claim, TOTP replay column, service_role-only restrictions)
- [ ] Verify RLS enabled on all recovery tables with NO client policies
- [ ] Verify helper functions are `SECURITY DEFINER`, granted only to `service_role`

---

## Phase 4 — Deploy 5 Edge Functions to staging

- [ ] `password-recovery-start` (verify_jwt=false) — secrets: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`
- [ ] `password-recovery-verify` (verify_jwt=false) — secrets: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `TOTP_ENCRYPTION_KEY`, `TRUSTED_DEVICE_ENCRYPTION_KEY`
- [ ] `password-recovery-complete` (verify_jwt=false) — secrets: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`
- [ ] `authenticator` (verify_jwt=true) — secrets: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `TOTP_ENCRYPTION_KEY`
- [ ] `trusted-device` (verify_jwt=true) — secrets: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `TRUSTED_DEVICE_ENCRYPTION_KEY`

Command: `supabase functions deploy password-recovery-start password-recovery-verify password-recovery-complete authenticator trusted-device`

---

## Phase 5 — Configure passkeys on staging

- [ ] Passkey authentication enabled (Auth → Providers → Passkeys)
- [ ] WebAuthn relying-party ID set (staging domain)
- [ ] Digital Asset Links published at `https://<rp-id>/.well-known/assetlinks.json`:
  - `namespace: android_app`
  - `package_name: com.zypherlabs.weekend`
  - `sha256_cert_fingerprints: [<SHA-256 of staging signing certificate>]`
- [ ] Android Credential Manager resolves RP for `com.zypherlabs.weekend`

---

## Phase 6 — Configure TOTP on staging

- [ ] `TOTP_ENCRYPTION_KEY` set in Edge Function environment
- [ ] `authenticator` Edge Function deployed with `verify_jwt = true`
- [ ] `authenticator_factors` table has `last_used_totp_step` column

---

## Phase 7 — Verify staging guard rejects production

- [ ] Run `node --test supabase/test/staging/guard.test.mjs` — all 14 pass
- [ ] Confirm guard refuses production URL `ocypgybqfushqfzisnvs` even when allowlisted
- [ ] Confirm guard refuses production keys even with staging URL
- [ ] Confirm guard refuses unknown projects without allowlist match
- [ ] Confirm guard refuses mismatched key refs

---

## Phase 8 — Create synthetic staging accounts

- [ ] Create 3+ disposable synthetic accounts through the app (synthetic data only)
- [ ] Do NOT reuse production emails/passwords
- [ ] Record only email addresses in test evidence; passwords in local temp file only
- [ ] Configure `WK_EMAIL`/`WK_PASSWORD` for a disposable staging probe account

---

## Phase 9 — Run automated synthetic-account E2E tests

- [ ] Node E2E scaffold: `STAGING_SUPABASE_URL=... STAGING_SUPABASE_SERVICE_ROLE_KEY=... node --test supabase/test/staging/password_recovery_e2e.test.mjs`
- [ ] Flutter E2E: `flutter test test/integration/password_recovery_e2e_test.dart --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`
- [ ] Recovery start is neutral for unknown accounts (no enumeration)
- [ ] Recovery start creates challenge for known accounts
- [ ] Rate limiting engages after 5 rapid starts (429)

---

## Phase 10 — Execute physical-device test matrix

| # | Method | Scenario | Pass/Fail | Evidence |
|---|--------|----------|-----------|----------|
| PD-1 | Passkey | Enrol → recover → new password → fresh login | | |
| PD-2 | Passkey | Replay attack rejected | | |
| PD-3 | TOTP | Enrol → scan QR → recover → new password → fresh login | | |
| PD-4 | TOTP | Code replay rejected | | |
| PD-5 | TOTP | 5 failed attempts → lockout | | |
| PD-6 | Trusted Device | Cross-device approval (A starts, B approves) | | |
| PD-7 | Trusted Device | Revoked device rejected | | |
| PD-8 | Trusted Device | Expired device rejected | | |
| PD-9 | All | Challenge expiry (>10 min) rejected | | |
| PD-10 | All | Rate limit (5 rapid starts → 429) | | |

Device A: Android 13+, Play services, screen lock enrolled, Credential Manager, authenticator app  
Device B: Android/iOS, Weekend installed, enrolled as trusted device against staging

---

## Phase 11 — Collect automated evidence

- [ ] `password_change` — reset token claimed, new password set
- [ ] `fresh_login` — new password sign-in succeeds
- [ ] `challenge_invalidation` — expired/locked/method mismatch
- [ ] `replay_rejection` — replayed TOTP code or reused passkey session
- [ ] `lockout` — max attempts reached, challenge locked
- [ ] `audit_events` — all recovery audit rows in `password_recovery_audit`

Evidence written to `reports/staging/evidence/recovery_evidence_<runId>.json`

---

## Phase 12 — Final verification (GREEN gate)

- [ ] Passkey recovery independently completes: forgot password → passkey → new password → fresh login
- [ ] Trusted device recovery independently completes: forgot password → device approval → new password → fresh login
- [ ] TOTP recovery independently completes: forgot password → TOTP code → new password → fresh login
- [ ] GoTrue `amr=passkey` claim confirmed (decode passkey session token)
- [ ] Session revocation confirmed after password reset
- [ ] Audit events exist in `password_recovery_audit` for all three methods

**Verdict changes to GREEN only after all three methods independently complete a real end-to-end password reset and fresh login.**

---

## What must NOT be done

- Do NOT deploy to production
- Do NOT modify production project, credentials, or data
- Do NOT use production credentials, real customer accounts, or production data
- Do NOT commit, push, merge, or publish
- Do NOT label blocked tests as passed
- Do NOT change verdict to GREEN until all three recovery methods independently complete end-to-end