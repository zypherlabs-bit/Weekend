-- ============================================================
-- Block, unmatch and moderation safety on the real schema
-- Run AFTER 039/040/041/042 have been applied.
-- ============================================================

\set ON_ERROR_STOP on

\echo '--- block unwinds the match, conversation, likes and passes ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    v_match uuid;
    v_conv uuid;
    n integer;
begin
    select m.id into v_match
    from public.matches m
    where (m.user_a_id, m.user_b_id) = (
        least(harness.uid_a(), harness.uid_b()),
        greatest(harness.uid_a(), harness.uid_b())
    );
    select c.id into v_conv from public.conversations c where c.match_id = v_match;

    perform harness.record(
        'BLOCKS', 'A-B match exists before the block',
        v_match is not null and v_conv is not null,
        'match=' || coalesce(v_match::text, 'null')
    );

    insert into public.blocks (blocker_id, blocked_id)
    values (harness.uid_a(), harness.uid_b());
    get diagnostics n = row_count;
    perform harness.record('BLOCKS', 'A can block B', n = 1, 'rows=' || n);

    select count(*) into n from public.matches m
    where (m.user_a_id, m.user_b_id) = (
        least(harness.uid_a(), harness.uid_b()),
        greatest(harness.uid_a(), harness.uid_b())
    );
    perform harness.record('BLOCKS', 'block deletes the A-B match', n = 0, 'rows=' || n);

    select count(*) into n from public.conversations where id = v_conv;
    perform harness.record('BLOCKS', 'block deletes the A-B conversation', n = 0, 'rows=' || n);

    select count(*) into n from public.messages where conversation_id = v_conv;
    perform harness.record('BLOCKS', 'block deletes the A-B messages', n = 0, 'rows=' || n);

    select count(*) into n from public.likes
    where (liker_id, liked_id) in (
        (harness.uid_a(), harness.uid_b()),
        (harness.uid_b(), harness.uid_a())
    );
    perform harness.record('BLOCKS', 'block deletes both directional likes', n = 0, 'rows=' || n);

    select count(*) into n from public.passes
    where (user_id, target_id) in (
        (harness.uid_a(), harness.uid_b()),
        (harness.uid_b(), harness.uid_a())
    );
    perform harness.record('BLOCKS', 'block deletes both directional passes', n = 0, 'rows=' || n);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_b());
do $$
declare
    n integer;
begin
    select count(*) into n
    from public.notifications
    where user_id = harness.uid_b()
      and type = 'safety_alert'
      and data->>'reason' = 'blocked'
      and data->>'blocked_by' = harness.uid_a()::text;
    perform harness.record('BLOCKS', 'blocked B is notified', n >= 1, 'rows=' || n);

    select count(*) into n from public.blocks
    where blocker_id = harness.uid_a() and blocked_id = harness.uid_b();
    perform harness.record('BLOCKS', 'blocked B can see the block row', n = 1, 'rows=' || n);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_c());
do $$
declare
    n integer;
begin
    select count(*) into n from public.blocks
    where blocker_id = harness.uid_a() and blocked_id = harness.uid_b();
    perform harness.record('BLOCKS', 'uninvolved C cannot see the block row', n = 0, 'rows=' || n);

    delete from public.blocks
    where blocker_id = harness.uid_a() and blocked_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('BLOCKS', 'uninvolved C cannot remove the block', n = 0, 'rows=' || n);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    v_ids uuid[];
begin
    select array_agg(profile_id) into v_ids
    from public.get_nearby_profiles(
        harness.uid_a(), 50, 0, 20000, null, 18, 100, 'nearby', null
    );
    perform harness.record(
        'BLOCKS', 'blocked B is absent from A deck',
        not (v_ids @> array[harness.uid_b()]),
        'contains_b=' || (v_ids @> array[harness.uid_b()])::text
    );

    begin
        insert into public.blocks (blocker_id, blocked_id)
        values (harness.uid_a(), harness.uid_a());
        perform harness.record('BLOCKS', 'self-block is rejected', false, 'inserted');
    exception when check_violation then
        perform harness.record('BLOCKS', 'self-block is rejected', true, 'check_violation');
    end;
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_b());
do $$
declare
    v_ids uuid[];
begin
    select array_agg(profile_id) into v_ids
    from public.get_nearby_profiles(
        harness.uid_b(), 50, 0, 20000, null, 18, 100, 'nearby', null
    );
    perform harness.record(
        'BLOCKS', 'blocker A is absent from B deck',
        not (v_ids @> array[harness.uid_a()]),
        'contains_a=' || (v_ids @> array[harness.uid_a()])::text
    );
end $$;

\echo '--- unblock restores visibility, not the match ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
    v_ids uuid[];
begin
    delete from public.blocks
    where blocker_id = harness.uid_a() and blocked_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('BLOCKS', 'blocker A can remove the block', n = 1, 'rows=' || n);

    select count(*) into n from public.matches m
    where (m.user_a_id, m.user_b_id) = (
        least(harness.uid_a(), harness.uid_b()),
        greatest(harness.uid_a(), harness.uid_b())
    );
    perform harness.record('BLOCKS', 'unblock does not restore the match', n = 0, 'rows=' || n);

    select array_agg(profile_id) into v_ids
    from public.get_nearby_profiles(
        harness.uid_a(), 50, 0, 20000, null, 18, 100, 'nearby', null
    );
    perform harness.record(
        'BLOCKS', 'B returns to A deck after unblock',
        v_ids @> array[harness.uid_b()],
        'contains_b=' || (v_ids @> array[harness.uid_b()])::text
    );

    perform public.record_like(harness.uid_b());
    select count(*) into n from public.likes
    where liker_id = harness.uid_a() and liked_id = harness.uid_b();
    perform harness.record('BLOCKS', 'A can like B again after unblock', n = 1, 'rows=' || n);

    select count(*) into n from public.matches m
    where (m.user_a_id, m.user_b_id) = (
        least(harness.uid_a(), harness.uid_b()),
        greatest(harness.uid_a(), harness.uid_b())
    );
    perform harness.record('BLOCKS', 'one-way like does not re-create the match', n = 0, 'rows=' || n);

    delete from public.likes
    where liker_id = harness.uid_a() and liked_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('BLOCKS', 'test like cleaned up', n = 1, 'rows=' || n);
end $$;
reset role;

\echo '--- a blocked target remains reportable (safety policy) ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    v jsonb;
    n integer;
begin
    insert into public.blocks (blocker_id, blocked_id)
    values (harness.uid_a(), harness.uid_b())
    on conflict do nothing;

    v := public.submit_report(harness.uid_b(), 'harassment', 'report after block');
    perform harness.record(
        'BLOCKS', 'blocked target remains reportable',
        (v->>'submitted')::boolean,
        'result=' || (v->>'submitted')
    );

    delete from public.blocks
    where blocker_id = harness.uid_a() and blocked_id = harness.uid_b();

    select count(*) into n
    from public.get_nearby_profiles(
        harness.uid_a(), 50, 0, 20000, null, 18, 100, 'nearby', null
    )
    where profile_id = harness.uid_b();
    perform harness.record(
        'BLOCKS', 'an open report keeps B out of the A deck',
        n = 0, 'rows=' || n
    );
end $$;
reset role;

\echo '--- unmatch ---'
set role authenticated;
select harness.act(harness.uid_c());
do $$
declare
    v_match uuid;
    n integer;
begin
    select m.id into v_match
    from public.matches m
    where (m.user_a_id, m.user_b_id) = (
        least(harness.uid_c(), harness.uid_k()),
        greatest(harness.uid_c(), harness.uid_k())
    );
    perform harness.record(
        'UNMATCH', 'C-K match exists before unmatch',
        v_match is not null,
        'match=' || coalesce(v_match::text, 'null')
    );

    begin
        perform public.unmatch_match(v_match);
        perform harness.record('UNMATCH', 'C unmatches K', true, 'returned true');
    exception when others then
        perform harness.record('UNMATCH', 'C unmatches K', false, sqlerrm);
    end;

    select count(*) into n from public.matches m
    where (m.user_a_id, m.user_b_id) = (
        least(harness.uid_c(), harness.uid_k()),
        greatest(harness.uid_c(), harness.uid_k())
    );
    perform harness.record('UNMATCH', 'match is deleted', n = 0, 'rows=' || n);

    select count(*) into n from public.likes
    where (liker_id, liked_id) in (
        (harness.uid_c(), harness.uid_k()),
        (harness.uid_k(), harness.uid_c())
    );
    perform harness.record('UNMATCH', 'both directional likes are deleted', n = 0, 'rows=' || n);

    perform harness.record(
        'UNMATCH', 'repeating the unmatch returns false',
        not public.unmatch_match(v_match),
        'second call returned false'
    );
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_j());
do $$
declare
    v_match uuid;
begin
    select m.id into v_match
    from public.matches m
    where (m.user_a_id, m.user_b_id) = (
        least(harness.uid_c(), harness.uid_k()),
        greatest(harness.uid_c(), harness.uid_k())
    );
    perform harness.record(
        'UNMATCH', 'outsider cannot unmatch C-K',
        not public.unmatch_match(coalesce(v_match, gen_random_uuid())),
        'returned false'
    );
end $$;
reset role;

\echo 'block and unmatch suite complete'
