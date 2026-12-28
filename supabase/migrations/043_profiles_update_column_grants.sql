-- ============================================================
-- 043 - profiles UPDATE column grants (least privilege)
-- ============================================================
-- FINDING (residual from 038/039)
--   `authenticated` still held TABLE-LEVEL UPDATE on public.profiles.
--   Supabase grants ALL on new public tables to the API roles through
--   ALTER DEFAULT PRIVILEGES; migrations 006/038/039 narrowed SELECT and
--   added column-level UPDATE grants, but never revoked the table-level
--   UPDATE. In PostgreSQL a table-level privilege covers every column, so
--   the column allow-list was decorative: the owner of a row could write
--   backend-owned columns through PostgREST.
--
--   RLS ("users can update own profile") still confined the write to the
--   caller's own row, and protect_profile_columns() blocked
--   verification_status / trust_score / profile_completion. Everything
--   else was writable by the client, including:
--     is_active, deleted_at, dating_profile_activated, is_photo_verified,
--     has_minimum_photos, updated_at, created_at, id, and every other
--     column of the table.
--
-- REMEDIATION
--   * Revoke table-level UPDATE from anon, authenticated and PUBLIC.
--   * Revoke TRUNCATE / REFERENCES / TRIGGER from the API roles: PostgREST
--     never needs them and TRUNCATE bypasses RLS entirely.
--   * Re-grant UPDATE only on the columns the product actually lets a user
--     edit (same list as 038/039, minus referral_code, plus last_active_at).
--   * Keep SELECT and INSERT exactly as they were.
--   * Do not touch RLS and do not modify any row.
--
-- WHY last_active_at IS INCLUDED
--   DiscoveryRepository.updateLocation() writes latitude, longitude, city,
--   locality, country and last_active_at in one UPDATE. Without the grant
--   the whole location save would fail. It is an activity timestamp, not an
--   authorization or moderation field, and RLS still limits it to the
--   caller's own row.
--
-- WHY referral_code IS REMOVED
--   It is generated server-side (assign_referral_code_on_insert) and the
--   Flutter client only ever reads it. No workflow updates it.
--
-- COMPATIBILITY
--   Every column written by the Flutter client (buildProfilePayload,
--   updateDateOfBirth, _applyPendingSignupDetails, updateLocation,
--   languages update) is in the allow-list below. Backend workflows run as
--   service_role or inside SECURITY DEFINER functions and are unaffected.
--
-- VERIFICATION
--   The DO block at the end fails the migration (and therefore the deploy)
--   if table-level UPDATE or any protected-column UPDATE survives for
--   anon/authenticated/PUBLIC, or if a required editable column lost its
--   grant. Regression coverage: supabase/test/local/15_pre_fix_probes.sql,
--   20_security.sql and the PostgREST probes in run_local_real_schema.ps1.
-- ============================================================

-- ------------------------------------------------------------
-- 1. Remove the broad UPDATE privilege
-- ------------------------------------------------------------
revoke update on public.profiles from anon;
revoke update on public.profiles from authenticated;
revoke update on public.profiles from public;

-- Non-DML privileges the API roles never need. TRUNCATE bypasses RLS.
revoke truncate, references, trigger on public.profiles from anon;
revoke truncate, references, trigger on public.profiles from authenticated;
revoke truncate, references, trigger on public.profiles from public;

-- ------------------------------------------------------------
-- 2. Restore UPDATE only for user-editable columns
-- ------------------------------------------------------------
grant update (
    display_name, date_of_birth, gender, bio, city, locality, country,
    relationship_intent, occupation, education, favorite_music, ideal_weekend,
    interested_in, languages, smoking, drinking, exercise, children, pets,
    height_cm, education_level, prompts, latitude, longitude, last_active_at
) on public.profiles to authenticated;

-- ------------------------------------------------------------
-- 3. Fail closed if the broad privilege or a protected column returns
-- ------------------------------------------------------------
do $$
declare
    v_protected text[] := array[
        'id', 'is_active', 'deleted_at', 'dating_profile_activated',
        'verification_status', 'is_photo_verified', 'trust_score',
        'profile_completion', 'has_minimum_photos', 'referral_code',
        'created_at', 'updated_at'
    ];
    v_required text[] := array[
        'display_name', 'date_of_birth', 'gender', 'bio', 'city', 'locality',
        'country', 'relationship_intent', 'occupation', 'education',
        'favorite_music', 'ideal_weekend', 'interested_in', 'languages',
        'smoking', 'drinking', 'exercise', 'children', 'pets', 'height_cm',
        'education_level', 'prompts', 'latitude', 'longitude', 'last_active_at'
    ];
    v_col text;
begin
    if has_table_privilege('authenticated', 'public.profiles', 'UPDATE') then
        raise exception '043 not fixed: authenticated still has table-level UPDATE on public.profiles';
    end if;
    if has_table_privilege('anon', 'public.profiles', 'UPDATE') then
        raise exception '043 not fixed: anon still has table-level UPDATE on public.profiles';
    end if;

    -- PUBLIC is a pseudo-role, not a role name, so inspect the ACL directly.
    if exists (
        select 1
        from pg_class c
        cross join lateral aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
        where c.oid = 'public.profiles'::regclass
          and a.grantee = 0
          and a.privilege_type = 'UPDATE'
    ) then
        raise exception '043 not fixed: PUBLIC still has table-level UPDATE on public.profiles';
    end if;

    foreach v_col in array v_protected loop
        if has_column_privilege('authenticated', 'public.profiles', v_col, 'UPDATE') then
            raise exception '043 not fixed: authenticated can UPDATE protected column %', v_col;
        end if;
        if has_column_privilege('anon', 'public.profiles', v_col, 'UPDATE') then
            raise exception '043 not fixed: anon can UPDATE protected column %', v_col;
        end if;
    end loop;

    foreach v_col in array v_required loop
        if not has_column_privilege('authenticated', 'public.profiles', v_col, 'UPDATE') then
            raise exception '043 over-revoked: authenticated lost UPDATE on editable column %', v_col;
        end if;
    end loop;

    -- service_role is the trusted backend and must keep full UPDATE.
    if not has_table_privilege('service_role', 'public.profiles', 'UPDATE') then
        raise exception '043 over-revoked: service_role lost UPDATE on public.profiles';
    end if;
end $$;

-- ============================================================
-- END OF MIGRATION 043
-- ============================================================
