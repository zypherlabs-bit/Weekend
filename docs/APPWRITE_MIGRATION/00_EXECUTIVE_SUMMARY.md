# Weekend — Supabase → Appwrite Migration: Executive Summary

**Date:** 2026-12-31
**Decision:** **NO-GO** (do not migrate)
**Supabase project:** `ocypgybqfushqfzisnvs` (preserved, untouched)
**Author:** independent backend/security/migration audit

## Bottom line

A migration from Supabase to Appwrite is **technically feasible in the narrow
sense** but **does not resolve the specific security issue it was intended to
fix** (EXT-04), and it **introduces large, avoidable risk** to a
deeply-Supabase-integrated application. The recommended action is to **remain
on Supabase** and pursue the already-drafted vendor action for EXT-04.

## The specific issue (EXT-04) would not be fixed

The motivating defect is `public.spatial_ref_sys` — the PostGIS EPSG metadata
table owned by `supabase_admin` with `PUBLIC` SELECT/INSERT/UPDATE/DELETE
grants that the customer role cannot revoke.

- It contains **zero user data** (only ~8,500 EPSG coordinate-system rows).
- It is a **vendor-managed object** created by the PostGIS extension install.
- Severity: **Low–Medium** (metadata disclosure, no PII, no secrets).

Both Appwrite approaches fail to resolve it:

- **Approach A (TablesDB):** eliminates PostGIS entirely, so `spatial_ref_sys`
  disappears — but only by **losing PostGIS itself**, which the location engine
  depends on for geodesic distance. This swaps a Low severity issue for a
  broken core feature.
- **Approach B (Managed PostgreSQL + PostGIS):** if PostGIS is even available,
  the Appwrite-managed install reproduces the **identical vendor-owned table +
  PUBLIC grants**, because that behavior is inherent to `CREATE EXTENSION
  postgis` under an admin role. The customer role would again be unable to
  revoke. **EXT-04 recurs.**

## Why the migration is high-risk

| Factor | Finding |
|---|---|
| Database surface | 49 tables, 3 extensions (postgis, uuid-ossp, pgcrypto) |
| RLS coupling | **317 uses of `auth.uid()`** across migrations — Supabase's JWT→PostgreSQL role bridge, which Appwrite does not provide |
| Matching engine | SQL triggers (`check_mutual_like`), `pg_advisory_xact_lock` concurrency control, unique constraints |
| Location engine | PostGIS `ST_Distance(::geography)` geodesic distance |
| Edge Functions | 16 Deno functions (auth, deletion, recovery, passkeys, notifications, ads) |
| Realtime | chat/messaging subscriptions |
| Storage | profile-photos bucket with signed-URL minting |
| Auth | email/password, passkeys, TOTP, recovery codes, trusted devices |

Migrating means re-implementing RLS (317 references), the matching triggers,
the location queries, and the auth model — a near-complete backend rewrite with
high data-integrity risk, for no demonstrated security gain.

## Blockers (exact)

1. **Appwrite PostGIS availability is unverified** — requires an Appwrite
   account and a managed-PostgreSQL plan to confirm; I do not have those
   credentials (BLOCKED).
2. **Appwrite account/payment approval** not available (BLOCKED).
3. **Auth identity migration is lossy** — passkeys cannot be transferred and
   sessions cannot be migrated; every user would need re-authentication and
   passkey re-enrolment.
4. **`auth.uid()` bridge has no Appwrite equivalent** — the RLS model must be
   redesigned around Appwrite's permission model, not translated.

## Recommended alternative (least disruptive)

1. Stay on Supabase.
2. Execute the EXT-04 vendor action already drafted in
   `docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md` (request `supabase_admin`
   revoke the `PUBLIC` grants, enable RLS on `spatial_ref_sys`, or issue a
   written disposition).
3. Apply the staged-but-unapplied hardening already in the repository:
   migration 053 (mutual compatibility) and the coordinate-integrity/freshness
   gaps documented under `docs/FINAL_RELEASE/LOCATION_MATCHING_CERTIFICATION/`.

See `15_FINAL_MIGRATION_CERTIFICATION.md` for the full certification.
