# Phase K — Production Deployment Plan

**Status: PREPARED, NOT EXECUTED. Explicit owner approval is required.**

## 1. Target

- Weekend **production** Supabase project (identity must be re-confirmed at deployment time).
- Migrations: `039_profile_coordinate_column_grants.sql`, then `040_submit_report_target_eligibility.sql`.
- Approved checksums:

```text
1b5e4876c5ecedd40b5a2f74b51ac7f314bcce3b06fb9bed310cb750b4e9a238  039
b0252c45a5a804d71ab13f4bef6fee8c39824bc8824a380842492af9baf448cb  040
```

## 2. Preconditions (all must be true)

1. Staging migration + C/D security + integration suites PASS.
2. Owner has explicitly approved:
   `Apply migrations 039 and 040 to the Weekend PRODUCTION Supabase project.`
3. A valid deployment credential exists locally (never in chat or git).
4. Latest production backup is confirmed and restore-tested in isolation.
5. Production migration history shows 039/040 **not** applied.

## 3. Backup procedure

1. Supabase Dashboard → Database → Backups: record the latest backup timestamp.
2. Download/verify the backup if the plan allows; record checksum.
3. Restore into an isolated project and run `select count(*) from profiles` and the 039/040 pre-checks.
4. Storage backup: confirm `profile-photos` objects are covered by the project's backup policy.
5. Record evidence in `reports/phase_k/evidence/backup_verification.md`.

A backup job's success message alone is not verification.

## 4. Pre-deployment read-only checks

```sql
-- grants (expect table-level SELECT = false, coordinates = false)
select has_table_privilege('authenticated','public.profiles','SELECT');
select has_column_privilege('authenticated','public.profiles','latitude','SELECT');

-- function definition (expect the 026 version with the inverted check)
select pg_get_functiondef('public.submit_report(uuid,text,text)'::regprocedure);

-- migration history
select version from supabase_migrations.schema_migrations order by version desc limit 5;

-- views exposing coordinates (expect 0 rows)
select c.table_name, c.column_name
from information_schema.columns c
join information_schema.views v on v.table_schema = c.table_schema and v.table_name = c.table_name
where c.table_schema = 'public' and c.column_name in ('latitude','longitude');
```

## 5. Deployment commands (after approval)

Using the Supabase CLI with the production project linked:

```powershell
supabase link --project-ref <prod-ref>
supabase migration list
# apply 039 only, then verify, then 040:
psql "<production connection string from the local secret store>" `
     -v ON_ERROR_STOP=1 -f supabase/migrations/039_profile_coordinate_column_grants.sql
# verify 039 (see section 6) before continuing
psql "<production connection string>" `
     -v ON_ERROR_STOP=1 -f supabase/migrations/040_submit_report_target_eligibility.sql
```

Do **not** continue to 040 if 039 fails. Do not use `db reset` on production.

## 6. Expected output

- 039: `REVOKE` ×5, `GRANT` ×2, `DO` ×2, no exception. If the DO block raises, the
  migration rolls back and nothing changes.
- 040: `CREATE FUNCTION`, `REVOKE`, `GRANT`, `COMMENT`.

## 7. Post-deployment tests

See `PRODUCTION_POST_DEPLOYMENT_VERIFICATION.md`: SEC-01 both directions,
alternate paths, F-022 matrix with independent identities, app health.

## 8. Impact assessment

| Area | Impact |
|---|---|
| Tables | `profiles` (grants), `submit_report` function |
| Roles | `anon`, `authenticated` |
| API endpoints | PostgREST `profiles` reads; `rpc/submit_report` |
| App compatibility | No client SELECTs coordinates; the owner location UPDATE keeps working; discovery RPCs are SECURITY DEFINER and unaffected |
| Downtime | None expected (grant/function replacement only) |
| Security | Closes raw-coordinate exposure; restores reporting |
| Regressions | A client that selected coordinates would break — none exists in the repository |

## 9. Rollback / forward-fix

- 039: do **not** restore the vulnerable grant. Forward-fix any over-revocation by
  granting the specific missing column.
- 040: forward-fix the function; do not restore the 026 inverted check.
- If the app shows report failures, inspect `pg_get_functiondef` and the API error
  before any further change.

## 10. Additional migrations 041/042 (separate approval required)

`041_auth_user_state_active_bans_only.sql` and
`042_discovery_ban_exclusion.sql` were found by the real-schema replay after
039/040 were approved. They are **not** covered by the approval sentence in
§2 and must not be deployed with 039/040 unless the owner explicitly approves
them too.

```text
476eca413e90113162aac35a649b9b8d7cd715bca83b6eafa5edce33e9a5d5ae  041
44a1be3c8158f546947a15261e0f28416f01a9c1bb347950c0bb8127e6de1636  042
```

- 041 re-creates the `auth_user_state` view: `CREATE VIEW`, `COMMENT`, `REVOKE`, `DO`.
- 042 re-creates `get_nearby_profiles` and `record_like`: 2 × `CREATE FUNCTION`,
  `REVOKE`/`GRANT` ×2, `COMMENT` ×2.
- Expected post-checks: an expired-ban account is reportable and discoverable;
  an actively banned account is absent from `get_nearby_profiles` and
  `search_profiles` and rejected by `record_like`; deleted accounts stay out.
- Rollback: forward-fix only. Re-creating the 022 view or the 031/032 bodies
  restores the defect.
