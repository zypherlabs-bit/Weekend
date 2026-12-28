# Phase J SQL harness (SEC-01 / F-022)

Disposable local PostgreSQL proof for the two backend remediation migrations.
It does **not** replace the Supabase staging REST tests - it proves the SQL
semantics (roles, column grants, RLS, SECURITY DEFINER, `auth.uid()`).

## Requirements

PostgreSQL 17 binaries (`initdb`, `pg_ctl`, `psql`). No Docker and no
production access needed.

## Run

From the repository root:

```powershell
$pg = 'C:\Program Files\PostgreSQL\17\bin'
$root = Join-Path $env:TEMP 'weekend_pg_harness'

# one-time disposable cluster on port 55432
& "$pg\initdb.exe" -D "$root\data" -U postgres --auth=trust --encoding=UTF8 --no-locale
& "$pg\pg_ctl.exe" -D "$root\data" -o '"-p 55432"' -l "$root\server.log" start

& "$pg\createdb.exe" -h localhost -p 55432 -U postgres weekend_phase_j
& "$pg\psql.exe" -h localhost -p 55432 -U postgres -d weekend_phase_j `
    -v ON_ERROR_STOP=1 -f supabase/test/phase_j/phase_j_harness.sql

# teardown
& "$pg\pg_ctl.exe" -D "$root\data" stop -m immediate
```

To re-run, drop and recreate the database (`roles` are cluster-wide and the
harness creates them idempotently):

```powershell
& "$pg\dropdb.exe" -h localhost -p 55432 -U postgres --if-exists weekend_phase_j
& "$pg\createdb.exe" -h localhost -p 55432 -U postgres weekend_phase_j
```

## Reading the result

- `SEC-01 BEFORE: VULNERABLE ...` is the expected pre-fix reproduction.
- Every `PASS ...` line is an observed post-fix result.
- Any `FAIL ...` or `STILL VULNERABLE ...` notice is a gate failure.

The committed transcript is `reports/phase-j/sql_harness_evidence.txt`.
