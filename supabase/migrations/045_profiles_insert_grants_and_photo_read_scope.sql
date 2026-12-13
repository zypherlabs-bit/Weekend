-- ============================================================
-- 045 - profiles INSERT least privilege (V-05) and approved-photo
--       read scope (V-06)
-- ============================================================
-- V-05 (profile INSERT privilege)
--   `authenticated` held TABLE-LEVEL INSERT on public.profiles. Supabase's
--   default privileges grant ALL on new public tables to the API roles, and
--   043 only narrowed UPDATE. The protection trigger is UPDATE-only and the
--   RLS INSERT policy ("users can insert own profile") checks only `id`, so a
--   signed-in user could insert a row for themselves carrying forged
--   backend-owned values: is_active, deleted_at, dating_profile_activated,
--   verification_status, is_photo_verified, trust_score, profile_completion,
--   has_minimum_photos, referral_code, created_at, updated_at.
--
--   The legitimate client INSERT path is orphan recovery only:
--   ProfileRepository.saveProfileWithRecovery() inserts with the same
--   payload it would have UPDATEd (buildProfilePayload) plus the session's
--   own id. The normal signup path is handle_new_user(), a SECURITY DEFINER
--   trigger owned by the database owner, so it does not use client grants.
--
--   REMEDIATION: revoke table-level INSERT and grant INSERT only on `id`
--   plus the same user-editable columns allowed by 043. Backend-owned
--   columns keep their server defaults and can no longer be supplied by a
--   client. service_role keeps full INSERT for trusted backend work.
--
-- V-06 (anonymous approved-photo read scope)
--   The storage SELECT policy was created without a `to` clause, so it
--   applied to PUBLIC, which includes `anon`. Approved photos are meant to be
--   readable by signed-in users only; the Flutter app requires a session and
--   the private bucket is delivered through short-lived signed URLs minted by
--   the get-photo-urls Edge Function. The policy also ignored the photo
--   owner's account state and block relationships, and get-photo-urls signed
--   approved photos for blocked/suspended/deleted owners.
--
--   REMEDIATION:
--     * Storage policies are scoped to `authenticated` (anon is denied).
--     * Approved photos are readable only while the owner's profile is
--       active, not deleted, not currently banned and not in a block
--       relationship with the caller. The predicate is the SECURITY DEFINER
--       function can_view_profile_media(uuid); it returns a boolean only.
--     * Own-folder read/write policies keep the existing ownership check and
--       additionally reject `.`/`..` path segments.
--     * The get-photo-urls Edge Function is updated in the same change to use
--       the same account-state and block rules before signing a URL.
--   The bucket stays PRIVATE (018). Signed URLs remain bearer tokens until
--   their TTL expires (3600 s); that residual is documented in the final
--   report because a signed URL cannot be revoked individually.
--
-- V-03 (spatial_ref_sys ownership)
--   PostGIS owns no user data here, but in the production project the table
--   is owned by supabase_admin, so a migration executed as postgres cannot
--   REVOKE its grants. This migration does not reassign ownership. It records
--   the effective state and raises a warning when the vendor-owned residual is
--   present; held migration 029 and the vendor-exception document track it.
--
-- All changes are privilege/RLS/policy-only. No application row is read,
-- changed or deleted.
--
-- ROLLBACK
--   Privilege changes are reversible by re-granting the original privileges
--   (INSERT on public.profiles to authenticated; the 018 policy definitions
--   for storage.objects). That would restore the vulnerabilities, so the
--   recommended rollback is a forward fix. The helper function can be dropped
--   after restoring the old policies.
-- ============================================================

-- ------------------------------------------------------------
-- 1. V-05: remove table-level INSERT and restore column-scoped INSERT
-- ------------------------------------------------------------
revoke insert on public.profiles from anon;
revoke insert on public.profiles from authenticated;
revoke insert on public.profiles from public;

grant insert (
    id, display_name, date_of_birth, gender, bio, city, locality, country,
    relationship_intent, occupation, education, favorite_music, ideal_weekend,
    interested_in, languages, smoking, drinking, exercise, children, pets,
    height_cm, education_level, prompts, latitude, longitude, last_active_at
) on public.profiles to authenticated;

-- ------------------------------------------------------------
-- 2. V-06: account-state predicate for media visibility
-- ------------------------------------------------------------
-- Read-only boolean predicate. SECURITY DEFINER so it can consult the
-- ban/deletion registry (auth_user_state) and every block row regardless of
-- the caller's RLS grants. It returns no row data.
create or replace function public.can_view_profile_media(p_owner uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
    select
        p_owner is not null
        and exists (
            select 1 from public.profiles p
            where p.id = p_owner
              and p.is_active
              and p.deleted_at is null
        )
        and not exists (
            select 1 from public.auth_user_state s
            where s.user_id = p_owner
        )
        and (
            auth.uid() is null
            or not exists (
                select 1 from public.blocks b
                where (b.blocker_id = auth.uid() and b.blocked_id = p_owner)
                   or (b.blocker_id = p_owner and b.blocked_id = auth.uid())
            )
        );
$$;

revoke execute on function public.can_view_profile_media(uuid) from public, anon;
grant execute on function public.can_view_profile_media(uuid)
    to authenticated, service_role;

-- ------------------------------------------------------------
-- 3. V-06: storage policies - authenticated only, state-aware reads
-- ------------------------------------------------------------
drop policy if exists "Users can read approved profile photos" on storage.objects;
create policy "Users can read approved profile photos"
    on storage.objects for select
    to authenticated
    using (
        bucket_id = 'profile-photos'
        and (
            exists (
                select 1 from public.profile_photos pp
                where pp.storage_path = name
                  and pp.moderation_status = 'approved'
                  and public.can_view_profile_media(pp.user_id)
            )
            or auth.uid()::text = (storage.foldername(name))[1]
        )
    );

drop policy if exists "Users can upload to own profile folder" on storage.objects;
create policy "Users can upload to own profile folder"
    on storage.objects for insert
    to authenticated
    with check (
        bucket_id = 'profile-photos'
        and auth.uid()::text = (storage.foldername(name))[1]
        and name !~ '(^|/)\.\.?(/|$)'
    );

drop policy if exists "Users can update own profile photos" on storage.objects;
create policy "Users can update own profile photos"
    on storage.objects for update
    to authenticated
    using (
        bucket_id = 'profile-photos'
        and auth.uid()::text = (storage.foldername(name))[1]
        and name !~ '(^|/)\.\.?(/|$)'
    );

drop policy if exists "Users can delete own profile photos" on storage.objects;
create policy "Users can delete own profile photos"
    on storage.objects for delete
    to authenticated
    using (
        bucket_id = 'profile-photos'
        and auth.uid()::text = (storage.foldername(name))[1]
    );

-- ------------------------------------------------------------
-- 4. V-03: record vendor-owned spatial_ref_sys state (no ownership change)
-- ------------------------------------------------------------
do $$
declare
    v_owner text;
begin
    select pg_get_userbyid(c.relowner) into v_owner
    from pg_class c
    where c.oid = 'public.spatial_ref_sys'::regclass;

    if v_owner <> 'postgres' then
        raise warning '045: spatial_ref_sys is owned by % (vendor-managed); grants cannot be revoked by a customer migration. Tracked with held migration 029.', v_owner;
    elsif has_table_privilege('authenticated', 'public.spatial_ref_sys', 'SELECT')
       or has_table_privilege('authenticated', 'public.spatial_ref_sys', 'UPDATE') then
        raise warning '045: spatial_ref_sys still grants API-role access although postgres owns it; re-run 044.';
    end if;
end $$;

-- ------------------------------------------------------------
-- 5. Fail closed if either finding returns
-- ------------------------------------------------------------
do $$
declare
    v_protected text[] := array[
        'is_active', 'deleted_at', 'dating_profile_activated',
        'verification_status', 'is_photo_verified', 'trust_score',
        'profile_completion', 'has_minimum_photos', 'referral_code',
        'created_at', 'updated_at'
    ];
    v_required text[] := array[
        'id', 'display_name', 'date_of_birth', 'gender', 'bio', 'city',
        'locality', 'country', 'relationship_intent', 'occupation',
        'education', 'favorite_music', 'ideal_weekend', 'interested_in',
        'languages', 'smoking', 'drinking', 'exercise', 'children', 'pets',
        'height_cm', 'education_level', 'prompts', 'latitude', 'longitude',
        'last_active_at'
    ];
    v_col text;
    v_roles name[];
begin
    -- V-05
    if has_table_privilege('authenticated', 'public.profiles', 'INSERT') then
        raise exception '045 not fixed: authenticated still has table-level INSERT on public.profiles';
    end if;
    if has_table_privilege('anon', 'public.profiles', 'INSERT') then
        raise exception '045 not fixed: anon still has table-level INSERT on public.profiles';
    end if;
    if exists (
        select 1
        from pg_class c
        cross join lateral aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
        where c.oid = 'public.profiles'::regclass
          and a.grantee = 0
          and a.privilege_type = 'INSERT'
    ) then
        raise exception '045 not fixed: PUBLIC still has table-level INSERT on public.profiles';
    end if;
    foreach v_col in array v_protected loop
        if has_column_privilege('authenticated', 'public.profiles', v_col, 'INSERT') then
            raise exception '045 not fixed: authenticated can INSERT protected column %', v_col;
        end if;
        if has_column_privilege('anon', 'public.profiles', v_col, 'INSERT') then
            raise exception '045 not fixed: anon can INSERT protected column %', v_col;
        end if;
    end loop;
    foreach v_col in array v_required loop
        if not has_column_privilege('authenticated', 'public.profiles', v_col, 'INSERT') then
            raise exception '045 over-revoked: authenticated lost INSERT on legitimate column %', v_col;
        end if;
    end loop;
    if not has_table_privilege('service_role', 'public.profiles', 'INSERT') then
        raise exception '045 over-revoked: service_role lost INSERT on public.profiles';
    end if;

    -- V-06
    if (select b.public from storage.buckets b where b.id = 'profile-photos') then
        raise exception '045 not fixed: profile-photos bucket is public';
    end if;
    for v_roles in
        select roles from pg_policies
        where schemaname = 'storage' and tablename = 'objects'
          and policyname in (
              'Users can read approved profile photos',
              'Users can upload to own profile folder',
              'Users can update own profile photos',
              'Users can delete own profile photos'
          )
    loop
        if 'anon' = any(v_roles) or 'public' = any(v_roles) then
            raise exception '045 not fixed: a profile-photo storage policy still applies to %', v_roles;
        end if;
    end loop;
    if has_function_privilege('anon', 'public.can_view_profile_media(uuid)', 'EXECUTE') then
        raise exception '045 not fixed: anon can execute can_view_profile_media';
    end if;
end $$;

-- ============================================================
-- END OF MIGRATION 045
-- ============================================================
