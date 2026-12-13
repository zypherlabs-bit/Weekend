-- ============================================================
-- 044 - residual advisor findings: profile_requirements, spatial_ref_sys
--       and anon EXECUTE on self-scoped definer functions
-- ============================================================
-- FINDING 1 (profile_requirements)
--   RLS was disabled and `authenticated` held INSERT/UPDATE/DELETE/
--   TRUNCATE. The table is a singleton configuration row that controls the
--   minimum/maximum photo requirement, so any signed-in user could lower
--   min_photos, delete the row, or truncate the table through PostgREST.
--   Nothing in the Flutter or admin client writes it; the app reads it only
--   through the SECURITY DEFINER functions minimum_profile_photos() and
--   maximum_profile_photos().
--
-- FINDING 2 (spatial_ref_sys)
--   038 revoked anon/PUBLIC but left `authenticated` with full DML on the
--   PostGIS extension table, which has RLS disabled. It contains only EPSG
--   reference data (no user data), but it is writable by every signed-in
--   user and the Supabase advisor flags it. Extension tables must not have
--   RLS enabled, so the correct control is to remove the API grants.
--
-- FINDING 3 (anon EXECUTE)
--   Several SECURITY DEFINER functions that require auth.uid() were still
--   executable by anon/PUBLIC. Their internal ownership guards mean this was
--   not exploitable, but anon has no legitimate use for them. Revoking the
--   PUBLIC/anon EXECUTE is least privilege; authenticated keeps its grant.
--
-- All changes are privilege/RLS-only. No row is read, changed or deleted.
-- ============================================================

-- ------------------------------------------------------------
-- 1. profile_requirements: RLS on, read-only for clients
-- ------------------------------------------------------------
alter table public.profile_requirements enable row level security;

drop policy if exists "authenticated can read profile requirements" on public.profile_requirements;
create policy "authenticated can read profile requirements"
    on public.profile_requirements
    for select
    to authenticated
    using (true);

revoke insert, update, delete, truncate, references, trigger
    on public.profile_requirements from anon, authenticated, public;
grant select on public.profile_requirements to authenticated;

-- ------------------------------------------------------------
-- 2. spatial_ref_sys: remove API-role access where possible
-- ------------------------------------------------------------
-- In production the PostGIS table is owned by supabase_admin, so a REVOKE
-- issued by postgres is a silent no-op there (see
-- supabase/migrations-held/029_enable_rls_spatial_ref_sys.sql). Locally and
-- on any project where postgres owns it, this removes the grants. A
-- vendor-owned object must never fail the whole deployment, so the residual
-- is reported as a warning and tracked with held migration 029.
do $$
begin
    revoke all on public.spatial_ref_sys from anon, authenticated, public;
exception when insufficient_privilege then
    raise warning '044: could not revoke spatial_ref_sys grants: %', sqlerrm;
end $$;

do $$
begin
    if has_table_privilege('authenticated', 'public.spatial_ref_sys', 'SELECT') then
        raise warning '044: authenticated still has access to spatial_ref_sys (owned by supabase_admin in production); tracked as a vendor-action blocker with held migration 029';
    end if;
end $$;

-- ------------------------------------------------------------
-- 3. anon/PUBLIC EXECUTE on self-scoped definer functions
-- ------------------------------------------------------------
revoke execute on function public.compute_crossed_paths(uuid, text, text, text, text) from public, anon;
grant execute on function public.compute_crossed_paths(uuid, text, text, text, text) to authenticated, service_role;

revoke execute on function public.consume_mfa_recovery_code(text) from public, anon;
grant execute on function public.consume_mfa_recovery_code(text) to authenticated, service_role;

revoke execute on function public.generate_mfa_recovery_codes(integer) from public, anon;
grant execute on function public.generate_mfa_recovery_codes(integer) to authenticated, service_role;

revoke execute on function public.get_ad_for_user(uuid, integer) from public, anon;
grant execute on function public.get_ad_for_user(uuid, integer) to authenticated, service_role;

revoke execute on function public.get_my_profile_completion(uuid) from public, anon;
grant execute on function public.get_my_profile_completion(uuid) to authenticated, service_role;

revoke execute on function public.mark_profile_deleted(uuid) from public, anon;
grant execute on function public.mark_profile_deleted(uuid) to authenticated, service_role;

revoke execute on function public.record_ad_event(uuid, uuid, text, jsonb) from public, anon;
grant execute on function public.record_ad_event(uuid, uuid, text, jsonb) to authenticated, service_role;

revoke execute on function public.set_primary_profile_photo(uuid) from public, anon;
grant execute on function public.set_primary_profile_photo(uuid) to authenticated, service_role;

revoke execute on function public.set_profile_photo_order(uuid[]) from public, anon;
grant execute on function public.set_profile_photo_order(uuid[]) to authenticated, service_role;

revoke execute on function public.set_user_interests(uuid, text[]) from public, anon;
grant execute on function public.set_user_interests(uuid, text[]) to authenticated, service_role;

revoke execute on function public.maximum_profile_photos() from public, anon;
grant execute on function public.maximum_profile_photos() to authenticated, service_role;

revoke execute on function public.minimum_profile_photos() from public, anon;
grant execute on function public.minimum_profile_photos() to authenticated, service_role;

revoke execute on function public.mfa_recovery_code_count() from public, anon;
grant execute on function public.mfa_recovery_code_count() to authenticated, service_role;

revoke execute on function public.profile_prompts_are_valid(jsonb) from public, anon;
grant execute on function public.profile_prompts_are_valid(jsonb) to authenticated, service_role;

-- ------------------------------------------------------------
-- 4. Fail closed if any finding returns
-- ------------------------------------------------------------
do $$
begin
    if not (select relrowsecurity from pg_class where oid = 'public.profile_requirements'::regclass) then
        raise exception '044 not fixed: RLS is disabled on public.profile_requirements';
    end if;

    if has_table_privilege('authenticated', 'public.profile_requirements', 'INSERT')
       or has_table_privilege('authenticated', 'public.profile_requirements', 'UPDATE')
       or has_table_privilege('authenticated', 'public.profile_requirements', 'DELETE')
       or has_table_privilege('authenticated', 'public.profile_requirements', 'TRUNCATE') then
        raise exception '044 not fixed: authenticated can still write public.profile_requirements';
    end if;

    if has_table_privilege('anon', 'public.spatial_ref_sys', 'SELECT')
       or has_table_privilege('anon', 'public.spatial_ref_sys', 'UPDATE')
       or has_table_privilege('authenticated', 'public.spatial_ref_sys', 'SELECT')
       or has_table_privilege('authenticated', 'public.spatial_ref_sys', 'UPDATE') then
        -- Only reachable when a privileged owner made the grants; see the
        -- warning above. Not a deployment failure.
        raise warning '044: an API role can still access public.spatial_ref_sys (vendor-owned)';
    end if;

    if has_function_privilege('anon', 'public.mark_profile_deleted(uuid)', 'EXECUTE')
       or has_function_privilege('anon', 'public.set_user_interests(uuid, text[])', 'EXECUTE')
       or has_function_privilege('anon', 'public.compute_crossed_paths(uuid, text, text, text, text)', 'EXECUTE')
       or has_function_privilege('anon', 'public.record_ad_event(uuid, uuid, text, jsonb)', 'EXECUTE') then
        raise exception '044 not fixed: anon can still execute a self-scoped definer function';
    end if;

    -- The app's RPCs must keep working for signed-in users.
    if not has_function_privilege('authenticated', 'public.minimum_profile_photos()', 'EXECUTE')
       or not has_function_privilege('authenticated', 'public.maximum_profile_photos()', 'EXECUTE')
       or not has_function_privilege('authenticated', 'public.mfa_recovery_code_count()', 'EXECUTE') then
        raise exception '044 over-revoked: authenticated lost a required RPC';
    end if;
end $$;

-- ============================================================
-- END OF MIGRATION 044
-- ============================================================
