# Backend Verification Report — Weekend 2.10.1+25 (remediation branch)

**Date:** 2026-12-20 · **Branch:** `remediation/backend-verification-account-deletion`
**Base:** `9fc0375` (see reconstruction note) · **Status: PARTIALLY VERIFIED**

> Reconstruction note: the unpublished local preparation commits
> (`61e064b`, `bc0ad37` on `release/closed-testing-preparation`) existed only
> on a checkout whose drive became unavailable during this work. This branch
> was rebuilt from the nearest pushed ancestor `9fc0375`
> (`origin/release/staging-live-verification-v2.10.0`), the version was
> restored to `2.10.1+25`, in-app legal links were recreated, and formatting
> drift was corrected. Owner action OA-18 covers recovering those commits if
> the original checkout still exists anywhere.

## 1. Configuration consistency (static, reproduced on this branch)

- Single intended project host **`ocypgybqfushqfzisnvs.supabase.co`** in
  tracked config/docs (`admin/data/policy.json`, passkeys docs, release docs).
  No second/old project ref, loopback backend, mock or dummy endpoint was
  found in `lib/`, `admin/`, `android/` build config or Edge Functions.
- Flutter reads `SUPABASE_URL`/`SUPABASE_ANON_KEY` only from
  `--dart-define` with placeholder/loopback rejection
  (`lib/config/supabase_config.dart`); release CI fails closed without them.
  No service-role key exists in client code (secret scan: clean).
- Admin control centre reads `SUPABASE_URL`/`SUPABASE_ANON_KEY` server-side
  only for read-only probes (`admin/src/lib/env.ts`); production host pinned
  in `admin/data/policy.json`.
- Android derives the WebAuthn RP ID from the same `SUPABASE_URL` at build
  time (host matches the project ref in previously built artifacts).
- Edge Functions use platform-injected `SUPABASE_URL`,
  `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` from the function
  environment only.

## 2. Live connectivity (read-only probes, executed 2026-12-16)

Probes used the owner-provided `.env` (anon key + designated probe accounts).
No secret value was printed. Results:

| Check | Result |
|---|---|
| `GET /auth/v1/settings` (anon) | HTTP 200; `disable_signup=false`, `mailer_autoconfirm=false` |
| Password login (probe account) | HTTP 200, user id returned, token issued (3600s) |
| `GET /auth/v1/user` with session | HTTP 200, id matches |
| Authenticated `profiles` SELECT (limit 5) | HTTP 200, 5 rows |
| Anonymous `profiles` / `profile_requirements` SELECT | HTTP 401, PG `42501` permission denied (anon has no table privilege) |
| Storage bucket list (anon headers) | HTTP 200 (reachability only; contents not asserted) |
| `GET bucket/profile-photos` (anon) | HTTP 400, empty body |
| Management API `GET /v1/projects/<ref>` + `/functions` with supplied access token | HTTP 401 — **token rejected** (invalid/rotated) |
| `POST passkey-register` / `passkey-authenticate` | HTTP 404 `NOT_FOUND` — **not deployed live** |
| `GET account-deletion` | HTTP 500 — **deployed version differs from repo** (repo returns 405 for non-POST) |

Interpretation: Auth and PostgREST genuinely work for a real account; anon is
privilege-denied. But live migration history, live RLS/storage/edge-function
versions **could not be reconciled** because the supplied management token is
rejected and no DB URL/service-role credential is available in this
environment. A successful login is not treated as whole-backend health.

## 3. Migrations

- Repository chain: 001–028, 030–046 applied in order; **029 held** in
  `supabase/migrations-held/` (vendor-owned `spatial_ref_sys`; not modified).
  New **047** (deletion lifecycle) added by this remediation — **not applied
  to production**.
- Clean local replay (PostgreSQL 17 harness, repo shims for the documented
  003→006/012 replay defects): **001–047 replay PASS**, idempotent reapply of
  039–047 PASS, local suites (security, RLS, discovery, safety,
  account-deletion) PASS, plus 047 lifecycle assertions PASS
  (`docs/ACCOUNT_DELETION_TEST_REPORT.md`).
- Live migration history vs repo: **NOT VERIFIED** (management API 401).
  Migration 028 (adult floor) therefore remains **NOT VERIFIED live**.

## 4. RLS / storage / edge functions (static review)

- RLS enabled on all sensitive tables; migration 046 scopes profile SELECT to
  owner/`can_view_profile_media()` and hardens storage reads. New 047 tables
  have RLS enabled with **zero client policies** (verified locally).
- Single bucket `profile-photos`: private, 10 MB, MIME
  `image/jpeg|png|webp`; four authenticated policies, owner-scoped paths.
- Edge functions (repo): `account-deletion` (JWT + password re-auth),
  `account-deletion-web` (new, public, server-side verified),
  `send-notification`, `get-photo-urls`, `serve-ad`, `translate-message`,
  `photo-verification`, `icebreaker`, `date-ideas` (JWT + checks),
  `passkey-register`/`passkey-authenticate` (retired 410 in repo).
  **Live:** passkey functions 404 (not deployed; current clients use the
  native passkey API, so no client breakage found), `account-deletion`
  version mismatch (above). All functions use `CORS *` (pre-existing pattern;
  see security report residual).

## 5. Not verified / blockers

1. Live schema/migration history, live RLS policy state, storage policy
   state, realtime publication contents — need a valid management token or
   read-only DB URL (owner action OA-10).
2. Migration 028 applied live; backup/restore drill on the live project
   (OA-11); held 029 vendor disposition (unchanged).
3. Deployed Edge Function versions vs repo for the remaining functions.
4. No destructive live test was performed (by rule). Staging integration
   suites exist but need isolated `WK_*` config (36 skipped here).

## 6. Verdict

Backend blocker: **PARTIALLY RESOLVED**. Configuration is consistent, Auth/
REST connectivity is proven with a real account, anon denial is proven, and
the full local chain incl. 047 replays cleanly. Live schema reconciliation
remains blocked on owner-supplied valid access (OA-10/OA-11).
