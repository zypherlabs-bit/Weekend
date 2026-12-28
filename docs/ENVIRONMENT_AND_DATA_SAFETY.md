# Environment and data safety

This document defines how Weekend separates local, staging and production, and
how every test in this repository proves which environment it targets before it
touches anything.

## 1. Environments

| Environment | Identity | Data | Allowed use |
|---|---|---|---|
| Local | Disposable PostgreSQL 17 + PostGIS on `127.0.0.1:55432` (`weekend_local`) | Synthetic fixtures, rebuilt on every run | Migration replay, SQL/PostgREST security suites |
| Staging | Dedicated Supabase project whose ref is listed in `STAGING_ALLOWED_PROJECT_REFS` | Synthetic or properly anonymized | Auth/storage/realtime/Edge Function integration and performance tests |
| Production | Supabase project `ocypgybqfushqfzisnvs` (name `weekend`) | **Genuine user data** | Only reviewed, owner-authorized migrations. Never automated tests. |

The production project ref is also recorded in `PRODUCTION_REFS` in
`supabase/test/staging/guard.mjs`, where it is a hard deny.

## 2. Positive identification before any staging operation

`supabase/test/staging/guard.mjs` refuses to continue unless **all** of the
following hold:

1. `STAGING_SUPABASE_URL` is `https://<ref>.supabase.co`.
2. `<ref>` is listed in `STAGING_ALLOWED_PROJECT_REFS`.
3. `<ref>` is not a known production project.
4. The anon and service-role keys are JWTs whose `ref` claim equals `<ref>`.
5. The anon and service-role keys are different.

If any check fails, the runner exits with code `2` before creating a user,
running a query or applying a migration. `node --test
supabase/test/staging/guard.test.mjs` proves the production URL, production key,
unknown project and missing configuration are all refused.

The staging runner deliberately does **not** read `.env` and does **not** fall
back to `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY`. On a developer machine
those point at production; a fallback would be an accident waiting to happen.

## 3. Credentials

- Values live only in local untracked `.env` files, GitHub environment secrets,
  or the owner's secret manager.
- Documentation lists variable **names** only.
- Keystores and `android/key.properties` are git-ignored.
- Test output redacts JWTs, keys and database URLs (`redact()` in
  `guard.mjs`); suites never print tokens.
- No production credential is used by any automated test.

## 4. Test data rules

- Fixtures are synthetic identities (`@weekend.test` / `@example.test`), never
  real people, photos, phone numbers or messages.
- Staging users are created per run with a unique run id in their metadata and
  email. Cleanup deletes only the ids created by that run.
- No `delete from ...` without a test-owned id predicate; no truncation; no
  database reset of a connected remote project.
- Account-deletion tests use disposable staging accounts only.

## 5. Never do

- Never run `supabase db reset` against a connected remote project.
- Never apply experimental migrations directly to production.
- Never disable RLS, auth, authorization or storage protections to make a test
  pass.
- Never modify, truncate or delete genuine user data.
- Never create test accounts in production.
- Never print database passwords, service-role keys, signing passwords or
  keystores.

## 6. Stop conditions

Stop and investigate before running anything else if:

- a target's project ref is unknown or not positively identified;
- staging unexpectedly contains genuine personal data;
- a command would target production;
- a credential appears in output;
- a test would need RLS or authentication disabled.

## 7. Current state of this workspace

- Local: available and used for the 001→045 replay.
- Staging: **not provisioned / no credentials in this environment** (see the
  execution plan blocker register).
- Production: identified; the local `.env` points at it and is therefore
  treated as production credentials. No command in this work targeted it.

## Update 2026-12-14

- The staging guard now validates `STAGING_DB_URL` against the verified staging
  project ref (direct `db.<ref>.supabase.co` and pooler
  `postgres.<ref>` forms), refuses the production project, and is re-run
  immediately before `supabase db push`. Regression tests: 14/14 pass.
- No GitHub `staging` or `production` environment exists; only `github-pages`
  is configured. No staging credentials are present.
- `.env` was not loaded or read during this work. All local tests used a
  disposable PostgreSQL cluster on port 55432.
- Authoritative status: `docs/WEEKEND_FINAL_PRODUCTION_RELEASE_REPORT.md`.
