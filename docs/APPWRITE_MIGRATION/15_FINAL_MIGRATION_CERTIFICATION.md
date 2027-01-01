# Weekend — Supabase → Appwrite: Final Migration Certification

**Date:** 2026-12-31
**Verdict:** **NO-GO** — do not migrate.

## Phase 4 GO/NO-GO evaluation

| Gate question | Answer |
|---|---|
| Can every existing database object be preserved? | **No** — 3 extensions (PostGIS) and ~30 SECURITY DEFINER functions would be lost or rewritten under Approach A; Approach B unverified |
| Can PostGIS be installed and used? | **Unverified** (Approach B); **absent** (Approach A) |
| Can all SQL functions be migrated? | **No** without a rewrite of the RLS bridge (317 `auth.uid()` refs) |
| Can user accounts be migrated without losing credentials? | **No** — passkeys cannot be transferred; sessions cannot be migrated |
| Can existing sessions be migrated? | **No** — all users must sign in again |
| Can files + ownership be preserved? | Possible, but private-photo access-control must be rebuilt |
| Can chat history and match relationships be preserved? | Possible with a verified, lossless ETL |
| Can the Flutter app use the proposed architecture? | Possible, but requires broad rewiring |
| Can the admin dashboard use it? | Possible, but requires rewiring + role verification |
| Can account deletion be implemented correctly? | Possible, but must be rebuilt and re-certified |
| Can equivalent-or-stronger security be demonstrated? | **No** — not demonstrable without a live Appwrite environment |
| Is the operating cost acceptable? | **No clear savings**; likely higher (Approach B) |

## Decision: NO-GO

**Critical reasons:**

1. **The migration does not fix the issue it was meant to fix.** EXT-04 is
   inherent to `CREATE EXTENSION postgis` under a vendor admin role. Approach A
   removes PostGIS (breaking the location engine); Approach B reproduces the
   same vendor-owned `spatial_ref_sys` PUBLIC grants. No live Appwrite test
   demonstrates otherwise.

2. **Unverifiable PostGIS on Appwrite Managed PostgreSQL.** The preferred
   architecture (Approach B) hinges on a capability that cannot be confirmed
   without an Appwrite account and managed-PostgreSQL plan, which are not
   available (BLOCKED).

3. **Lossy authentication migration.** Passkeys and sessions cannot be
   migrated; every user would face forced re-authentication and passkey
   re-enrolment — a material regression with no compensating benefit.

4. **Large, avoidable rewrite risk.** 317 RLS references, 16 Edge Functions,
   the matching triggers, and the location engine all require re-implementation.
   The authorization model must be redesigned, not translated.

5. **No security or cost benefit demonstrated.** Appwrite permissions are not
   inherently safer than RLS; a misconfigured table grant or leaked server key
   reproduces the same failure classes. Cost is comparable or higher.

## Answers to the required questions

1. Did Appwrite resolve the specific Supabase security issue? **No.**
2. Is the new backend more secure in the tested areas? **Not demonstrated.**
3. Were all user records migrated? **Not applicable (not migrated).**
4. Were all relationships preserved? **Not applicable.**
5. Were all files migrated? **Not applicable.**
6. Are authentication and sessions working? **Not applicable.**
7. Are nearby discovery and matching working? **Not applicable.**
8. Is chat working? **Not applicable.**
9. Are notifications working on physical devices? **Not applicable.**
10. Is account deletion working? **Not applicable.**
11. Is the admin dashboard fully wired? **Not applicable.**
12. Are there unresolved security issues? **Yes — EXT-04 remains on Supabase.**
13. Actual monthly operating cost? **Not materialized; analysis shows no savings.**
14. Is the original Supabase environment still recoverable? **Yes — untouched.**
15. Is Weekend ready to operate on Appwrite? **No.**

## Recommended action (least disruptive)

1. Keep Supabase as the source of truth (already intact).
2. Execute the EXT-04 vendor action in
   `docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md`.
3. Apply the staged hardening: migration 053 (mutual compatibility) and the
   coordinate-integrity/freshness/spatial-index gaps in
   `docs/FINAL_RELEASE/LOCATION_MATCHING_CERTIFICATION/UNRESOLVED_ISSUES.md`.

## Status of phases 5–11

**Not executed.** Provisioning Appwrite, migrating data, rewiring the backend,
and cutover are contingent on a GO/CONDITIONAL-GO decision. The decision is
NO-GO, so these phases are correctly not performed. No Supabase data,
credentials, or configuration was altered. No Appwrite account, project, or
credentials were created.
