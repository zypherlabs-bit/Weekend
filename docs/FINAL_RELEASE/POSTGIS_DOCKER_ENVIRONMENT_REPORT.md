# Weekend — PostGIS Docker Environment Report

**Date:** 2027-01-01
**Status:** **VERIFIED** — disposable PostGIS environment operational.

## Environment

| Item | Value |
|---|---|
| Docker client | 29.10.2 |
| Docker Engine | 29.10.2 (WSL2 backend, kernel 6.18.58.1-microsoft-standard-WSL2, OSType linux) |
| Docker Compose | v5.8.1 |
| Image | `postgis/postgis:17-3.7` (digest `sha256:c4c424f9…`) |
| Container | `weekend-postgis-test` (id `3427f7350830`) |
| PostgreSQL | **17.12** (Debian 17.12-1.pgdg13+1) |
| PostGIS | **3.7.0** (GEOS 3.15.1, PROJ 9.9.0) |
| Database | `weekend_test` (superuser `weekend_test`), replay db `weekend_replay` |
| Volume | `weekend-postgis-data` |
| Port binding | `127.0.0.1:5433 -> 5432` (host loopback only) |
| Password | stored at `C:\Users\Admin\AppData\Local\WeekendTest\postgres-password.txt` (ACL-restricted; outside repo) |

## Verification (captured)

```
PostgreSQL 17.12 (Debian 17.12-1.pgdg13+1) on x86_64-pc-linux-gnu
POSTGIS="3.7.0 1fdbb1c" [EXTENSION] PGSQL="170" GEOS="3.15.1-CAPI-1.21.2" PROJ="9.9.0"
extname=postgis extversion=3.7.0
spatial_ref_sys row count = 8500
```

## Isolation

- Host `127.0.0.1` binding only; no external exposure.
- Windows `postgresql-x64-17` service was **not** touched.
- No production Supabase project, credentials, or data were contacted.
- The earlier `0xC0000142` (Windows Defender vs. forked `postgres.exe`) is
  **bypassed entirely** — this environment runs PostgreSQL under Linux/WSL2,
  not the Windows binary.

## Extensions available

`plpgsql 1.0`, `pgcrypto 1.3`, `uuid-ossp 1.1`, `postgis 3.7.0`.

## Deviation

None — the requested tag `postgis/postgis:17-3.7` exists and was used as-is.
