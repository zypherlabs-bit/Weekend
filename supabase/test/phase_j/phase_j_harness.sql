-- ============================================================
-- Weekend Phase J - local SQL harness
-- ============================================================
-- Purpose: reproduce SEC-01 and F-022 against real PostgreSQL semantics
-- (roles, column grants, RLS, SECURITY DEFINER, auth.uid()) with two
-- independent identities, then apply the actual remediation migrations and
-- re-run the same probes.
--
-- This is NOT a substitute for the staging REST tests: it proves the SQL
-- layer only. Run from the repository root:
--   psql -h localhost -p 55432 -U postgres -d weekend_phase_j \
--        -f supabase/test/phase_j/phase_j_harness.sql
--
-- Expected markers: every line containing "PASS" or "VULNERABLE" is an
-- observed result; any "FAIL" or "STILL VULNERABLE" marker is a failed gate.
-- ============================================================

\set ON_ERROR_STOP on
\echo '============================================================'
\echo 'Weekend Phase J SQL harness'
\echo '============================================================'

-- ------------------------------------------------------------
-- 0. Disposable roles and Supabase-compatible auth emulation
-- ------------------------------------------------------------
do $$
begin
    if not exists (select 1 from pg_roles where rolname = 'anon') then
        create role anon nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'authenticated') then
        create role authenticated nologin;
    end if;
end $$;

create schema auth;
create table auth.users (
    id uuid primary key,
    deleted_at timestamptz,
    banned_until timestamptz
);

-- Same contract as Supabase auth.uid(): the JWT subject claim.
create or replace function auth.uid()
returns uuid
language sql
stable
as $$
    select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;

grant usage on schema auth to authenticated;

-- ------------------------------------------------------------
-- 1. Minimal profiles table with every column the migrations touch
-- ------------------------------------------------------------
create table public.profiles (
    id uuid primary key,
    display_name text,
    date_of_birth date,
    gender text,
    bio text,
    city text,
    locality text,
    country text,
    relationship_intent text,
    verification_status text,
    is_photo_verified boolean default false,
    trust_score integer default 50,
    profile_completion integer default 0,
    created_at timestamptz default now(),
    updated_at timestamptz default now(),
    last_active_at timestamptz,
    referral_code text,
    interested_in text,
    languages text,
    smoking text,
    drinking text,
    exercise text,
    children text,
    pets text,
    height_cm integer,
    education_level text,
    prompts jsonb default '[]'::jsonb,
    occupation text,
    education text,
    favorite_music text,
    ideal_weekend text,
    dating_profile_activated boolean default false,
    has_minimum_photos boolean default false,
    deleted_at timestamptz,
    is_active boolean default true,
    latitude double precision,
    longitude double precision
);

alter table public.profiles enable row level security;

create policy "profiles are visible to authenticated users"
    on public.profiles
    for select
    using (auth.uid() is not null);

create policy "users can update own profile"
    on public.profiles
    for update
    using (auth.uid() = id)
    with check (auth.uid() = id);

grant usage on schema public to anon, authenticated;

-- Pre-fix drift exactly as migration 023 produced it:
-- "grant select, update (<columns>)" grants TABLE-LEVEL SELECT.
grant select, insert, update on public.profiles to authenticated;

-- ------------------------------------------------------------
-- 2. Five identities
--    A 1111...  active reporter / viewer
--    B 2222...  active target
--    D 3333...  deleted account
--    E 4444...  banned account
--    F 5555...  deactivated (is_active=false) but not deleted
-- ------------------------------------------------------------
insert into auth.users (id, deleted_at, banned_until) values
    ('11111111-1111-1111-1111-111111111111', null, null),
    ('22222222-2222-2222-2222-222222222222', null, null),
    ('33333333-3333-3333-3333-333333333333', now(), null),
    ('44444444-4444-4444-4444-444444444444', null, now() + interval '7 days'),
    ('55555555-5555-5555-5555-555555555555', null, null);

insert into public.profiles
    (id, display_name, city, latitude, longitude, deleted_at, is_active)
values
    ('11111111-1111-1111-1111-111111111111', 'Account A', 'Bengaluru', 1.0, 2.0, null, true),
    ('22222222-2222-2222-2222-222222222222', 'Account B', 'Mumbai',    3.0, 4.0, null, true),
    ('33333333-3333-3333-3333-333333333333', 'Deleted D', 'Delhi',     5.0, 6.0, now(), true),
    ('44444444-4444-4444-4444-444444444444', 'Banned E',  'Chennai',   7.0, 8.0, null, true),
    ('55555555-5555-5555-5555-555555555555', 'Inactive F','Pune',      9.0, 10.0, null, false);

-- ============================================================
-- SEC-01 - BEFORE the remediation
-- ============================================================
\echo ''
\echo '--- SEC-01 BEFORE (expect VULNERABLE) ---'
set role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);

do $$
declare
    v_lat double precision;
    v_lon double precision;
begin
    begin
        select latitude, longitude into v_lat, v_lon
        from public.profiles
        where id = '22222222-2222-2222-2222-222222222222';

        raise notice 'SEC-01 BEFORE: VULNERABLE - A read B coordinates (non-null lat=%, lon=%)', v_lat is not null, v_lon is not null;
    exception when insufficient_privilege then
        raise notice 'SEC-01 BEFORE: blocked (unexpected - could not reproduce)';
    end;
end $$;
reset role;

-- ============================================================
-- Apply the real SEC-01 remediation migration
-- ============================================================
\echo ''
\echo '--- applying supabase/migrations/039_profile_coordinate_column_grants.sql ---'
\i supabase/migrations/039_profile_coordinate_column_grants.sql

-- ============================================================
-- SEC-01 - AFTER the remediation
-- ============================================================
\echo ''
\echo '--- SEC-01 AFTER (expect PASS) ---'
set role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);

do $$
declare
    v_lat double precision;
    v_lon double precision;
    v_id uuid;
    v_name text;
    v_city text;
    n integer;
begin
    -- 1. Exact coordinates of another account must be unreadable.
    begin
        select latitude, longitude into v_lat, v_lon
        from public.profiles
        where id = '22222222-2222-2222-2222-222222222222';

        raise notice 'SEC-01 AFTER: STILL VULNERABLE - A read B coordinates lat=% lon=%',
            v_lat, v_lon;
    exception when insufficient_privilege then
        raise notice 'SEC-01 AFTER: PASS - A cannot SELECT B latitude/longitude';
    end;

    -- 2. Legitimate public columns must keep working.
    begin
        select id, display_name, city into v_id, v_name, v_city
        from public.profiles
        where id = '22222222-2222-2222-2222-222222222222';

        raise notice 'SEC-01 AFTER: PASS - public columns readable (id=%, name=%, city=%)',
            v_id, v_name, v_city;
    exception when others then
        raise notice 'SEC-01 AFTER: FAIL - public columns no longer readable: %', sqlerrm;
    end;

    -- 3. The owner can still write their own location.
    update public.profiles
       set latitude = 1.1, longitude = 2.1
     where id = '11111111-1111-1111-1111-111111111111';
    get diagnostics n = row_count;
    raise notice 'SEC-01 AFTER: own location update affected % row(s) (expect 1)', n;

    -- 4. RLS still blocks cross-account writes.
    update public.profiles
       set city = 'HACKED'
     where id = '22222222-2222-2222-2222-222222222222';
    get diagnostics n = row_count;
    raise notice 'SEC-01 AFTER: cross-account update affected % row(s) (expect 0)', n;
end $$;
reset role;

\echo '--- SEC-01 AFTER - anon probe ---'
set role anon;
do $$
begin
    begin
        perform latitude from public.profiles
        where id = '22222222-2222-2222-2222-222222222222';
        raise notice 'SEC-01 AFTER: FAIL - anon read coordinates';
    exception when insufficient_privilege then
        raise notice 'SEC-01 AFTER: PASS - anon denied profiles access';
    end;
end $$;
reset role;

-- ============================================================
-- F-022 - reports, registry and the original function
-- ============================================================
create table public.reports (
    id uuid primary key default gen_random_uuid(),
    reporter_id uuid references public.profiles(id) on delete cascade,
    reported_id uuid references public.profiles(id) on delete cascade,
    report_type text,
    target_id text,
    description text,
    status text default 'pending',
    resolved_by uuid,
    resolved_at timestamptz,
    created_at timestamptz default now(),
    constraint reports_report_type_check check (
        report_type in ('profile', 'photo', 'message', 'scam', 'harassment',
                        'inappropriate_content', 'impersonation',
                        'spam', 'underage', 'unsafe_behavior', 'other')),
    constraint reports_no_self check (reporter_id <> reported_id)
);

create unique index idx_reports_one_open_per_pair
    on public.reports (reporter_id, reported_id)
    where status = 'pending';

alter table public.reports enable row level security;

create policy "users can create reports"
    on public.reports for insert
    with check (reporter_id = auth.uid());

create policy "users can read reports they created"
    on public.reports for select
    using (reporter_id = auth.uid());

grant select, insert on public.reports to authenticated;

create view public.auth_user_state as
select u.id as user_id, u.deleted_at, u.banned_until
from auth.users u
where u.deleted_at is not null or u.banned_until is not null;

revoke all on public.auth_user_state from anon, authenticated;

\echo ''
\echo '--- applying the 026 submit_report body (pre-fix fixture) ---'
\i supabase/test/phase_j/00_submit_report_original.sql

\echo ''
\echo '--- F-022 BEFORE (expect active target REJECTED) ---'
set role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);

begin;
do $$
begin
    begin
        perform public.submit_report(
            '22222222-2222-2222-2222-222222222222', 'harassment', 'before fix');
        raise notice 'F-022 BEFORE: UNEXPECTED - active target accepted';
    exception when others then
        raise notice 'F-022 BEFORE: reproduced - active target rejected -> %', sqlerrm;
    end;
end $$;
rollback;

-- ============================================================
-- Apply the real F-022 remediation migration
-- ============================================================
\echo ''
\echo '--- applying supabase/migrations/040_submit_report_target_eligibility.sql ---'
reset role;
\i supabase/migrations/040_submit_report_target_eligibility.sql

\echo ''
\echo '--- F-022 AFTER (expect PASS for every documented case) ---'
set role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);

begin;
do $$
declare
    v_result jsonb;
    v_count integer;
begin
    -- 1. Active reporter -> valid active target.
    v_result := public.submit_report(
        '22222222-2222-2222-2222-222222222222', 'harassment', 'phase j harness');
    raise notice 'F-022 AFTER: PASS - active target accepted -> %', v_result;

    -- 2. Duplicate report is absorbed, not duplicated.
    v_result := public.submit_report(
        '22222222-2222-2222-2222-222222222222', 'harassment', 'duplicate');
    select count(*) into v_count
      from public.reports
     where reporter_id = '11111111-1111-1111-1111-111111111111'
       and reported_id = '22222222-2222-2222-2222-222222222222';
    raise notice 'F-022 AFTER: duplicate stored % row(s) (expect 1), already_open=%',
        v_count, v_result->>'already_open';

    -- 3. Deleted target.
    begin
        perform public.submit_report(
            '33333333-3333-3333-3333-333333333333', 'harassment', null);
        raise notice 'F-022 AFTER: FAIL - deleted target accepted';
    exception when others then
        raise notice 'F-022 AFTER: PASS - deleted target rejected -> %', sqlerrm;
    end;

    -- 4. Banned target.
    begin
        perform public.submit_report(
            '44444444-4444-4444-4444-444444444444', 'harassment', null);
        raise notice 'F-022 AFTER: FAIL - banned target accepted';
    exception when others then
        raise notice 'F-022 AFTER: PASS - banned target rejected -> %', sqlerrm;
    end;

    -- 5. Non-existent target.
    begin
        perform public.submit_report(
            '99999999-9999-9999-9999-999999999999', 'harassment', null);
        raise notice 'F-022 AFTER: FAIL - unknown target accepted';
    exception when others then
        raise notice 'F-022 AFTER: PASS - unknown target rejected -> %', sqlerrm;
    end;

    -- 6. Self report.
    begin
        perform public.submit_report(
            '11111111-1111-1111-1111-111111111111', 'harassment', null);
        raise notice 'F-022 AFTER: FAIL - self report accepted';
    exception when others then
        raise notice 'F-022 AFTER: PASS - self report rejected -> %', sqlerrm;
    end;

    -- 7. Null target.
    begin
        perform public.submit_report(null, 'harassment', null);
        raise notice 'F-022 AFTER: FAIL - null target accepted';
    exception when others then
        raise notice 'F-022 AFTER: PASS - null target rejected -> %', sqlerrm;
    end;

    -- 8. Invalid category.
    begin
        perform public.submit_report(
            '22222222-2222-2222-2222-222222222222', 'not_a_category', null);
        raise notice 'F-022 AFTER: FAIL - invalid category accepted';
    exception when others then
        raise notice 'F-022 AFTER: PASS - invalid category rejected -> %', sqlerrm;
    end;

    -- 9. Deactivated but live target: product policy keeps reporting possible.
    v_result := public.submit_report(
        '55555555-5555-5555-5555-555555555555', 'other', null);
    raise notice 'F-022 AFTER: PASS - inactive-but-live target accepted -> %', v_result;

    -- 10. Reporter can read their own reports.
    select count(*) into v_count from public.reports;
    raise notice 'F-022 AFTER: reporter A sees % own report(s)', v_count;
end $$;

-- 11. Target B cannot read A's reports.
select set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', false);
select count(*) as b_visible_reports_expected_0 from public.reports;

-- 12. Unauthenticated caller.
select set_config('request.jwt.claim.sub', '', false);
do $$
begin
    begin
        perform public.submit_report(
            '22222222-2222-2222-2222-222222222222', 'harassment', null);
        raise notice 'F-022 AFTER: FAIL - unauthenticated report accepted';
    exception when others then
        raise notice 'F-022 AFTER: PASS - unauthenticated rejected -> %', sqlerrm;
    end;
end $$;

-- 13. Rate limit (20/24h) is unchanged.
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);
reset role;
insert into public.reports (reporter_id, reported_id, report_type, status)
select '11111111-1111-1111-1111-111111111111',
       '22222222-2222-2222-2222-222222222222',
       'other', 'resolved'
from generate_series(1, 20);
set role authenticated;
do $$
begin
    begin
        perform public.submit_report(
            '22222222-2222-2222-2222-222222222222', 'other', null);
        raise notice 'F-022 AFTER: FAIL - rate limit not enforced';
    exception when others then
        raise notice 'F-022 AFTER: PASS - rate limit enforced -> %', sqlerrm;
    end;
end $$;
rollback;

reset role;
select set_config('request.jwt.claim.sub', '', false);

\echo ''
\echo '============================================================'
\echo 'Harness complete. Any FAIL / STILL VULNERABLE marker above is a gate failure.'
\echo '============================================================'

