# Phase K — Staging Environment Report

**Date:** 2026-12-13
**Status: BLOCKED** — no staging project can be provisioned without owner credentials.

## 1. What was checked

| Check | Result |
|---|---|
| Supabase CLI version | 3.1.0 |
| `supabase projects list` | **Failed** — "Invalid access token" |
| Management API token in `.env` | **HTTP 401** |
| Management API token in `supabase_setup.ps1` | **HTTP 401** |
| Direct database host connection | **Failed** — host name does not resolve |
| Environment variables | No Supabase/Postgres variables set in the shell |
| `.env` variable names present | `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_ACCESS_TOKEN`, `PROBE_EMAIL`, `PROBE_PASSWORD`, `PROBE_B_EMAIL`, `PROBE_B_PASSWORD` |
| Docker (for local Supabase stack) | Not installed |
| Existing staging project | None configured or reachable |

No credential value was printed.

## 2. Why provisioning cannot proceed

Provisioning a staging Supabase project requires:

1. A valid Supabase Management API token with organisation/project permissions.
2. Owner approval for any new paid project or resource.
3. A database password for the new project.

None of these are available. The two stored tokens are rejected and the
database host does not resolve. Creating a project is also an owner-approved
paid resource action.

## 3. Staging provisioning plan (ready to execute)

Once a valid token exists:

1. `supabase projects create weekend-staging --org-id <org> --region <region> --db-password <generated>` (owner approves the paid resource).
2. Record the new project ref, URL and anon key in the local `.env` (never committed).
3. Apply migrations 001–040 in order, skipping 029 (held, requires vendor superuser):
   `supabase db push --project-ref <staging-ref>` or the SQL editor file by file.
4. Deploy the required Edge Functions from `supabase/functions/`.
5. Create the `profile-photos` storage bucket (migration 004 creates it; confirm).
6. Configure Auth redirect URLs for staging and a test email domain.
7. Create accounts C and D (see `STAGING_SECURITY_VERIFICATION.md`).
8. Run the harnesses in `supabase/test/phase_j/` and `supabase/test/phase_k/` against staging.

The full reproducible guide is `docs/WEEKEND_STAGING_SETUP.md`.

## 4. Enabled services (target configuration)

PostgreSQL + PostGIS, Auth (email), Storage, Realtime, Edge Functions, RLS on all
sensitive tables. No production data will be copied; synthetic fixtures only.

## 5. Security controls

- Staging credentials only in the git-ignored `.env` / secret manager.
- No production accounts reused for destructive tests.
- Test data synthetic; test reports contain no production user data.

## 6. Outstanding dependencies

| # | Owner action | Blocks |
|---|---|---|
| O1 | Rotate the Supabase access token and store it locally (not in chat) | Everything remote |
| O2 | Approve and provision the staging project | Staging, C/D, integration, security REST tests |
| O3 | Provide the staging database password | Migration apply |
| O4 | Provide a test email domain / SMTP configuration | AUTH-01 |
| O5 | Connect a physical Android device | Physical verification |
| O6 | Explicit production approval after staging passes | Production deployment |
