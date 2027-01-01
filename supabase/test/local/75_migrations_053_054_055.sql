-- ============================================================
-- 75 - Verification of staged migrations 053 / 054 / 055
-- ============================================================
-- Runs AFTER the full baseline replay (001-052) and the three
-- staged migrations have been applied. Uses the existing harness
-- fixture identities (A..K) seeded by 10_fixture.sql.
--
-- 053: mutual age/gender compatibility at match time.
-- 054: coordinate range CHECKs + jump detection + freshness.
-- 055: spatial index + ST_DWithin distance filter.
-- ============================================================

\set ON_ERROR_STOP on

-- ============================================================
-- 053 — ages_compatible / genders_compatible (predicate checks)
-- ============================================================
\echo '--- 053 mutual compatibility predicates ---'

-- A (Woman, DOB 1995) and B (Man, DOB 1994), both default prefs.
-- Defaults: preferred_age [18,65]; interested_in '{}' (all genders).
do $$
declare
    v boolean;
begin
    v := public.ages_compatible(harness.uid_a(), harness.uid_b());
    perform harness.record('M053', 'ages_compatible default ranges true', v, coalesce(v::text, 'null'));

    v := public.genders_compatible(harness.uid_a(), harness.uid_b());
    perform harness.record('M053', 'genders_compatible empty interested_in true', v, coalesce(v::text, 'null'));
end $$;

-- Restrict B's age preference to <= 30: A (age ~32) should become incompatible.
do $$
declare
    v boolean;
begin
    update public.user_settings set preferred_age_min = 18, preferred_age_max = 30
     where user_id = harness.uid_b();
    v := public.ages_compatible(harness.uid_a(), harness.uid_b());
    perform harness.record('M053', 'ages_compatible false when A outside B range', (v is false), coalesce(v::text, 'null'));
    -- restore
    update public.user_settings set preferred_age_min = 18, preferred_age_max = 65
     where user_id = harness.uid_b();
end $$;

-- Restrict A's age preference to >= 40: B (age ~33) becomes incompatible.
do $$
declare
    v boolean;
begin
    update public.user_settings set preferred_age_min = 40, preferred_age_max = 65
     where user_id = harness.uid_a();
    v := public.ages_compatible(harness.uid_a(), harness.uid_b());
    perform harness.record('M053', 'ages_compatible false when B outside A range', (v is false), coalesce(v::text, 'null'));
    update public.user_settings set preferred_age_min = 18, preferred_age_max = 65
     where user_id = harness.uid_a();
end $$;

-- Restrict B's interested_in to ['Woman']: A (Woman) is wanted by B.
-- Restrict A's interested_in to ['Woman']: B (Man) is NOT wanted by A.
do $$
declare
    v boolean;
begin
    update public.profiles set interested_in = array['Woman'] where id = harness.uid_b();
    v := public.genders_compatible(harness.uid_a(), harness.uid_b());
    -- A wants B (A interested_in still '{}' -> all), B wants A (Woman) -> true
    perform harness.record('M053', 'genders_compatible true when B wants A gender', v, coalesce(v::text, 'null'));

    update public.profiles set interested_in = array['Woman'] where id = harness.uid_a();
    v := public.genders_compatible(harness.uid_a(), harness.uid_b());
    -- A wants Woman, but B is Man -> A does not want B -> false
    perform harness.record('M053', 'genders_compatible false when A does not want B gender', (v is false), coalesce(v::text, 'null'));

    update public.profiles set interested_in = '{}' where id in (harness.uid_a(), harness.uid_b());
end $$;

-- ============================================================
-- 053 — match gating: an incompatible pair must NOT create a match
-- ============================================================
\echo '--- 053 match gating ---'
-- Use fresh identities J (Woman) and H (Man) that are not already matched.
-- Make H's age preference exclude J (J is ~38 from DOB 1987; H wants <=35).
do $$
declare
    n integer;
begin
    update public.user_settings set preferred_age_min = 18, preferred_age_max = 35
     where user_id = harness.uid_h();
    update public.profiles set interested_in = '{}' where id in (harness.uid_j(), harness.uid_h());

    -- Both like each other; a match must NOT be created (age incompatible).
    insert into public.likes (liker_id, liked_id) values (harness.uid_j(), harness.uid_h())
    on conflict do nothing;
    insert into public.likes (liker_id, liked_id) values (harness.uid_h(), harness.uid_j())
    on conflict do nothing;

    select count(*) into n from public.matches
     where (user_a_id = harness.uid_j() and user_b_id = harness.uid_h())
        or (user_a_id = harness.uid_h() and user_b_id = harness.uid_j());
    perform harness.record('M053', 'no match for age-incompatible mutual like', n = 0, 'matches=' || n);

    -- restore H's age preference so later suites are unaffected
    update public.user_settings set preferred_age_min = 18, preferred_age_max = 65
     where user_id = harness.uid_h();
end $$;

-- ============================================================
-- 054 — coordinate range CHECK constraints
-- ============================================================
\echo '--- 054 coordinate validation ---'
do $$
declare
    v boolean;
begin
    -- latitude > 90 must be rejected by the CHECK constraint
    v := false;
    begin
        update public.profiles set latitude = 91.0 where id = harness.uid_a();
    exception when check_violation then
        v := true;
    end;
    perform harness.record('M054', 'latitude > 90 rejected', v, null);

    v := false;
    begin
        update public.profiles set longitude = 181.0 where id = harness.uid_a();
    exception when check_violation then
        v := true;
    end;
    perform harness.record('M054', 'longitude > 180 rejected', v, null);

    v := false;
    begin
        update public.profiles set latitude = -91.0 where id = harness.uid_a();
    exception when check_violation then
        v := true;
    end;
    perform harness.record('M054', 'latitude < -90 rejected', v, null);
end $$;

-- ============================================================
-- 054 — jump detection (a >1000 km move within 1 hour is rejected)
-- ============================================================
\echo '--- 054 jump detection ---'
do $$
declare
    v boolean;
begin
    -- Seed a fresh location + recent timestamp for J (Viewer J, in Bengaluru).
    update public.profiles
       set latitude = 12.9716, longitude = 77.5946, location_updated_at = now()
     where id = harness.uid_j();

    -- Attempt a ~1750 km jump to Delhi within the freshness window.
    v := false;
    begin
        update public.profiles set latitude = 28.6139, longitude = 77.2090
         where id = harness.uid_j();
    exception when check_violation then
        v := true;
    end;
    perform harness.record('M054', 'jump > 1000 km within 1 hour rejected', v, null);

    -- A small move is allowed.
    v := false;
    begin
        update public.profiles set latitude = 12.9717, longitude = 77.5947
         where id = harness.uid_j();
        v := true;
    exception when others then
        v := false;
    end;
    perform harness.record('M054', 'small move allowed', v, null);

    -- Reset J's coordinates so later discovery checks stay deterministic.
    update public.profiles set latitude = 12.9716, longitude = 77.5946
     where id = harness.uid_j();
end $$;

-- ============================================================
-- 055 — spatial index exists
-- ============================================================
\echo '--- 055 spatial index ---'
do $$
declare
    n integer;
begin
    select count(*) into n from pg_indexes
     where schemaname = 'public' and tablename = 'profiles' and indexname = 'idx_profiles_location_gist';
    perform harness.record('M055', 'GiST index idx_profiles_location_gist exists', n = 1, 'indexes=' || n);

    select count(*) into n from information_schema.columns
     where table_schema = 'public' and table_name = 'profiles' and column_name = 'location';
    perform harness.record('M055', 'profiles.location geography column exists', n = 1, 'cols=' || n);
end $$;

-- ============================================================
-- 055 — distance filter in get_nearby_profiles
-- ============================================================
\echo '--- 055 distance filter ---'
-- A is in Bengaluru (12.9716, 77.5946); C is in Mumbai (19.0760, 72.8777, ~850 km).
-- With a 50 km radius, C must be excluded; with a 20000 km (>=1000 => unbounded),
-- C may appear (subject to other eligibility).
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    v_ids uuid[];
    contains_c boolean;
begin
    select coalesce(array_agg(profile_id), '{}') into v_ids
      from public.get_nearby_profiles(harness.uid_a(), 50, 0, 50, null, 18, 100, 'nearby', null);
    contains_c := v_ids @> array[harness.uid_c()];
    perform harness.record('M055', 'nearby 50 km excludes ~850 km candidate', (contains_c is false), 'contains_c=' || contains_c::text);
end $$;
reset role;

-- Direct ST_DWithin predicate check (bypasses discovery filters, which
-- independently exclude B because A and B are already matched).
do $$
declare
    v_near boolean;
    v_far boolean;
begin
    select ST_DWithin(a.location, b.location, 50000) into v_near
      from public.profiles a, public.profiles b
     where a.id = harness.uid_a() and b.id = harness.uid_b();
    select ST_DWithin(a.location, c.location, 50000) into v_far
      from public.profiles a, public.profiles c
     where a.id = harness.uid_a() and c.id = harness.uid_c();
    perform harness.record('M055', 'ST_DWithin: ~50 m pair within 50 km', (v_near is true), 'near=' || v_near::text);
    perform harness.record('M055', 'ST_DWithin: ~850 km pair outside 50 km', (v_far is false), 'far=' || v_far::text);
end $$;

-- ============================================================
-- Summary section
-- ============================================================
do $$
declare
    n integer;
begin
    select count(*) into n from harness.results where section in ('M053','M054','M055') and not ok;
    perform harness.record('M053/054/055', 'staged-migration verification has zero failures', n = 0, 'failed=' || n);
end $$;

\echo '75_migrations_053_054_055 complete'
