# Weekend — Security Comparison: Supabase vs Appwrite (Phase 2)

**Date:** 2026-12-31

## Methodology

Supabase findings are from the repository audit plus **live access tests**
already performed against `ocypgybqfushqfzisnvs` (see
`docs/FINAL_RELEASE/BLOCKER_CLOSURE_CERTIFICATION_2026-12-31.md`). Appwrite
findings are from documented platform capabilities; Appwrite could **not** be
live-tested because no Appwrite project/credentials are available (BLOCKED).

## EXT-04 (`spatial_ref_sys`) — verified live on Supabase

| Test | Result |
|---|---|
| anon read `spatial_ref_sys` | HTTP 200 (exposed) |
| authenticated read | HTTP 200 (exposed) |
| anon write (PATCH, no-op filter) | HTTP 204 (UPDATE grant) |
| authenticated write | HTTP 204 (UPDATE grant) |
| table owner | `supabase_admin` (vendor) |
| application tables (profiles, messages, likes, …) | 401/403 for anon; cross-account read denied |

**Conclusion:** the exposure is confined to the vendor-owned PostGIS metadata
table; all application tables remain independently protected. EXT-04 is a
**vendor-ownership artifact**, not a defect in the application's RLS model.

## Comparison matrix

| Security area | Current Supabase | Proposed Appwrite (A/B) | Assessment |
|---|---|---|---|
| DB privileges | Postgres roles; anon/authenticated/service_role | A: TableDB perms; B: Postgres roles | B can be equivalent if roles configured |
| Row isolation | RLS via `auth.uid()` (317 refs) | A: row-level perms (different model); B: RLS but no `auth.uid()` bridge | **must be redesigned, not translated** |
| Anonymous access | denied on all app tables | verifiable | needs live test |
| Cross-account access | denied (verified) | verifiable | needs live test |
| Storage access | bucket + signed URLs | Storage buckets + perms | roughly equivalent |
| API authorization | SECURITY DEFINER RPCs | Functions + scoped keys | requires careful re-implementation |
| Secret mgmt | env vars in Edge Functions | env vars in Functions | equivalent |
| Session security | GoTrue JWT | Appwrite session/JWT | equivalent in kind |
| Rate limiting | app-level (auth_rate_limit, deletion_rate_limits) | platform + app-level | equivalent |
| Account deletion | verified end-to-end | must re-implement | high risk |
| Audit logging | deletion_audit, moderation_events | re-implement | high risk |
| Backups/PITR | Supabase managed | Appwrite managed PG | equivalent (if plan selected) |
| **PostGIS** | **present + used** | **A: absent; B: unverified** | **decisive risk** |
| **EXT-04** | **present (vendor)** | **A: N/A (no PostGIS); B: recurs** | **not fixed** |

## Key conclusions

1. **Appwrite is not automatically safer.** Appwrite table-level permissions
   can expose every row if misconfigured, and a server API key bypasses user
   permission checks — the same failure classes the task warns against. The
   security of the migration depends entirely on correct re-implementation,
   not on the platform.

2. **The 317 `auth.uid()` references are the binding constraint.** Supabase
   injects the caller's user id into PostgreSQL via the JWT/`authenticator`
   role, which RLS reads directly. Appwrite has no equivalent bridge. Every
   ownership predicate must be rewritten against Appwrite's model (JWT claims
   or an explicit `user_id` argument), which is a large, error-prone surface.

3. **EXT-04 is not resolved by migration.** It is inherent to `CREATE
   EXTENSION postgis` under a vendor admin role. Approach A removes PostGIS
   (and therefore the location engine); Approach B reproduces the same
   vendor-owned table if PostGIS is installed by the managed provider.

4. **Equivalent-or-stronger security is not demonstrated** — it cannot be,
   without a live Appwrite environment to test against.

## Verdict on security

The migration offers **no demonstrated security improvement** and **reintroduces
risk** by forcing a rewrite of the authorization model. The specific EXT-04
issue is better resolved by the vendor action already drafted for Supabase.
