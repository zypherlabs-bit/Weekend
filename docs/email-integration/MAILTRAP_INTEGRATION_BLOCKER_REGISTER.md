# Mailtrap SMTP Integration — Inspection & Blocker Register

**Date:** 2026-12-21
**Project:** Weekend Dating App
**Supabase production project:** `ocypgybqfushqfzisnvs`
**Android package:** `com.zypherlabs.weekend`
**Current release:** `v2.10.1+25`
**Branch:** `remediation/backend-verification-account-deletion`

## Status: RED — blocked on missing credentials

Real authentication email delivery is **not working reliably** today: the
project still uses Supabase's built-in shared mailer, which is rate-limited and
frequently spam-filtered. The integration cannot proceed until the owner
supplies Mailtrap SMTP credentials, a sending domain, and DNS authorization
(Section 5). No credentials, DNS records, or domain ownership have been
invented or assumed in this document.

---

## 1. Phase 1 — Inspection results (complete)

### 1.1 Repository / configuration inventory

| Item | Location | State |
|---|---|---|
| Supabase local CLI config | `supabase/config.toml` | Local dev only; **no SMTP block** |
| Config template | `supabase/config.example.toml` | `[auth.email]` local-only; no SMTP |
| Supabase URL / anon key | `.env` (git-ignored) | Present |
| Supabase Management API token | `.env` `SUPABASE_ACCESS_TOKEN` | Present (read/update Auth config) |
| Mailtrap SMTP host / user / pass | — | **MISSING** |
| Sending domain / sender address | — | **MISSING** |
| DNS provider access | — | **MISSING** |
| Mailtrap files in repo | `**/*mailtrap*` | None |

### 1.2 Live Supabase Auth configuration (read via Management API `GET /config/auth`)

| Setting | Value | Meaning |
|---|---|---|
| `smtp_host` | `None` | **SMTP NOT configured** — built-in mailer in use |
| `smtp_port` / `smtp_user` / `smtp_pass` / `smtp_sender_name` / `smtp_admin_email` | `None` | No custom sender |
| `rate_limit_email_sent` | `2` | Built-in mailer: **2 emails/hour** (source of `over_email_send_rate_limit` 429) |
| `smtp_max_frequency` | `60` | Post-SMTP limit (60/hour) once custom SMTP is set |
| `mailer_autoconfirm` | `False` | Email confirmation required (correct) |
| `external_email_enabled` | `True` | Email auth enabled |
| `external_phone_enabled` | `False` | No phone/SMS OTP |
| `mailer_otp_exp` / `mailer_otp_length` | `3600` / `8` | Email OTP expiry/length |
| `rate_limit_verify` / `rate_limit_otp` | `30` / `30` | Per-hour verify/OTP limits |
| `site_url` | `https://ocypgybqfushqfzisnvs.supabase.co` | Redirect/Site URL (Supabase URL, not a Weekend domain) |
| `webauthn_rp_id` | `ocypgybqfushqfzisnvs.supabase.co` | Passkey RP ID |

### 1.3 Email templates

All authentication templates are Supabase **defaults** (`mailer_templates_*`),
with `mailer_templates_custom_contents` all `false`. They are **not branded
"Weekend"** and use `{{ .ConfirmationURL }}`, which resolves to the Supabase
`site_url` above. Flows present: `confirmation`, `recovery`, `magic_link`,
`invite`, `email_change`, `reauthentication`, and several notification
templates.

### 1.4 Flutter authentication implementation

- Signup: `AuthNotifier.signUpWithEmail` (`lib/providers/auth_provider.dart`)
  → `client.auth.signUp(...)` with `emailRedirectTo` from
  `SupabaseConfig.emailRedirectUrl` (empty by default → falls back to `site_url`).
- Confirmation: `ConfirmEmailScreen` (`lib/features/auth/confirm_email_screen.dart`)
  explains the emailed link and calls `completeSignupAndSignIn()`.
- Password reset: `ForgotPasswordScreen` → `requestPasswordReset` →
  `client.auth.resetPasswordForEmail(...)`; `ResetPasswordScreen` →
  `updatePassword`.
- Deep links: Android App Link with `android:scheme="https"`,
  `android:host="${weekendRpId}"` (`android/app/src/main/AndroidManifest.xml`),
  where `weekendRpId` is the Supabase RP ID. **There is no custom scheme and no
  Weekend-owned domain.** Auth state (including `passwordRecovery`) is observed
  via `client.auth.onAuthStateChange` and routed in `lib/routing/app_router.dart`
  (`/reset-password` for recovery sessions).

### 1.5 Findings

1. **Root cause of the 429** is the built-in mailer with
   `rate_limit_email_sent = 2`, not an application defect. (Confirmed in prior
   live testing; 54/54 backend journey assertions otherwise pass.)
2. No custom SMTP provider is configured.
3. No custom sending domain exists in evidence; redirect/Site URL is the
   Supabase project URL. A Weekend-owned sending domain is required both for
   deliverability (SPF/DKIM/DMARC) and to keep links off the generic Supabase
   domain.
4. Email templates are unbranded defaults.
5. The existing auth architecture is otherwise sound and must not be replaced.

---

## 2. Phase 2 — Consolidated owner-action checklist

Each item is **required** before configuration can proceed. Items are inputs
that only the owner (or an authorized DNS operator) can supply.

| # | Required input | Secure supply mechanism | Status |
|---|---|---|---|
| O1 | Mailtrap account (Email Sending, **not** Email Sandbox) | Owner action | MISSING |
| O2 | Mailtrap SMTP **host** (Email Sending → SMTP settings) | `.env` as `MAILTRAP_SMTP_HOST` | MISSING |
| O3 | Mailtrap SMTP **username** | `.env` as `MAILTRAP_SMTP_USER` | MISSING |
| O4 | Mailtrap SMTP **password / token** | `.env` as `MAILTRAP_SMTP_PASS` | MISSING |
| O5 | Mailtrap SMTP **port** (587 STARTTLS / 2525) | `.env` as `MAILTRAP_SMTP_PORT` | MISSING |
| O6 | **Sending domain** (e.g. `auth.<weekend-domain>`) added & verified in Mailtrap | Mailtrap dashboard | MISSING |
| O7 | **Sender address** (e.g. `noreply@auth.<weekend-domain>`) | `.env` as `MAILTRAP_SENDER_EMAIL` | MISSING |
| O8 | Sender display name: `Weekend` | constant (no secret) | KNOWN |
| O9 | **DNS access** or authorized person for SPF/DKIM/DMARC | Owner action | MISSING |
| O10 | Confirm no unrelated Auth settings change (autoconfirm, signup, passkeys) | Owner confirmation | PENDING |
| O11 | Supabase project access to update Auth SMTP | Management API token (present) | READY |

> **Secrets must never be posted in chat, a GitHub issue, source files, or a
> committed `.env`.** Supply them by writing to the git-ignored `.env` (see
> Section 3) or through a secret manager, then resume.

---

## 3. Secure supply instructions

Add the following to the **git-ignored** `E:\Projects\Weekend\.env` (values are
placeholders only — use the exact values from the Mailtrap dashboard):

```
MAILTRAP_SMTP_HOST=<live host from Mailtrap dashboard>
MAILTRAP_SMTP_PORT=587
MAILTRAP_SMTP_USER=<smtp username from Mailtrap dashboard>
MAILTRAP_SMTP_PASS=<smtp password/token from Mailtrap dashboard>
MAILTRAP_SENDER_EMAIL=noreply@auth.<your-domain>
MAILTRAP_SENDING_DOMAIN=auth.<your-domain>
```

`.env` is already in `.gitignore` (confirmed). Nothing above is committed.

---

## 4. DNS reference (Phase 4 — must be verified against the Mailtrap account)

The exact records appear in **Mailtrap → Email Sending → Sending Domains** after
the domain is added. The shapes below are reference only and must be copied
from the dashboard, not assumed:

| Type | Host/name | Purpose | Expected value (reference) |
|---|---|---|---|
| TXT | `@` (root) | SPF | `v=spf1 include:_spf.mailtrap.io ~all` |
| CNAME | `<selector>._domainkey` | DKIM (selector 1) | value from Mailtrap dashboard |
| CNAME | `<selector2>._domainkey` | DKIM (selector 2, if required) | value from Mailtrap dashboard |
| TXT | `_dmarc` | DMARC | `v=DMARC1; p=none; rua=mailto:dmarc@<domain>` (initial policy — **do not** set `p=reject` without owner approval) |

**No DNS change has been made.** A pre-existing DMARC record, if any, must not
be overwritten without owner approval.

---

## 5. Work completed vs. blocked (phase map)

| Phase | Status |
|---|---|
| 1 — Inspection | **COMPLETE** (this document) |
| 2 — Credentials | **BLOCKED** (Section 2 inputs missing) |
| 3 — Configure Mailtrap | NOT STARTED (needs O1–O8) |
| 4 — Verify DNS (SPF/DKIM/DMARC) | NOT STARTED (needs O9) |
| 5 — Configure Supabase Auth SMTP | NOT STARTED (needs O2–O8, O11) |
| 6 — Review templates & redirects | NOT STARTED (after SMTP + domain) |
| 7 — Real email delivery test | NOT STARTED (needs SMTP + external mailboxes) |
| 8 — Rate-limit / capacity analysis | PARTIAL (Supabase-side limits recorded in §1.2; Mailtrap quota needs O1) |
| 9 — Security & reliability review | PARTIAL (no secrets in repo confirmed) |
| 10 — Regression tests | COMPLETE in prior work (analyze 0 issues; 571 passed / 36 staging skipped) |
| 11 — Final certification | NOT STARTED |

---

## 6. Exact resume steps (once credentials are supplied)

1. Confirm O1–O9 are satisfied; record the values in `.env` (Section 3).
2. Phase 3: In Mailtrap, add and verify the sending domain; copy the SMTP
   host/port/user/pass.
3. Phase 4: Publish SPF/DKIM/DMARC records; confirm Mailtrap shows the domain
   "verified"; record observed DNS values.
4. Phase 5: Set Supabase Auth SMTP (Authentication → SMTP Settings, or
   Management API auth-config update) with host/port/user/pass,
   sender `noreply@auth.<domain>`, sender name `Weekend`; verify
   `config/auth` now reports `smtp_host` set.
5. Phase 6: Review/update templates for Weekend branding and correct redirect;
   verify `{{ .ConfirmationURL }}`/`{{ .SiteURL }}` and the app deep link.
6. Phase 7: Run real delivery tests against Gmail/Outlook with disposable
   synthetic accounts; record provider, message/event id, delivery + link +
   auth results.
7. Phase 8: Compute capacity against the actual Mailtrap plan quota.
8. Phase 10: `flutter analyze` and `flutter test`.
9. Phase 11: Produce the remaining reports and set GREEN/AMBER/RED.

---

## 7. Final status

**RED.** Real authentication email delivery is not operational: SMTP is
unconfigured and the required Mailtrap credentials, sending domain, and DNS
authorization are not present in this environment. This is a credential-supply
blocker, not an application defect — no SMTP/DNS change was made and no
credentials or verification results were fabricated.
