# Staging migration execution report

**Status: BLOCKED — NOT EXECUTED.**
**Date:** 2026-12-14

No staging Supabase project or staging credentials exist in this environment.
The only Supabase credentials on this machine belong to the production project
`ocypgybqfushqfzisnvs` (name `weekend`), and they were not used for any test or
migration. Applying migrations to production is not a substitute for staging and
requires written owner authorization.

## Evidence

- `STAGING_SUPABASE_URL`, `STAGING_SUPABASE_ANON_KEY`,
  `STAGING_SUPABASE_SERVICE_ROLE_KEY` are absent.
- The local `.env` points at the production project and is treated as
  production credentials.
- `supabase/test/staging/guard.mjs` refuses any production URL or key, so the
  staging workflow cannot accidentally use it.

## Prepared procedure (to run when staging exists)

1. Provision an isolated Supabase staging project; record its ref in
   `STAGING_ALLOWED_PROJECT_REFS` (GitHub environment variable).
2. Store staging secrets in the protected GitHub `staging` environment.
3. Verify positive identification: `node supabase/test/staging/verify_target.mjs`.
4. Snapshot: migration history (`supabase migration list --db-url ...`), schema,
   and effective privileges.
5. Confirm no genuine user data is present; load synthetic fixtures only.
6. Apply migrations incrementally with `supabase db push --db-url ...`,
   recording each version and result.
7. After each migration verify schema, RLS policies, effective grants and that
   pre-existing staging rows are intact.
8. Run `node supabase/test/staging/runner.mjs` and archive
   `reports/staging/staging_test_results_<runId>.json`.

## Blocker

Owner action: create the staging project and provide credentials through the
protected GitHub environment. Nothing in this report claims a migration ran.
