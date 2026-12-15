# Local real-schema verification

This directory contains a self-contained, disposable harness that replays the
**real** Weekend migration chain and exercises the database the way the app
does. It never connects to Supabase or production.

## What it proves

| File | Purpose |
|---|---|
| `00_bootstrap.sql` | Creates the platform objects a real Supabase project provides: API roles, `auth` schema/functions, `storage` objects, realtime publication, and Supabase-style default privileges. |
| `01_replay_compat.sql` | Reproduces the incremental operator state so 001–038 replay cleanly from scratch. Harness-only; it changes nothing in the final schema. |
| `10_fixture.sql` | Seeds 12 independent identities: active users, a deleted account, an actively banned account, an expired-ban account, an inactive account, a reporter, a viewer and a to-be-deleted account, plus photos, a match/conversation/message, plans, notifications, device tokens, referrals and verification requests. |
| `15_pre_fix_probes.sql` | Asserts the defects are PRESENT before 039/040 (a passing pre-fix check means the bug was reproduced). |
| `16_after_040_pre_041.sql` | Probes the state between 040 and 041: active targets fixed, expired ban still wrongly rejected. |
| `20_security.sql` | SEC-01, F-022 and 041 assertions after the fixes. |
| `30_rls.sql` | Two-identity RLS/authorization matrix across profiles, likes, passes, matches, conversations, messages, photos, plans, settings, notifications, device tokens and interests. |
| `40_discovery_safety.sql` | Discovery exclusions (blocked/deleted/inactive/banned), ban expiry restoration, like guards, block visibility. |
| `50_safety_blocks.sql` | Block unwind (match/conversation/messages/likes/passes), unblock, reporting a blocked target, unmatch. |
| `60_account_deletion.sql` | `delete_user_account` SQL step, ownership guards, and the `auth.users` cascade that the Edge Function triggers. |
| `90_summary.sql` | Aggregates every recorded check and fails the run if any section is missing or any check failed. |
| `run_local_real_schema.ps1` | Rebuilds the database, replays everything, drives PostgREST probes before/after the fixes, re-applies 039–042 for idempotency, and writes the evidence file. |

## Prerequisites

- PostgreSQL 17 server + client binaries (the harness was run on 17.11 with PostGIS 3.7).
- PostgREST v16 (only for the REST probes).
- Python 3 (local JWT generation for PostgREST).
- PowerShell 7 (`pwsh`) or Windows PowerShell.
- A disposable local cluster with trust auth for `postgres` (the script drops and
  re-creates the target database).

The script defaults assume the portable toolchain under
`C:\Users\Admin\AppData\Local\Temp\opencode`; override with the parameters
`-Psql`, `-PostgrestExe`, `-PostgrestConf`, `-Port`, `-Db`.

## Run

```powershell
pwsh -File supabase/test/local/run_local_real_schema.ps1
```

The evidence transcript is written to
`reports/phase_k/evidence/local_real_schema_suite.txt`.

## Notes

- The database is rebuilt from scratch on every run, so the harness is
  repeatable and leaves no state behind beyond the last run.
- `60_account_deletion.sql` simulates the GoTrue Admin API step with a trusted
  `DELETE FROM auth.users`. The real Edge Function HTTP path is not exercised
  here; that requires a live Supabase project and is tracked as blocked.
- The `harness` schema and its helper functions exist only inside the
  disposable database.
