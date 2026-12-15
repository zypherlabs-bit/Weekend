# Phase K — Staging Two-Identity Security Verification

**Status: BLOCKED for staging REST tests. Local SQL-level verification: PASS.**

## 1. Why staging could not run

No staging project exists, no accounts C/D exist, and no valid Supabase
credential is available. See `STAGING_ENVIRONMENT_REPORT.md`.

## 2. Local verification (executed)

Two independent identities were used in both directions on a disposable
PostgreSQL 17.11 cluster with Supabase-compatible roles, RLS and `auth.uid()`.
Migrations 039 and 040 were applied exactly as committed.

### SEC-01

| Test | Result |
|---|---|
| A reads B coordinates (before 039) | VULNERABLE (reproduced) |
| A cannot read B coordinates (after) | PASS |
| B cannot read A coordinates (after, reverse direction) | PASS |
| `SELECT *` from profiles | denied (PASS) |
| `WHERE latitude` / `ORDER BY longitude` | denied (PASS) |
| Public profile columns readable | PASS |
| Owner location update | 1 row |
| Cross-account coordinate update (both directions) | 0 rows |
| Non-granted column update | denied (PASS) |
| anon access | denied (PASS) |
| SECURITY DEFINER distance RPC | works (PASS) |

### F-022

| Test | Result |
|---|---|
| Active target (before 040) | rejected (reproduced) |
| Active target (after) | accepted |
| Duplicate report (same and different category) | 1 row stored |
| Deleted / banned / unknown / null target | rejected |
| Self report | rejected |
| Invalid category | rejected |
| Unauthenticated caller | rejected |
| Rate limit (20/24h) | enforced |
| Rate limit is per reporter | PASS (B unaffected by A) |
| Reverse direction B reports A | accepted |
| Target cannot read the reporter's report | 0 rows |
| Rejected target writes nothing | 0 rows |

Transcripts: `reports/phase_k/evidence/two_identity_harness.txt`,
`two_identity_harness_phase_k.txt`.

## 3. Staging REST matrix (to run once C/D exist)

Accounts C and D, independent JWTs and sessions:

1. As C, `GET /rest/v1/profiles?select=latitude,longitude&id=eq.<D>` → 401/403.
2. As C, `GET /rest/v1/profiles?select=id,display_name,city&id=eq.<D>` → 200, no coordinates.
3. As D, repeat against C (both directions).
4. As C, `PATCH /rest/v1/profiles?id=eq.<D>` with coordinates → 0 rows affected.
5. As C, `PATCH` own coordinates → 1 row.
6. Discovery RPCs as C → 200, distance only, no coordinates.
7. `submit_report` matrix with C and D (valid, self, deleted, banned, unknown, null, invalid category, duplicate, unauthenticated, rate-limited).
8. Reports visibility: C cannot read D's private reports.

Expected statuses are documented above from the SQL layer. REST status mapping
must be recorded exactly when executed.
