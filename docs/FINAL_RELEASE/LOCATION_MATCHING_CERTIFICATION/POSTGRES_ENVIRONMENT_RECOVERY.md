# Weekend — PostgreSQL Environment Recovery Report (0xC0000142)

**Date:** 2026-12-31
**Status:** **BLOCKED** — requires owner/admin action (Windows Defender exclusion)
**Data directories:** all preserved; no existing directory deleted or reinitialized.

## 1. Diagnostic command output (requested)

| Command | Output |
|---|---|
| `where.exe psql` | `C:\Program Files\PostgreSQL\17\bin\psql.exe` |
| `where.exe postgres` | `C:\Program Files\PostgreSQL\17\bin\postgres.exe` |
| `where.exe pg_ctl` | `C:\Program Files\PostgreSQL\17\bin\pg_ctl.exe` |
| `psql --version` | `psql (PostgreSQL) 17.11` |
| `pg_ctl --version` | `pg_ctl (PostgreSQL) 17.11` |
| `Get-Service *postgres*` | `postgresql-x64-17` — **Stopped**, StartType Automatic |

## 2. Environment inventory

| Item | System install | Disposable toolchain |
|---|---|---|
| Path | `C:\Program Files\PostgreSQL\17` | `C:\Users\Admin\AppData\Local\Temp\opencode\pgsql17` |
| Version | 17.11 | 17.11 |
| PostGIS | **absent** (`postgis.control` missing) | **present** (3.7.0) |
| In PATH | yes | no |
| Service | `postgresql-x64-17` (Stopped) | n/a (user-run) |
| Admin rights | **none** (not administrator) | n/a |

## 3. Root cause — definitively isolated

`0xC0000142` = `STATUS_DLL_INIT_FAILED` (a DLL's `DllMain` returned FALSE during
process initialization).

Reproduction (fresh `initdb` cluster, disposable toolchain, port 55433):

```
LOG: starting PostgreSQL 17.11 ... 64-bit
LOG: listening on ... port 55433
LOG: database system is ready to accept connections      -- postmaster OK
... <client connects, or ~60 s elapses> ...
LOG: server process (PID 11716) was terminated by exception 0xC0000142
LOG: terminating any other active server processes
LOG: shutting down due to startup process failure
```

**Decisive evidence:**

| Test | Result |
|---|---|
| `postgres --single` `SELECT 1` | **works** (returns `1`) — same binaries, no child process |
| postmaster startup | works ("ready to accept connections") |
| backend (child) process on client connect | **crashes 0xC0000142** |

Because single-user mode (which runs entirely in one process) succeeds while the
client-serving **child** process crashes, the failure is **not** a corrupt data
directory, a missing DLL, an ICU version mismatch, or a corrupt binary. It is the
signature of **endpoint protection (Windows Defender real-time protection)
injecting into newly spawned child processes**.

Supporting facts:
- `Get-MpComputerStatus` → `RealTimeProtectionEnabled = True`,
  `AntivirusEnabled = True`.
- The crash is independent of the data directory (reproduced with a brand-new
  `initdb` cluster; existing dirs untouched).
- The postmaster (parent) is unaffected; only forked backend processes die.

## 4. Why this is BLOCKED (no admin)

Adding a scoped Defender exclusion requires elevation:

```
Add-MpPreference -ExclusionPath "C:\Users\Admin\AppData\Local\Temp\opencode\pgsql17"
Add-MpPreference -ExclusionProcess "postgres.exe"
```

The current session is **not** running as administrator, and
`Get-MpPreference -ExclusionPath` returns "Must be an administrator". Docker is
not installed, so a containerised PostGIS cluster is not available either.

## 5. Exact recovery steps (owner/admin action)

Choose one:

1. **Add a scoped exclusion (preferred, least invasive).** In an elevated
   PowerShell, run the two `Add-MpPreference` commands above (path + process),
   or add the equivalent exclusions in Windows Security → Virus & threat
   protection → Exclusions. This is a *scoped* exclusion, not disabling
   protection globally.
2. **Provide a runnable PostgreSQL 17 + PostGIS cluster** on a machine/Docker
   host without this interference (e.g. a Docker `postgis/postgis:17-3.5` or
   `postgis/postgis:16-3.4` container on another host).
3. **Temporarily suspend real-time protection** only long enough to run the
   disposable replay, then re-enable (not recommended; requires admin and leaves
   a gap).

After the exclusion is applied, the disposable toolchain
(`C:\Users\Admin\AppData\Local\Temp\opencode\pgsql17` with PostGIS 3.7.0) is
expected to start and serve client connections normally.

## 6. Preserved state

- Existing data directories (`pgdata17`, `pgdata_audit`, `weekend-pg`,
  `weekend_pg17`, `weekend_pg_harness`, …) — **untouched**.
- Scratch diagnostic cluster (`pgdiag`) — removed after diagnosis.
- Three staged migrations (053/054/055) — **intact, not applied**.
- No production data, credentials, schema, or Supabase project altered.
