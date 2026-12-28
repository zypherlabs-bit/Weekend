-- ============================================================
-- Weekend Phase K - SQL harness addendum (SEC-01 / F-022)
-- ============================================================
-- Purpose: extend the Phase J harness with the checks Phase K requires:
--   * SEC-01 in BOTH directions (B -> A as well as A -> B)
--   * alternate access paths: SELECT *, WHERE/ORDER BY on coordinates
--   * owner still writes own location; cross-account writes affect 0 rows
--   * non-granted columns stay non-writable
--   * a SECURITY DEFINER distance RPC still reads coordinates as owner
--   * F-022 in both directions, duplicate across categories, per-reporter
--     rate limit, report privacy.
--
-- Requires: phase_j_harness.sql already applied to this database (it applies
-- migrations 039 and 040 and leaves the five identities in place).
--
-- Run from the repository root:
--   psql -h localhost -p 55432 -U postgres -d weekend_phase_k \
--        -f supabase/test/phase_j/phase_j_harness.sql
--   psql -h localhost -p 55432 -U postgres -d weekend_phase_k \
--        -f supabase/test/phase_k/phase_k_harness.sql
-- ============================================================

\set ON_ERROR_STOP on
\echo '============================================================'
\echo 'Weekend Phase K SQL harness addendum'
\echo '============================================================'

-- ------------------------------------------------------------
-- 0. Fixture fidelity
--    The Phase J harness granted table-level UPDATE for convenience.
--    Real migration 023 granted TABLE-LEVEL SELECT plus COLUMN-LEVEL UPDATE,
--    so remove the extra table-level UPDATE and re-assert 039's column list.
--    (039 itself is idempotent and self-verifying.)
-- ------------------------------------------------------------
revoke update on public.profiles from authenticated;
\i supabase/migrations/039_profile_coordinate_column_grants.sql

-- ------------------------------------------------------------
-- A. SEC-01 - reverse direction B -> A
-- ------------------------------------------------------------
\echo ''
\echo '--- SEC-01 Phase K: B probes A ---'
set role authenticated;
select set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', false);

do $$
declare
    v_lat double precision;
    v_name text;
    n integer;
begin
    -- A1. B cannot read A's coordinates.
    begin
        select latitude into v_lat
        from public.profiles
        where id = '11111111-1111-1111-1111-111111111111';
        raise notice 'SEC-01 K: FAIL - B read A latitude (%)', v_lat;
    exception when insufficient_privilege then
        raise notice 'SEC-01 K: PASS - B cannot SELECT A latitude';
    end;

    -- A2. SELECT * expands to coordinates and must fail.
    begin
        perform * from public.profiles
        where id = '11111111-1111-1111-1111-111111111111';
        raise notice 'SEC-01 K: FAIL - SELECT * succeeded (coordinates included)';
    exception when insufficient_privilege then
        raise notice 'SEC-01 K: PASS - SELECT * denied (coordinate columns protected)';
    end;

    -- A3. Filtering on coordinates must fail.
    begin
        perform 1 from public.profiles where latitude > -90;
        raise notice 'SEC-01 K: FAIL - WHERE latitude succeeded';
    exception when insufficient_privilege then
        raise notice 'SEC-01 K: PASS - WHERE latitude denied';
    end;

    -- A4. Ordering by coordinates must fail.
    begin
        perform 1 from public.profiles order by longitude;
        raise notice 'SEC-01 K: FAIL - ORDER BY longitude succeeded';
    exception when insufficient_privilege then
        raise notice 'SEC-01 K: PASS - ORDER BY longitude denied';
    end;

    -- A5. Public columns still readable.
    begin
        select display_name into v_name
        from public.profiles
        where id = '11111111-1111-1111-1111-111111111111';
        raise notice 'SEC-01 K: PASS - B reads A public column (%)', v_name;
    exception when others then
        raise notice 'SEC-01 K: FAIL - public column unreadable: %', sqlerrm;
    end;

    -- A6. Cross-account coordinate write still affects 0 rows.
    update public.profiles
       set latitude = 99.0, longitude = 99.0
     where id = '11111111-1111-1111-1111-111111111111';
    get diagnostics n = row_count;
    raise notice 'SEC-01 K: cross-account coordinate update affected % row(s) (expect 0)', n;

    -- A7. Owner can still write own location.
    update public.profiles
       set latitude = 3.3, longitude = 4.4
     where id = '22222222-2222-2222-2222-222222222222';
    get diagnostics n = row_count;
    raise notice 'SEC-01 K: own coordinate update affected % row(s) (expect 1)', n;

    -- A8. A column outside the UPDATE allow-list stays non-writable.
    begin
        update public.profiles set trust_score = 100
         where id = '22222222-2222-2222-2222-222222222222';
        raise notice 'SEC-01 K: FAIL - trust_score update allowed';
    exception when insufficient_privilege then
        raise notice 'SEC-01 K: PASS - non-granted column update denied';
    end;
end $$;
reset role;

-- A9. anon denied.
\echo '--- SEC-01 Phase K: anon probe ---'
set role anon;
do $$
begin
    begin
        perform latitude from public.profiles;
        raise notice 'SEC-01 K: FAIL - anon read latitude';
    exception when insufficient_privilege then
        raise notice 'SEC-01 K: PASS - anon denied coordinates';
    end;
end $$;
reset role;

-- A10. SECURITY DEFINER RPC pattern still works: the function owner reads
-- coordinates internally and returns only a derived distance.
create or replace function public.harness_distance(p_other uuid)
returns double precision
language sql
security definer
set search_path = public, pg_temp
as $$
    select round(
        sqrt(
            power(coalesce(p.latitude, 0) - coalesce((select m.latitude from public.profiles m where m.id = auth.uid()), 0), 2) +
            power(coalesce(p.longitude, 0) - coalesce((select m.longitude from public.profiles m where m.id = auth.uid()), 0), 2)
        )::numeric, 3)::double precision
    from public.profiles p
    where p.id = p_other
$$;
revoke all on function public.harness_distance(uuid) from public, anon;
grant execute on function public.harness_distance(uuid) to authenticated;

set role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);
do $$
declare
    v_d double precision;
begin
    begin
        v_d := public.harness_distance('22222222-2222-2222-2222-222222222222');
        raise notice 'SEC-01 K: PASS - SECURITY DEFINER distance RPC works (distance=%)', v_d;
    exception when others then
        raise notice 'SEC-01 K: FAIL - distance RPC broke: %', sqlerrm;
    end;
end $$;
reset role;

-- ------------------------------------------------------------
-- B. F-022 - reverse direction and privacy
-- ------------------------------------------------------------
\echo ''
\echo '--- F-022 Phase K: reverse direction and privacy ---'
begin;
set role authenticated;
select set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', false);

do $$
declare
    v_result jsonb;
    v_count integer;
begin
    -- B1. B reports A (reverse of the Phase J case).
    v_result := public.submit_report(
        '11111111-1111-1111-1111-111111111111', 'spam', 'phase k reverse');
    raise notice 'F-022 K: PASS - B reports A accepted -> %', v_result;

    -- B2. Duplicate with a different category is absorbed by the open-report
    -- unique index, not stored twice.
    v_result := public.submit_report(
        '11111111-1111-1111-1111-111111111111', 'harassment', 'different category');
    select count(*) into v_count
      from public.reports
     where reporter_id = '22222222-2222-2222-2222-222222222222'
       and reported_id = '11111111-1111-1111-1111-111111111111';
    raise notice 'F-022 K: duplicate across categories stored % row(s) (expect 1), already_open=%',
        v_count, v_result->>'already_open';
end $$;

-- B3. A cannot read B's report about A.
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);
do $$
declare
    v_count integer;
begin
    select count(*) into v_count from public.reports;
    raise notice 'F-022 K: target A sees % report(s) (expect 0)', v_count;
end $$;
reset role;
rollback;

-- B4. Per-reporter rate limit: A's 20 reports do not throttle B.
begin;
reset role;
insert into public.reports (reporter_id, reported_id, report_type, status)
select '11111111-1111-1111-1111-111111111111',
       '22222222-2222-2222-2222-222222222222',
       'other', 'resolved'
from generate_series(1, 20);

set role authenticated;
select set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', false);
do $$
declare
    v_result jsonb;
begin
    begin
        v_result := public.submit_report(
            '55555555-5555-5555-5555-555555555555', 'other', 'rate limit isolation');
        raise notice 'F-022 K: PASS - B unaffected by A rate limit -> %', v_result;
    exception when others then
        raise notice 'F-022 K: FAIL - B throttled by A: %', sqlerrm;
    end;
end $$;
reset role;
rollback;

-- B5. Rejected target does not insert a report.
begin;
set role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);
do $$
declare
    v_before integer;
    v_after integer;
begin
    select count(*) into v_before from public.reports;
    begin
        perform public.submit_report(
            '33333333-3333-3333-3333-333333333333', 'harassment', null);
    exception when others then
        null;
    end;
    select count(*) into v_after from public.reports;
    if v_after = v_before then
        raise notice 'F-022 K: PASS - rejected target wrote nothing (% rows)', v_after;
    else
        raise notice 'F-022 K: FAIL - rejected target wrote rows: % -> %', v_before, v_after;
    end if;
end $$;
reset role;
rollback;

\echo ''
\echo '============================================================'
\echo 'Phase K addendum complete. Any FAIL marker above is a gate failure.'
\echo '============================================================'
