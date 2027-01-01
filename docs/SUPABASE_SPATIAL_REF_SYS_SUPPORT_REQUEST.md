# Supabase support request — public.spatial_ref_sys ownership (Weekend)

**Subject:** Vendor-owned `public.spatial_ref_sys` — RLS enablement requires
`supabase_admin`; requesting supported remediation path or formal exception

**Product:** Weekend — Flutter + Supabase dating/social discovery app  
**Repository:** https://github.com/zypherlabs-bit/Weekend  
**Branch:** `remediation/backend-verification-account-deletion`  
**Version:** 2.11.0+26  
**Date:** 2026-12-31 (re-verified live; originally drafted 2026-12-14)  
**Requested by:** Weekend release engineering (owner to confirm/submit)

---

## 1. Project reference

- **Production project ref:** `ocypgybqfushqfzisnvs` (read-only inspection only;
  no production data touched or modified by this session)
- **Staging project ref:** not yet provisioned (Blocker 1 — awaiting isolated
  Supabase staging project + credentials from owner)

## 2. Software versions

- **PostgreSQL:** 17 (Supabase-managed)
- **PostGIS:** 3 (installed in `public` with `extrelocatable=false`)
- **Supabase CLI:** latest (used for migration `supabase db push`)
- **Dart/Flutter:** 3.11.5 / 3.41.9

## 3. Object and ownership

- **Object:** `public.spatial_ref_sys` (PostGIS EPSG coordinate-system reference
  table; ~8,500 rows; **zero user data**)
- **Owner:** `supabase_admin` (the `postgres` role is not the owner, is not a
  member of `supabase_admin`, and is not superuser)
- **Current effective permissions:** `postgres` cannot run
  `ALTER TABLE public.spatial_ref_sys ENABLE ROW LEVEL SECURITY` — refused with
  `42501 must be owner of table`. `REVOKE SELECT ... FROM anon,
  authenticated, public` is a silent no-op because the grants were made by
  `supabase_admin`, not `postgres`.

## 4. Security finding being remediated

Supabase Security Advisor finding `rls_disabled_in_public` on
`public.spatial_ref_sys`. Held migration `029_enable_rls_spatial_ref_sys.sql`
(enables RLS with no policies, so anon/authenticated are denied all rows by
default) cannot be applied by the customer `postgres` role.

The migration:
- Enables RLS with NO policies → non-owner roles denied all rows by default
- Does NOT change ownership, GRANTs, the extension, or any index
- Does NOT use FORCE ROW LEVEL SECURITY
- Is idempotent and transaction-safe (pre/postcondition assertions)
- Rollback: `ALTER TABLE public.spatial_ref_sys DISABLE ROW LEVEL SECURITY;`

## 5. Required vendor-supported remediation

We request one of the following, in order of preference:

1. **Grant the `postgres` role sufficient privilege** to enable RLS on
   `public.spatial_ref_sys` (e.g. temporary `supabase_admin` membership or an
   owner-equivalent path) so migration 029 can be applied, **or**
2. **Apply RLS enablement on `public.spatial_ref_sys` on our behalf** via a
   vendor-supported operation, **or**
3. **Confirm in writing** that `public.spatial_ref_sys` is vendor-managed,
   document the supported security boundary, and grant a formal owner
   acceptance of the residual exception (zero user data; coordinate metadata
   only).

## 6. Security implications

- **While unremediated:** `public.spatial_ref_sys` is readable by `anon`,
  `authenticated` and `PUBLIC` through the table-level grants made by
  `supabase_admin`. It exposes EPSG coordinate reference metadata only — no
  user profiles, photos, messages, locations or relationships. Confidentiality
  impact is low; integrity risk exists only if a future migration or extension
  path writes user data into this table.
- **Customer-controlled mitigations already applied:** Migrations 043 and 044
  enforce least-privilege column grants on `public.profiles` and revoke
  anon/PUBLIC EXECUTE on self-scoped SECURITY DEFINER functions. Migration 029
  is held deliberately (not silently skipped) and tracked as an accepted
  exception pending vendor response.

## 7. Requested response

Please provide:
- confirmation of whether `public.spatial_ref_sys` is vendor-managed in this
  project,
- the supported remediation path (privilege grant or vendor-applied RLS), and
- if vendor-managed and unremediable by the customer, written confirmation of
  the supported security boundary so the owner can formally accept the residual
  exception.

Do not attempt unsupported ownership reassignment.

---

## 8. Re-verification (2026-12-31)

The exposure was re-tested against `ocypgybqfushqfzisnvs` (read-only, no-op
write probes with a non-existent `srid` filter):

| Probe | Result |
|---|---|
| anon `GET /rest/v1/spatial_ref_sys` | HTTP 200 (readable) |
| authenticated `GET` | HTTP 200 (readable) |
| anon `PATCH ...?srid=eq.99999999` | HTTP 204 (UPDATE grant confirmed, 0 rows) |
| authenticated `PATCH` | HTTP 204 (UPDATE grant confirmed, 0 rows) |

All application tables (`profiles`, `messages`, `likes`, `matches`, etc.)
continue to deny anonymous and cross-account access (HTTP 401/403). The
exposure remains confined to the vendor-owned EPSG metadata table.

## 9. How to file (exact owner action)

1. Sign in to the Supabase Dashboard for project `ocypgybqfushqfzisnvs`.
2. Open **Support** → **New ticket** (or email `support@supabase.com` from the
   owner's account).
3. Paste the subject and sections 1–7 above verbatim.
4. Attach `supabase/migrations-held/029_enable_rls_spatial_ref_sys.sql` as the
   migration to be applied vendor-side (path 2), or request the privilege grant
   (path 1), or written confirmation (path 3).
5. Record the ticket id here: `____________`.

No customer-side change can resolve EXT-04 without one of the three
vendor-supported paths above; do not drop or recreate the vendor-owned table.
