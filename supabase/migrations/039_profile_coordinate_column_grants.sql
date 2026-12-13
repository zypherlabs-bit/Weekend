-- Migration: 039_profile_coordinate_column_grants.sql
-- Finding: SEC-01 (Phase J) - raw profiles.latitude/longitude were SELECT-able
-- by any authenticated user for any other user.
--
-- ROOT CAUSE
--   Migration 006 correctly did:
--       revoke select on public.profiles from authenticated;
--       grant select (<allow-list without latitude/longitude>) ...
--   but migration 023 then wrote:
--       grant select, update (<columns>) on public.profiles to authenticated;
--   In PostgreSQL a column list binds only to the privilege that immediately
--   precedes it. That statement therefore granted TABLE-LEVEL SELECT (every
--   column, including latitude/longitude) plus column-level UPDATE. The
--   table-level SELECT re-opened the exact exposure 006 had closed, while
--   the RLS policy ("profiles are visible to authenticated users",
--   using auth.uid() is not null) allows reading every profile row.
--
-- REMEDIATION
--   Revoke table-level and per-column SELECT on the raw coordinates, then
--   re-assert the least-privilege column allow-list. UPDATE on
--   latitude/longitude is deliberately preserved: a user must still be able
--   to write their own location, which RLS restricts to their own row.
--
-- COMPATIBILITY
--   The Flutter client never selects latitude/longitude from profiles (every
--   .from('profiles').select(...) call site uses an explicit column list) and
--   never requests a representation from the location UPDATE. Discovery
--   distance is computed inside SECURITY DEFINER RPCs, which run as the
--   function owner and are unaffected by these grants.
--
-- VERIFICATION
--   The DO block at the end fails the migration if table-level SELECT or any
--   latitude/longitude SELECT privilege survives, or if a required public
--   column is no longer readable. Apply on staging first, then re-run
--   PROFILE-03 (two independent accounts A/B) before production.

-- ------------------------------------------------------------
-- 1. Remove every SELECT path to the raw coordinates
-- ------------------------------------------------------------
revoke select (latitude, longitude) on public.profiles from anon;
revoke select (latitude, longitude) on public.profiles from authenticated;

-- Table-level SELECT (the 023 drift) as well as any PUBLIC grant.
revoke select on public.profiles from anon;
revoke select on public.profiles from authenticated;
revoke select on public.profiles from public;

-- ------------------------------------------------------------
-- 2. Re-assert the least-privilege column allow-list
--    (same list as 038 SECTION 7, minus latitude/longitude)
-- ------------------------------------------------------------
grant select (
    id, display_name, date_of_birth, gender, bio, city, locality, country,
    relationship_intent, verification_status, is_photo_verified, trust_score,
    profile_completion, created_at, updated_at, last_active_at, referral_code,
    interested_in, languages, smoking, drinking, exercise, children, pets,
    height_cm, education_level, prompts, occupation, education,
    favorite_music, ideal_weekend, dating_profile_activated,
    has_minimum_photos, deleted_at, is_active
) on public.profiles to authenticated;

-- UPDATE stays column-scoped. latitude/longitude remain writable so the
-- owner can set their own location; RLS limits it to auth.uid() = id.
grant update (
    display_name, date_of_birth, gender, bio, city, locality, country,
    relationship_intent, occupation, education, favorite_music, ideal_weekend,
    interested_in, languages, smoking, drinking, exercise, children, pets,
    height_cm, education_level, prompts, latitude, longitude, referral_code
) on public.profiles to authenticated;

-- ------------------------------------------------------------
-- 3. Self-verifying guard: fail closed if the exposure returns
-- ------------------------------------------------------------
do $$
begin
    if has_table_privilege('authenticated', 'public.profiles', 'SELECT') then
        raise exception
            'SEC-01 not fixed: authenticated still has table-level SELECT on public.profiles';
    end if;

    if has_column_privilege('authenticated', 'public.profiles', 'latitude', 'SELECT')
       or has_column_privilege('authenticated', 'public.profiles', 'longitude', 'SELECT') then
        raise exception
            'SEC-01 not fixed: authenticated can still SELECT raw profile coordinates';
    end if;

    if has_column_privilege('anon', 'public.profiles', 'latitude', 'SELECT')
       or has_column_privilege('anon', 'public.profiles', 'longitude', 'SELECT') then
        raise exception
            'SEC-01 not fixed: anon can still SELECT raw profile coordinates';
    end if;

    -- The app's explicit profile column lists must keep working.
    if not has_column_privilege('authenticated', 'public.profiles', 'display_name', 'SELECT')
       or not has_column_privilege('authenticated', 'public.profiles', 'city', 'SELECT')
       or not has_column_privilege('authenticated', 'public.profiles', 'referral_code', 'SELECT') then
        raise exception
            'SEC-01 remediation over-revoked: a required public profile column is no longer readable';
    end if;
end $$;

-- ------------------------------------------------------------
-- 4. Alternate-path audit: no public view may expose raw coordinates
-- ------------------------------------------------------------
do $$
declare
    r record;
begin
    for r in
        select c.table_name, c.column_name
        from information_schema.columns c
        join information_schema.views v
          on v.table_schema = c.table_schema
         and v.table_name = c.table_name
        where c.table_schema = 'public'
          and c.column_name in ('latitude', 'longitude')
    loop
        raise exception
            'SEC-01 alternate path: view public.% exposes raw column %',
            r.table_name, r.column_name;
    end loop;
end $$;
