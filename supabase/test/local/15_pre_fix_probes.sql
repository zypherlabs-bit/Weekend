-- ============================================================
-- Pre-fix probes (run BEFORE migrations 039/040/041)
-- ============================================================
-- These checks deliberately assert that the defects are PRESENT.
-- A passing pre-fix check means the harness reproduced the live bug.
-- ============================================================

\set ON_ERROR_STOP on

\echo '--- PRE-FIX: SEC-01 grants ---'
do $$
begin
    perform harness.record(
        'PRE-FIX', 'authenticated has table-level SELECT on profiles (the SEC-01 drift)',
        has_table_privilege('authenticated', 'public.profiles', 'SELECT'),
        'has_table_privilege=' || has_table_privilege('authenticated', 'public.profiles', 'SELECT')::text
    );
    perform harness.record(
        'PRE-FIX', 'authenticated has SELECT on latitude (the SEC-01 drift)',
        has_column_privilege('authenticated', 'public.profiles', 'latitude', 'SELECT'),
        'has_column_privilege=' || has_column_privilege('authenticated', 'public.profiles', 'latitude', 'SELECT')::text
    );
    -- 043 drift: Supabase default privileges left table-level UPDATE, which
    -- makes every column-level grant meaningless.
    perform harness.record(
        'PRE-FIX', 'authenticated has table-level UPDATE on profiles (the 043 drift)',
        has_table_privilege('authenticated', 'public.profiles', 'UPDATE'),
        'has_table_privilege=' || has_table_privilege('authenticated', 'public.profiles', 'UPDATE')::text
    );
    perform harness.record(
        'PRE-FIX', 'authenticated can UPDATE backend-owned is_active (the 043 drift)',
        has_column_privilege('authenticated', 'public.profiles', 'is_active', 'UPDATE'),
        'has_column_privilege=' || has_column_privilege('authenticated', 'public.profiles', 'is_active', 'UPDATE')::text
    );
    -- V-05 drift: table-level INSERT makes every column insertable, including
    -- the backend-owned account-state columns.
    perform harness.record(
        'PRE-FIX', 'authenticated has table-level INSERT on profiles (the V-05 drift)',
        has_table_privilege('authenticated', 'public.profiles', 'INSERT'),
        'has_table_privilege=' || has_table_privilege('authenticated', 'public.profiles', 'INSERT')::text
    );
    perform harness.record(
        'PRE-FIX', 'authenticated can INSERT backend-owned is_active (the V-05 drift)',
        has_column_privilege('authenticated', 'public.profiles', 'is_active', 'INSERT'),
        'has_column_privilege=' || has_column_privilege('authenticated', 'public.profiles', 'is_active', 'INSERT')::text
    );
    -- V-06 drift: the storage read policy applies to PUBLIC (includes anon).
    perform harness.record(
        'PRE-FIX', 'approved-photo storage policy applies to PUBLIC (the V-06 drift)',
        exists (
            select 1 from pg_policies
            where schemaname = 'storage' and tablename = 'objects'
              and policyname = 'Users can read approved profile photos'
              and 'public' = any(roles)
        ),
        'roles=' || coalesce((
            select roles::text from pg_policies
            where schemaname = 'storage' and tablename = 'objects'
              and policyname = 'Users can read approved profile photos'
        ), 'missing')
    );
end $$;

\echo '--- PRE-FIX: A reads B raw coordinates ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    v_lat double precision;
begin
    begin
        select latitude into v_lat
        from public.profiles
        where id = harness.uid_b();
        perform harness.record(
            'PRE-FIX', 'A reads B raw latitude (SEC-01 reproduced)',
            v_lat is not null,
            'latitude=' || coalesce(v_lat::text, 'null')
        );
    exception when others then
        perform harness.record(
            'PRE-FIX', 'A reads B raw latitude (SEC-01 reproduced)',
            false,
            'unexpectedly denied: ' || sqlerrm
        );
    end;
end $$;
reset role;

\echo '--- PRE-FIX: A reports active B (F-022 reproduced) ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
begin
    begin
        perform public.submit_report(harness.uid_b(), 'harassment', 'pre-fix probe');
        perform harness.record(
            'PRE-FIX', 'reporting active B is rejected (F-022 reproduced)',
            false,
            'unexpectedly accepted'
        );
    exception when others then
        perform harness.record(
            'PRE-FIX', 'reporting active B is rejected (F-022 reproduced)',
            sqlerrm = 'Profile unavailable',
            'error=' || sqlerrm
        );
    end;
end $$;
reset role;

\echo 'pre-fix probes complete'
