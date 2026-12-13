-- ============================================================
-- SEC-01 (coordinate grants) and F-022 (submit_report) on the real schema
-- Run AFTER 039/040/041 have been applied.
-- ============================================================

\set ON_ERROR_STOP on

\echo '--- SEC-01: result-shape audit ---'
do $$
declare
    v_search text;
    v_nearby text;
begin
    select pg_get_function_result(
        'public.search_profiles(uuid,integer,integer,double precision,double precision,double precision,text,text[],integer,integer,text[],text[],text[],text[],text[],text,text,text,text,text,boolean)'::regprocedure
    ) into v_search;
    select pg_get_function_result(
        'public.get_nearby_profiles(uuid,integer,integer,double precision,text[],integer,integer,text,integer)'::regprocedure
    ) into v_nearby;

    perform harness.record(
        'SEC-01', 'search_profiles result exposes no raw coordinates',
        v_search not ilike '%latitude%' and v_search not ilike '%longitude%'
            and v_search ilike '%distance_km%',
        v_search
    );
    perform harness.record(
        'SEC-01', 'get_nearby_profiles result exposes no raw coordinates',
        v_nearby not ilike '%latitude%' and v_nearby not ilike '%longitude%'
            and v_nearby ilike '%distance_km%',
        v_nearby
    );
end $$;

\echo '--- SEC-01: privilege checks ---'
do $$
begin
    perform harness.record(
        'SEC-01', 'authenticated has no table-level SELECT on profiles',
        not has_table_privilege('authenticated', 'public.profiles', 'SELECT'),
        'has_table_privilege=' || has_table_privilege('authenticated', 'public.profiles', 'SELECT')::text
    );
    perform harness.record(
        'SEC-01', 'authenticated has no SELECT on latitude/longitude',
        not has_column_privilege('authenticated', 'public.profiles', 'latitude', 'SELECT')
            and not has_column_privilege('authenticated', 'public.profiles', 'longitude', 'SELECT'),
        'latitude=' || has_column_privilege('authenticated', 'public.profiles', 'latitude', 'SELECT')::text
            || ', longitude=' || has_column_privilege('authenticated', 'public.profiles', 'longitude', 'SELECT')::text
    );
    perform harness.record(
        'SEC-01', 'anon has no SELECT on latitude/longitude',
        not has_column_privilege('anon', 'public.profiles', 'latitude', 'SELECT')
            and not has_column_privilege('anon', 'public.profiles', 'longitude', 'SELECT'),
        'latitude=' || has_column_privilege('anon', 'public.profiles', 'latitude', 'SELECT')::text
            || ', longitude=' || has_column_privilege('anon', 'public.profiles', 'longitude', 'SELECT')::text
    );
end $$;

\echo '--- SEC-01: authenticated cross-account reads ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    v_rec public.profiles%rowtype;
    v_lat double precision;
    v_name text;
    v_city text;
begin
    begin
        select latitude into v_lat
        from public.profiles
        where id = harness.uid_b();
        perform harness.record('SEC-01', 'A cannot read B latitude', false, 'read ' || v_lat);
    exception when insufficient_privilege then
        perform harness.record('SEC-01', 'A cannot read B latitude', true, 'permission denied');
    end;

    begin
        select longitude into v_lat
        from public.profiles
        where id = harness.uid_b();
        perform harness.record('SEC-01', 'A cannot read B longitude', false, 'read ' || v_lat);
    exception when insufficient_privilege then
        perform harness.record('SEC-01', 'A cannot read B longitude', true, 'permission denied');
    end;

    begin
        select p into v_rec
        from public.profiles p
        where p.id = harness.uid_b();
        perform harness.record('SEC-01', 'SELECT * from profiles is denied', false, 'row expanded');
    exception when insufficient_privilege then
        perform harness.record('SEC-01', 'SELECT * from profiles is denied', true, 'permission denied');
    end;

    begin
        perform 1 from public.profiles where latitude > -90;
        perform harness.record('SEC-01', 'WHERE latitude is denied', false, 'predicate accepted');
    exception when insufficient_privilege then
        perform harness.record('SEC-01', 'WHERE latitude is denied', true, 'permission denied');
    end;

    begin
        perform 1 from public.profiles order by longitude limit 1;
        perform harness.record('SEC-01', 'ORDER BY longitude is denied', false, 'ordering accepted');
    exception when insufficient_privilege then
        perform harness.record('SEC-01', 'ORDER BY longitude is denied', true, 'permission denied');
    end;

    begin
        select display_name, city into v_name, v_city
        from public.profiles
        where id = harness.uid_b();
        perform harness.record(
            'SEC-01', 'public columns remain readable',
            v_name = 'Account B' and v_city = 'Bengaluru',
            coalesce(v_name, 'null') || ' / ' || coalesce(v_city, 'null')
        );
    exception when others then
        perform harness.record('SEC-01', 'public columns remain readable', false, sqlerrm);
    end;

    begin
        select latitude into v_lat
        from public.profiles
        where id = harness.uid_a();
        perform harness.record('SEC-01', 'owner coordinate SELECT is also least-privilege', false, 'read ' || v_lat);
    exception when insufficient_privilege then
        perform harness.record('SEC-01', 'owner coordinate SELECT is also least-privilege', true, 'permission denied');
    end;
end $$;

\echo '--- SEC-01: writes and RLS ---'
do $$
declare
    n integer;
begin
    update public.profiles
       set city = 'Bengaluru'
     where id = harness.uid_a();
    get diagnostics n = row_count;
    perform harness.record('SEC-01', 'owner can update own public field', n = 1, 'rows=' || n);

    update public.profiles
       set latitude = 12.9716, longitude = 77.5946
     where id = harness.uid_a();
    get diagnostics n = row_count;
    perform harness.record('SEC-01', 'owner can update own coordinates', n = 1, 'rows=' || n);

    update public.profiles
       set latitude = 99.0, longitude = 99.0
     where id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('SEC-01', 'cross-account coordinate update affects 0 rows', n = 0, 'rows=' || n);

    update public.profiles
       set city = 'Hacked'
     where id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('SEC-01', 'cross-account profile update affects 0 rows', n = 0, 'rows=' || n);

    begin
        update public.profiles set trust_score = 100 where id = harness.uid_a();
        perform harness.record('SEC-01', 'backend-only trust_score update is denied', false, 'trust_score updated');
    exception when insufficient_privilege or raise_exception then
        perform harness.record('SEC-01', 'backend-only trust_score update is denied', true, sqlerrm);
    end;

    begin
        update public.profiles set verification_status = 'verified' where id = harness.uid_a();
        perform harness.record('SEC-01', 'backend-only verification_status update is denied', false, 'verification_status updated');
    exception when insufficient_privilege or raise_exception then
        perform harness.record('SEC-01', 'backend-only verification_status update is denied', true, sqlerrm);
    end;

    -- Residual finding: Supabase's default table-level UPDATE is still present
    -- on profiles. RLS confines it to the owner's row, and the trigger protects
    -- verification_status/trust_score/profile_completion, but other own-row
    -- columns (is_active, deleted_at, dating_profile_activated, ...) remain
    -- writable. Record it explicitly instead of claiming a least-privilege
    -- UPDATE that the schema does not provide.
    perform harness.record(
        'SEC-01', 'RESIDUAL: authenticated still has table-level UPDATE on profiles',
        has_table_privilege('authenticated', 'public.profiles', 'UPDATE'),
        'has_table_privilege=' || has_table_privilege('authenticated', 'public.profiles', 'UPDATE')::text
    );

    update public.profiles set is_active = true where id = harness.uid_a();
    get diagnostics n = row_count;
    perform harness.record(
        'SEC-01', 'RESIDUAL: owner can write own is_active through table-level UPDATE',
        n = 1, 'rows=' || n
    );

    update public.profiles set is_active = true where id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record(
        'SEC-01', 'table-level UPDATE cannot cross the RLS owner boundary',
        n = 0, 'rows=' || n
    );
end $$;

\echo '--- SEC-01: RPC ownership guards ---'
do $$
begin
    begin
        perform count(*) from public.search_profiles(harness.uid_b(), 10);
        perform harness.record('SEC-01', 'search_profiles rejects another user id', false, 'accepted B id');
    exception when others then
        perform harness.record(
            'SEC-01', 'search_profiles rejects another user id',
            sqlerrm = 'Not authorized to access another user''s data',
            'error=' || sqlerrm
        );
    end;

    begin
        perform count(*) from public.get_nearby_profiles(harness.uid_b(), 10);
        perform harness.record('SEC-01', 'get_nearby_profiles rejects another user id', false, 'accepted B id');
    exception when others then
        perform harness.record(
            'SEC-01', 'get_nearby_profiles rejects another user id',
            sqlerrm = 'Not authorized to access another user''s data',
            'error=' || sqlerrm
        );
    end;

    begin
        perform count(*) from public.search_profiles(harness.uid_a(), 10);
        perform harness.record('SEC-01', 'search_profiles still runs for the owner', true, 'accepted A id');
    exception when others then
        perform harness.record('SEC-01', 'search_profiles still runs for the owner', false, sqlerrm);
    end;

    begin
        perform count(*) from public.get_nearby_profiles(harness.uid_a(), 10, 0, 20000);
        perform harness.record('SEC-01', 'get_nearby_profiles still runs for the owner', true, 'accepted A id');
    exception when others then
        perform harness.record('SEC-01', 'get_nearby_profiles still runs for the owner', false, sqlerrm);
    end;
end $$;
reset role;

\echo '--- SEC-01: anon is denied ---'
set role anon;
do $$
declare
    v_lat double precision;
begin
    begin
        select latitude into v_lat from public.profiles limit 1;
        perform harness.record('SEC-01', 'anon cannot read profiles', false, 'read ' || v_lat);
    exception when insufficient_privilege then
        perform harness.record('SEC-01', 'anon cannot read profiles', true, 'permission denied');
    end;
end $$;
reset role;

\echo '--- SEC-01: owner write actually persisted ---'
do $$
declare
    v_lat double precision;
    v_lon double precision;
begin
    select latitude, longitude into v_lat, v_lon
    from public.profiles where id = harness.uid_a();
    perform harness.record(
        'SEC-01', 'owner coordinate write persisted',
        v_lat = 12.9716 and v_lon = 77.5946,
        'lat=' || coalesce(v_lat::text, 'null') || ', lon=' || coalesce(v_lon::text, 'null')
    );
end $$;

-- ============================================================
-- F-022: reporting
-- ============================================================
\echo '--- F-022: active target accepted ---'
set role authenticated;
select harness.act(harness.uid_r());
do $$
declare
    v jsonb;
    n integer;
begin
    begin
        v := public.submit_report(harness.uid_b(), 'harassment', 'valid active target');
        select count(*) into n from public.reports
        where reporter_id = harness.uid_r() and reported_id = harness.uid_b();
        perform harness.record(
            'F-022', 'active target report accepted',
            (v->>'submitted')::boolean and not (v->>'already_open')::boolean and n = 1,
            'result=' || v::text || ', rows=' || n
        );
    exception when others then
        perform harness.record('F-022', 'active target report accepted', false, sqlerrm);
    end;
end $$;

do $$
declare
    v jsonb;
    n integer;
begin
    v := public.submit_report(harness.uid_b(), 'spam', 'duplicate with different category');
    select count(*) into n from public.reports
    where reporter_id = harness.uid_r() and reported_id = harness.uid_b();
    perform harness.record(
        'F-022', 'duplicate open report is absorbed',
        (v->>'already_open')::boolean and n = 1,
        'result=' || v::text || ', rows=' || n
    );
end $$;

do $$
declare
    n integer;
begin
    select count(*) into n from public.reports;
    perform harness.record('F-022', 'reporter sees own reports', n >= 1, 'rows=' || n);
end $$;

select harness.act(harness.uid_b());
do $$
declare
    n integer;
begin
    select count(*) into n from public.reports
    where reporter_id = harness.uid_r() and reported_id = harness.uid_b();
    perform harness.record('F-022', 'target cannot read the report about them', n = 0, 'rows=' || n);
end $$;

select harness.act(harness.uid_r());
do $$
begin
    begin
        perform public.submit_report(harness.uid_r(), 'spam', 'self');
        perform harness.record('F-022', 'self-report is rejected', false, 'accepted');
    exception when others then
        perform harness.record('F-022', 'self-report is rejected', sqlerrm = 'Invalid report target', sqlerrm);
    end;

    begin
        perform public.submit_report(null, 'spam', 'null');
        perform harness.record('F-022', 'null target is rejected', false, 'accepted');
    exception when others then
        perform harness.record('F-022', 'null target is rejected', sqlerrm = 'Invalid report target', sqlerrm);
    end;

    begin
        perform public.submit_report(harness.uid_d(), 'spam', 'deleted');
        perform harness.record('F-022', 'deleted target is rejected', false, 'accepted');
    exception when others then
        perform harness.record('F-022', 'deleted target is rejected', sqlerrm = 'Profile unavailable', sqlerrm);
    end;

    begin
        perform public.submit_report(harness.uid_e(), 'spam', 'banned');
        perform harness.record('F-022', 'active-banned target is rejected', false, 'accepted');
    exception when others then
        perform harness.record('F-022', 'active-banned target is rejected', sqlerrm = 'Profile unavailable', sqlerrm);
    end;

    begin
        perform public.submit_report(harness.uid_b(), 'not-a-category', 'bad category');
        perform harness.record('F-022', 'invalid category is rejected', false, 'accepted');
    exception when others then
        perform harness.record('F-022', 'invalid category is rejected', sqlerrm = 'Invalid report category', sqlerrm);
    end;
end $$;

\echo '--- 041: expired temporary ban is no longer permanent ---'
reset role;
do $$
begin
    perform harness.record(
        'F-022', 'auth_user_state excludes expired-ban G',
        not exists (select 1 from public.auth_user_state where user_id = harness.uid_g()),
        'rows=' || (select count(*) from public.auth_user_state where user_id = harness.uid_g())::text
    );
    perform harness.record(
        'F-022', 'auth_user_state still contains deleted D',
        exists (select 1 from public.auth_user_state where user_id = harness.uid_d()),
        'rows=' || (select count(*) from public.auth_user_state where user_id = harness.uid_d())::text
    );
    perform harness.record(
        'F-022', 'auth_user_state still contains actively banned E',
        exists (select 1 from public.auth_user_state where user_id = harness.uid_e()),
        'rows=' || (select count(*) from public.auth_user_state where user_id = harness.uid_e())::text
    );
end $$;

set role authenticated;
select harness.act(harness.uid_r());

do $$
declare
    v jsonb;
    n integer;
begin
    v := public.submit_report(harness.uid_g(), 'harassment', 'expired ban must be reportable');
    select count(*) into n from public.reports
    where reporter_id = harness.uid_r() and reported_id = harness.uid_g() and status = 'pending';
    perform harness.record(
        'F-022', 'expired-ban G is reportable after 041',
        (v->>'submitted')::boolean and n = 1,
        'result=' || v::text || ', rows=' || n
    );
end $$;

reset role;

do $$
declare
    n integer;
begin
    select count(*) into n from public.reports
    where reporter_id = harness.uid_r() and reported_id = harness.uid_b() and status = 'pending';
    perform harness.record('F-022', 'one pending report exists for R -> B', n = 1, 'rows=' || n);

    select count(*) into n from public.reports
    where reporter_id = harness.uid_r() and reported_id = harness.uid_g() and status = 'pending';
    perform harness.record('F-022', 'one pending report exists for R -> G', n = 1, 'rows=' || n);
end $$;

set role authenticated;
select harness.act(harness.uid_r());

do $$
declare
    n integer;
begin
    begin
        insert into public.reports (reporter_id, reported_id, report_type)
        values (harness.uid_b(), harness.uid_c(), 'spam');
        perform harness.record('F-022', 'direct forged report insert is denied', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('F-022', 'direct forged report insert is denied', true, 'RLS denied');
    end;

    begin
        update public.reports set status = 'resolved' where reporter_id = harness.uid_r();
        get diagnostics n = row_count;
        perform harness.record('F-022', 'reporter cannot update report status', n = 0, 'rows=' || n);
    exception when insufficient_privilege then
        perform harness.record('F-022', 'reporter cannot update report status', true, 'permission denied');
    end;

    begin
        delete from public.reports where reporter_id = harness.uid_r();
        get diagnostics n = row_count;
        perform harness.record('F-022', 'reporter cannot delete reports', n = 0, 'rows=' || n);
    exception when insufficient_privilege then
        perform harness.record('F-022', 'reporter cannot delete reports', true, 'permission denied');
    end;
end $$;
reset role;

\echo '--- F-022: anon denied ---'
set role anon;
do $$
begin
    begin
        perform public.submit_report(harness.uid_b(), 'spam', 'anon');
        perform harness.record('F-022', 'anon cannot execute submit_report', false, 'executed');
    exception when insufficient_privilege then
        perform harness.record('F-022', 'anon cannot execute submit_report', true, 'permission denied');
    end;
end $$;
reset role;

\echo '--- F-022: per-reporter rate limit ---'
do $$
begin
    insert into public.reports (reporter_id, reported_id, report_type, status, created_at)
    select harness.uid_h(), harness.uid_b(), 'other', 'resolved', now()
    from generate_series(1, 20);
end $$;

set role authenticated;
select harness.act(harness.uid_h());
do $$
begin
    begin
        perform public.submit_report(harness.uid_c(), 'spam', 'over the limit');
        perform harness.record('F-022', 'rate limit rejects the 21st report', false, 'accepted');
    exception when others then
        perform harness.record(
            'F-022', 'rate limit rejects the 21st report',
            sqlerrm like 'Too many reports%',
            sqlerrm
        );
    end;
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_r());
do $$
begin
    begin
        perform public.submit_report(harness.uid_c(), 'spam', 'different reporter unaffected');
        perform harness.record('F-022', 'rate limit is per reporter', true, 'R accepted');
    exception when others then
        perform harness.record('F-022', 'rate limit is per reporter', false, sqlerrm);
    end;
end $$;
reset role;

\echo 'security suite complete'
