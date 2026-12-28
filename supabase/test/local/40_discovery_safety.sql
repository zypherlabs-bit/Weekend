-- ============================================================
-- Discovery and interaction safety on the real schema
-- Run AFTER 039/040/041/042 have been applied.
-- ============================================================

\set ON_ERROR_STOP on

\echo '--- 042: banned/deleted/inactive accounts are absent from discovery ---'
set role authenticated;
select harness.act(harness.uid_j());
do $$
declare
    v_ids uuid[];
    v_names text[];
begin
    select array_agg(profile_id), array_agg(display_name)
      into v_ids, v_names
    from public.get_nearby_profiles(
        harness.uid_j(), 50, 0, 20000, null, 18, 100, 'nearby', null
    );

    perform harness.record(
        'DISCOVERY', 'deck contains active, activated candidates',
        v_ids @> array[harness.uid_a(), harness.uid_b(), harness.uid_c(),
                       harness.uid_g(), harness.uid_r(), harness.uid_h(),
                       harness.uid_i(), harness.uid_k()],
        array_to_string(v_names, ', ')
    );
    perform harness.record(
        'DISCOVERY', 'deck excludes actively banned E',
        not (v_ids @> array[harness.uid_e()]),
        'contains_e=' || (v_ids @> array[harness.uid_e()])::text
    );
    perform harness.record(
        'DISCOVERY', 'deck excludes deleted D',
        not (v_ids @> array[harness.uid_d()]),
        'contains_d=' || (v_ids @> array[harness.uid_d()])::text
    );
    perform harness.record(
        'DISCOVERY', 'deck excludes inactive F',
        not (v_ids @> array[harness.uid_f()]),
        'contains_f=' || (v_ids @> array[harness.uid_f()])::text
    );

    select array_agg(profile_id), array_agg(display_name)
      into v_ids, v_names
    from public.search_profiles(
        harness.uid_j(), 50, 0, 20000, 12.9716, 77.5946, 'Bengaluru'
    );

    perform harness.record(
        'DISCOVERY', 'search excludes actively banned E',
        not (v_ids @> array[harness.uid_e()]),
        'contains_e=' || (v_ids @> array[harness.uid_e()])::text
    );
    perform harness.record(
        'DISCOVERY', 'search excludes deleted D',
        not (v_ids @> array[harness.uid_d()]),
        'contains_d=' || (v_ids @> array[harness.uid_d()])::text
    );
    perform harness.record(
        'DISCOVERY', 'search still contains expired-ban G after 041',
        v_ids @> array[harness.uid_g()],
        array_to_string(v_names, ', ')
    );
end $$;

\echo '--- 042: a like cannot reach banned or deleted accounts ---'
do $$
begin
    begin
        perform public.record_like(harness.uid_e());
        perform harness.record('DISCOVERY', 'like to actively banned E is rejected', false, 'accepted');
    exception when others then
        perform harness.record(
            'DISCOVERY', 'like to actively banned E is rejected',
            sqlerrm = 'Profile unavailable', sqlerrm
        );
    end;

    begin
        perform public.record_like(harness.uid_d());
        perform harness.record('DISCOVERY', 'like to deleted D is rejected', false, 'accepted');
    exception when others then
        perform harness.record(
            'DISCOVERY', 'like to deleted D is rejected',
            not exists (
                select 1 from public.likes
                where liker_id = harness.uid_j() and liked_id = harness.uid_d()
            ),
            sqlerrm
        );
    end;

    begin
        perform public.record_like(harness.uid_j());
        perform harness.record('DISCOVERY', 'self-like is rejected', false, 'accepted');
    exception when others then
        perform harness.record(
            'DISCOVERY', 'self-like is rejected',
            sqlerrm = 'Invalid target', sqlerrm
        );
    end;
end $$;
reset role;

\echo '--- 042: elapsed ban is restored when the ban clears ---'
do $$
begin
    update auth.users
       set banned_until = now() - interval '1 hour'
     where id = harness.uid_e();
end $$;

set role authenticated;
select harness.act(harness.uid_j());
do $$
declare
    v_ids uuid[];
begin
    select array_agg(profile_id) into v_ids
    from public.get_nearby_profiles(
        harness.uid_j(), 50, 0, 20000, null, 18, 100, 'nearby', null
    );
    perform harness.record(
        'DISCOVERY', 'E re-enters discovery once the ban elapses',
        v_ids @> array[harness.uid_e()],
        'contains_e=' || (v_ids @> array[harness.uid_e()])::text
    );
end $$;
reset role;

update auth.users
   set banned_until = now() + interval '7 days'
 where id = harness.uid_e();

\echo '--- blocks are mutual in discovery ---'
set role authenticated;
select harness.act(harness.uid_j());
do $$
declare
    n integer;
begin
    insert into public.blocks (blocker_id, blocked_id)
    values (harness.uid_j(), harness.uid_h())
    on conflict (blocker_id, blocked_id) do nothing;
    get diagnostics n = row_count;
    perform harness.record('DISCOVERY', 'J can block H', n = 1, 'rows=' || n);
end $$;

do $$
declare
    v_ids uuid[];
begin
    select array_agg(profile_id) into v_ids
    from public.get_nearby_profiles(
        harness.uid_j(), 50, 0, 20000, null, 18, 100, 'nearby', null
    );
    perform harness.record(
        'DISCOVERY', 'blocker J no longer sees H',
        not (v_ids @> array[harness.uid_h()]),
        'contains_h=' || (v_ids @> array[harness.uid_h()])::text
    );

    select array_agg(profile_id) into v_ids
    from public.search_profiles(
        harness.uid_j(), 50, 0, 20000, 12.9716, 77.5946, 'Bengaluru'
    );
    perform harness.record(
        'DISCOVERY', 'search excludes blocked H',
        not (v_ids @> array[harness.uid_h()]),
        'contains_h=' || (v_ids @> array[harness.uid_h()])::text
    );

    begin
        perform public.record_like(harness.uid_h());
        perform harness.record('DISCOVERY', 'like to blocked H is rejected', false, 'accepted');
    exception when others then
        perform harness.record(
            'DISCOVERY', 'like to blocked H is rejected',
            sqlerrm = 'You cannot like this user', sqlerrm
        );
    end;
end $$;
reset role;

select harness.act(harness.uid_h());
do $$
declare
    v_ids uuid[];
begin
    select array_agg(profile_id) into v_ids
    from public.get_nearby_profiles(
        harness.uid_h(), 50, 0, 20000, null, 18, 100, 'nearby', null
    );
    perform harness.record(
        'DISCOVERY', 'blocked H no longer sees J',
        not (v_ids @> array[harness.uid_j()]),
        'contains_j=' || (v_ids @> array[harness.uid_j()])::text
    );
end $$;
reset role;

select harness.act(harness.uid_j());
delete from public.blocks
 where blocker_id = harness.uid_j() and blocked_id = harness.uid_h();
do $$
declare
    v_ids uuid[];
begin
    select array_agg(profile_id) into v_ids
    from public.get_nearby_profiles(
        harness.uid_j(), 50, 0, 20000, null, 18, 100, 'nearby', null
    );
    perform harness.record(
        'DISCOVERY', 'H returns to the deck after unblock',
        v_ids @> array[harness.uid_h()],
        'contains_h=' || (v_ids @> array[harness.uid_h()])::text
    );
end $$;
reset role;

\echo 'discovery safety suite complete'
