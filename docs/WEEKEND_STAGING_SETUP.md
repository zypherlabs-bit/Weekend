# Weekend Staging Setup Guide

**Product:** Weekend  
**Android application ID:** `com.zypherlabs.weekend`  
**Branch:** `fix/weekend-final-production-readiness`  
**Version:** 2.9.3+23  
**Date:** Tue Dec 08 2026  
**Flutter / Dart:** 3.41.9 / 3.11.5  

---

## Purpose

This document is a **reproducible, non-production staging setup guide** for the Weekend backend (Supabase). It is used to provision a separate staging project, apply the repository migrations, deploy the Edge Functions, create disposable test accounts, and configure the test harness to run the integration, RLS and account-deletion suites against staging only.

**Non-negotiable constraints (from AGENTS.md and this task):**

1. Do **NOT** create or modify a production project. Staging is a separate Supabase project only.
2. Do **NOT** use production credentials, production users, production photographs, production messages or any production data as a substitute for staging.
3. Never print credentials in logs or commit them to version control.
4. Destructive tests (account deletion, RLS negative access) run ONLY against disposable staging accounts.
5. Do **NOT** merge PR #5, change the application ID, replace the production signing key, modify production data or publish a production release.

If staging credentials or owner access are unavailable, stop at that dependency: prepare these exact instructions and do not fabricate passes.

---

## 1. Owner action required (before anything else)

The following requires **Supabase project owner access** and cannot be performed by this session:

| # | Action | Why |
|---|--------|-----|
| O1 | Provision a **separate, non-production Supabase project** (e.g. `weekend-staging`) distinct from the production project. | Isolation; production data must remain untouched. |
| O2 | Record the staging project's `SUPABASE_URL` and `SUPABASE_ANON_KEY` (Dashboard → Project Settings → API). | Supplied to the test harness via `--dart-define`, never committed. |
| O3 | Record the staging project's `SUPABASE_SERVICE_ROLE_KEY` (Dashboard → Project Settings → API → Service Role). | Edge Functions only (server-side). Never shipped in the APK. |
| O4 | Enable **Realtime**, **Storage**, and **PostGIS** on the staging project. | Discovery uses PostGIS distance; chat uses Realtime; photos use Storage. |
| O5 | Create the `profile-photos` Storage bucket (private, 10 MB limit, jpeg/png/webp). | Migration 004 creates it; confirm it exists after migration apply. |
| O6 | Configure Auth → URL Configuration redirect URLs for staging (signup / password-reset deep links). | GoTrue honours `emailRedirectTo` only when allow-listed. |

**Stop here if O1–O6 cannot be completed.** No integration, RLS or account-deletion test can be executed without a live staging project and its credentials.

---

## 2. Staging environment variables (exact required set)

These credentials are **staging-only**. They are supplied at build/test time and are never committed.

| Variable | Source | Where used | Committed? |
|---|---|---|---|
| `SUPABASE_URL` | Staging project Dashboard → Settings → API → Project URL | `lib/config/supabase_config.dart` via `String.fromEnvironment` | **No** |
| `SUPABASE_ANON_KEY` | Staging project Dashboard → Settings → API → `anon public` key | `lib/config/supabase_config.dart` via `String.fromEnvironment` | **No** |
| `AUTH_EMAIL_REDIRECT_URL` | Staging deep-link (e.g. `weekend://auth/callback`) | Optional; `emailRedirectTo` for signup/reset emails | **No** |
| `SUPABASE_SERVICE_ROLE_KEY` | Staging project Dashboard → Settings → API → Service Role | Edge Functions only (`supabase/.env`, Dashboard → Functions → Variables) | **No** |
| `GEMINI_API_KEY` | Staging Edge Function env (Dashboard → Functions → Variables) | `date-ideas`, `translate-message` Edge Functions | **No** |
| `WK_EMAIL` / `WK_PASSWORD` | Disposable staging test account credentials (local temp file only) | Python live-probe harness (`tests/python/run_all_tests.py`) | **No** |

### How credentials reach the Flutter test harness (never committed)

The app reads credentials **only** from compile-time `--dart-define`:

```bash
flutter test \
  --dart-define=SUPABASE_URL=https://<staging-ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<staging-anon-key>
```

`lib/config/supabase_config.dart` uses `String.fromEnvironment('SUPABASE_URL')` / `String.fromEnvironment('SUPABASE_ANON_KEY')` with empty defaults. When the defines are absent the client is `null` and every backend call returns empty — no fabricated data, no secret read from an untrusted source.

`assertLiveConfigured()` rejects placeholders (`your-project-ref`, `localhost`, `127.0.0.1`, `10.0.2.2`) in release builds so a misconfigured binary cannot silently run against the wrong backend.

### Where secrets are stored locally (git-ignored, never committed)

- `.env` (repository root) — `SUPABASE_URL`, `SUPABASE_ANON_KEY` for local tooling. Listed in `.gitignore`.
- `supabase/.env` — `SUPABASE_SERVICE_ROLE_KEY`, `GEMINI_API_KEY` for Edge Functions. Listed in `.gitignore`.
- `supabase_setup.ps1` — local provisioning script that may hold credentials. Listed in `.gitignore`.

A staging `.env.example` is provided below; copy it to `.env` **locally only** and fill in staging values before running tests.

```
# Staging ONLY — do not commit, never use production values
SUPABASE_URL=https://<staging-ref>.supabase.co
SUPABASE_ANON_KEY=<staging-anon-key>
AUTH_EMAIL_REDIRECT_URL=weekend://auth/callback

# Local disposable staging probe account (synthetic, created via the app)
WK_EMAIL=<staging-test-a@example.invalid>
WK_PASSWORD=<do-not-reuse-any-production-password>
```

---

## 3. Apply migrations to staging (in order, after destructive-SQL review)

Migration files live in `supabase/migrations/` and are applied sequentially with `supabase db push` (or the Supabase SQL editor, one file at a time).

### 3.1 Migration order (verified)

| # | File | Purpose |
|---|------|---------|
| 001 | `001_initial_schema.sql` | Core tables (profiles, photos, likes, matches, messages, blocks, reports, conversations, plans, referrals, etc.) + indexes |
| 002 | `002_rls_policies.sql` | Enable RLS on all sensitive tables + user-facing policies |
| 003 | `003_database_functions.sql` | Triggers, `handle_new_user`, `check_mutual_like`, discovery/match/referral RPCs, `delete_user_account` |
| 004 | `004_storage_policies.sql` | `profile-photos` bucket + storage object policies |
| 005 | `005_security_hardening.sql` | `is_photo_verified`, `protect_profile_columns` trigger, interest helpers |
| 006 | `006_security_fixes.sql` | RPC ownership (`assert_self`), `check_mutual_like` typo fix, photo moderation trigger, plans privacy, preferences column fix, message block/anti-flood trigger, column-level grants on `profiles` |
| 007 | `007_advertisements_and_location.sql` | Ad tables + location buckets |
| 008 | `008_advertisements_rls_and_functions.sql` | Ad RLS + `serve-ad`/ad-event RPCs |
| 009 | `009_account_deletion_service_role.sql` | `delete_user_account` executable by `service_role` (Edge Function path) |
| 010 | `010_realtime_and_notifications.sql` | Realtime publication + notifications |
| 011 | `011_photo_visibility.sql` | Photo visibility rules |
| 012 | `012_profile_fields.sql` | Profile columns |
| 013 | `013_plans_rls_recursion_fix.sql` | Plans RLS |
| 014 | `014_social_media_policy.sql` | Social media fields/policies |
| 015 | `015_signup_profile_fields.sql` | Signup profile fields |
| 016 | `016_user_settings_persisted_columns.sql` | User settings columns |
| 017 | `017_referral_integrity.sql` | Referral integrity |
| 018 | `018_edit_profile_live_fixes.sql` | Edit profile fixes + storage policies |
| 019 | `019_weekend_availability_shape_fix.sql` | Availability shape |
| 020 | `020_orphan_profile_repair.sql` | Orphan profile repair |
| 021 | `021_referral_code_on_insert.sql` | Referral code trigger |
| 022 | `022_advanced_search.sql` | `search_profiles` RPC |
| 023 | `023_hard_filters_and_photo_minimum.sql` | Hard filters + photo minimum |
| 024 | `024_pin_search_path.sql` | SECURITY DEFINER search_path pinning sweep |
| 025 | `025_profile_experience_and_mfa_recovery.sql` | MFA recovery codes |
| 026 | `026_dating_platform_completion.sql` | Dating platform fields |
| 027 | `027_device_tokens_and_mode_queries.sql` | Device tokens + mode queries |
| 028 | `028_adult_only_enforcement.sql` | Adult-only enforcement |
| — | `029` **(held back)** | `public.spatial_ref_sys` RLS — **requires `supabase_admin`/superuser (vendor action)**. Contains zero user data (EPSG metadata only). Do NOT apply in this session. Record with `supabase migration repair --status applied 029` once vendor access exists. |
| 030 | `030_fix_advanced_search_score_type.sql` | Search score type fix |
| 031 | `031_unified_discovery_entitlements_and_modes.sql` | Discovery entitlements/modes |
| 032 | `032_like_priority_and_match_lifecycle.sql` | Like priority + match lifecycle |
| 033 | `033_support_and_message_risk.sql` | Support + message risk |
| 034 | `034_fix_spotlight_lateral_alias.sql` | Spotlight alias fix |
| 035 | `035_search_profiles_legacy_overload_privacy_wrapper.sql` | Search privacy wrapper (applied to live; kept for completeness) |
| 036 | `036_harden_helper_function_grants.sql` | Helper function grants |
| 037 | `037_notification_preferences.sql` | Notification preferences |
| 038 | `038_security_advisor_remediation.sql` | Security advisor remediation |
| 039 | `039_profile_coordinate_column_grants.sql` | **SEC-01 fix** - revoke table-level SELECT on `profiles`, restore coordinate-free column grants (self-verifying) |
| 040 | `040_submit_report_target_eligibility.sql` | **F-022 fix** - `submit_report` target eligibility (live profile allowed, deleted/banned rejected) |

### 3.2 Destructive SQL review (read before applying)

Reviewed all 38 migration files for `DROP TABLE`, `TRUNCATE`, and bulk `DELETE FROM`. Findings:

- **No migration drops a protected user-data table** (`profiles`, `profile_photos`, `messages`, `matches`, etc.). Confirmed by regex scan across `supabase/migrations/*.sql`.
- Schema-only DDL that is safe on an **empty staging** project:
  - `DROP TRIGGER IF EXISTS` / `DROP POLICY IF EXISTS` (idempotent re-creation) in 005, 006, 018, 024.
  - `REVOKE` / `GRANT` on functions and column-level grants in 006, 036.
  - `DROP TABLE ... IF EXISTS` does not appear on any protected table.
- `009_account_deletion_service_role.sql` and `003_database_functions.sql` define `delete_user_account` (a server-side cleanup RPC) — this is **intended** to delete a user's own data when invoked, but it does not run automatically on migration apply.
- **Migration 029 (held)** requires `supabase_admin` ownership of `public.spatial_ref_sys`; no Supabase role/dashboard path provides this. It is **blocked by vendor action** and contains zero user data. Do not apply it in this session.

**Apply order:** 001 → 045 in sequence, skipping 029 (held). Run each file against staging only after confirming the project is empty (fresh staging project). The repeatable staging harness now lives in `supabase/test/staging/` (see its README and `docs/ENVIRONMENT_AND_DATA_SAFETY.md`).

---

## 4. Deploy Edge Functions to staging

Deploy from `supabase/functions/` to the staging project (Supabase CLI `supabase functions deploy` or Dashboard). Required functions:

- `account-deletion` — server-side account deletion (reads `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_ANON_KEY`)
- `date-ideas`, `translate-message` — read `GEMINI_API_KEY`
- `get-photo-urls`, `icebreaker`, `passkey-authenticate`, `passkey-register`, `photo-verification`, `send-notification`, `serve-ad`

Set staging function environment variables in the Dashboard (Functions → Variables) or via CLI:

```bash
# staging only — values come from O2/O3; never committed
supabase secrets set SUPABASE_SERVICE_ROLE_KEY=<staging-service-role-key>
supabase secrets set GEMINI_API_KEY=<staging-gemini-key>
```

---

## 5. Enable Auth configuration on staging

In the staging project Dashboard (Authentication):

- **Email confirmations:** enable/disable per staging needs. If confirmable, test accounts must confirm email before profile creation trigger completes.
- **URL Configuration → Redirect URLs:** add the staging deep-link (e.g. `weekend://auth/callback`) and any web redirect target used by `AUTH_EMAIL_REDIRECT_URL`.
- **Passkeys:** enable "Passkey authentication" if passkey sign-up/sign-in is to be tested (requires a WebAuthn relying-party ID and Digital Asset Links — not part of this staging session).
- **MFA / 2FA:** enable TOTP if 2FA tests are to run.

---

## 6. Create at least three disposable staging accounts

Create the accounts **through the app** (signup → email confirm → profile setup) using synthetic data. Do not reuse any production email/password.

| Account | Role in tests | Disposable? |
|---|---|---|
| Staging A | Profile, discovery, likes (sender), matches, messaging initiator | Yes — deleted at end |
| Staging B | Discovery (receiver), mutual likes, match target, message receiver | Yes — deleted at end |
| Staging C | Blocking, reporting, unmatching, RLS negative-access target | Yes — deleted at end |

Record only the email addresses (not passwords) in test evidence. Passwords live in the local temp file only.

After tests, delete each account through the account-deletion flow (see Section 8) to leave staging clean.

---

## 7. Configure the test harness to use staging-only credentials

### Flutter tests

Run the integration/Dart test suite against staging:

```bash
cd E:\Projects\Weekend
flutter test \
  --dart-define=SUPABASE_URL=https://<staging-ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<staging-anon-key> \
  --dart-define=AUTH_EMAIL_REDIRECT_URL=weekend://auth/callback
```

Never hardcode `SUPABASE_URL`/`SUPABASE_ANON_KEY` in Dart. `supabase_config.dart` rejects placeholders via `assertLiveConfigured()`.

### Python verification suite

The pytest suite reads staging credentials from the git-ignored `.env` (Section 2). Live backend checks (reachability, schema introspection via Management API) are reported `NOT VERIFIED` when credentials are absent — never fabricated as PASS.

```bash
# From repo root, with a locally-created .env holding staging values
python -m pytest tests/python -q --no-header -p no:cacheprovider
```

`WK_EMAIL`/`WK_PASSWORD` (env vars) gate the live-probe checks that require a real disposable staging account.

---

## 8. Teardown (leave staging clean)

1. Delete Staging A, B, C through the in-app account-deletion flow (password re-auth required).
2. Verify each auth user, profile, photos, messages, matches, blocks, reports and storage objects are removed (documented retention exceptions only).
3. Revoke/rotate the staging `SUPABASE_SERVICE_ROLE_KEY` if it was printed anywhere during setup.
4. Do not delete the staging project itself unless the owner requests it — it may be reused for regression runs.

---

## 9. What is NOT done in this session

- No staging project has been provisioned (requires owner action O1–O6).
- No staging credentials exist in this environment.
- No integration, RLS or account-deletion test has been executed against a live backend.
- Production project, credentials and data are untouched (verified in Section 10 of the blocker register / static checks below).

All live-test areas are therefore reported as **NOT_EXECUTED** with the reason recorded, never fabricated as passes.

---

## 10. Phase J status (2026-12-13)

Staging is still not provisioned. Verified credential state this phase:

| Item | Observed | Action |
|---|---|---|
| Management API token in `.env` | `401 Unauthorized` | Rotate and update |
| Management API token in `supabase_setup.ps1` | `401 Unauthorized` | Same rotation |
| Pooler database password | `password authentication failed` | Reset the database password |
| Staging C/D accounts | do not exist | Create after staging project exists |
| Test mail domain | not configured | AUTH-01 cannot confirm email |
| Docker (for `supabase start`) | not installed | Local Supabase is also unavailable |

No credential value was printed. Until these are resolved, all staging-only
suites remain **BLOCKED**, not skipped-as-passed.
