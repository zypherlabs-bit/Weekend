# Administrator Action — Windows Defender Exclusion for Disposable PostGIS Test Environment

**Date:** 2026-12-31
**Status:** awaiting administrator approval/execution

## Background

The disposable PostgreSQL 17 + PostGIS 3.7 test toolchain crashes its client
connection handler with `0xC0000142` (`STATUS_DLL_INIT_FAILED`) because Windows
Defender real-time protection interferes with forked `postgres.exe` child
processes. The postmaster starts and single-user mode works; only child
processes crash. The toolchain has been copied to a dedicated folder so the
exclusion can be scoped narrowly.

## What has been done (no admin action required)

- Toolchain copied to `C:\PostgresTest\pgsql17` (PostgreSQL 17.11 + PostGIS 3.7.0, verified).
- Original toolchain in `%TEMP%\opencode\pgsql17` left intact.
- Baseline data directory `C:\PostgresTest\data` created and stopped cleanly.

## Administrator action (required, elevated PowerShell)

Run **only** the path exclusion — do **not** add a process exclusion
(`-ExclusionProcess "postgres.exe"` is intentionally omitted; process exclusions
can cause Defender to skip scanning files opened by that process and are
discouraged).

```powershell
Add-MpPreference -ExclusionPath "C:\PostgresTest\pgsql17"
```

Verify it applied:

```powershell
Get-MpPreference | Select-Object -ExpandProperty ExclusionPath
```

Expected output includes `C:\PostgresTest\pgsql17`.

## After the exclusion — verification (normal PowerShell, no admin)

```powershell
$pg = 'C:\PostgresTest\pgsql17\bin'
& "$pg\pg_ctl.exe" -D "C:\PostgresTest\data" -l "C:\PostgresTest\data\log.txt" -o '-p 5432' -w start
& "$pg\psql.exe" -h 127.0.0.1 -p 5432 -U postgres -d postgres -c "SELECT version();"
& "$pg\psql.exe" -h 127.0.0.1 -p 5432 -U postgres -d postgres -c "SELECT PostGIS_Full_Version();"
```

Success criteria: the `pg_ctl -w start` returns promptly (server stays running),
both queries return results, and `PostGIS_Full_Version()` reports `3.7.0`.

## Alternative (if the exclusion is not approved)

Provide a disposable PostgreSQL 17 + PostGIS 3.7 test host (Docker
`postgis/postgis:17-3.5` or a remote instance). The agent will replay migrations
001–055 there instead.

## Safety

- Scoped to a disposable test folder only; no global Defender change.
- No production Supabase, data, credentials, or signing keys are involved.
- Reversible with `Remove-MpPreference -ExclusionPath "C:\PostgresTest\pgsql17"`.
