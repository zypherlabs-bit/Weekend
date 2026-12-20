-- ============================================================
-- 048 remediation assertions (F6-R, match race, notifications, referral)
-- Run AFTER 046/047/048 are applied and after the earlier suites.
-- ============================================================

\set ON_ERROR_STOP on

\echo '--- 048: stale triggers removed, unique index and guards present ---'
do $$
declare
    n integer;
begin
    select count(*) into n from pg_trigger
    where tgname in ('on_like_insert', 'referrals_updated_at') and not tgisinternal;
    perform harness.record('048', 'stale on_like_insert / referrals_updated_at triggers dropped',
        n = 0, 'n=' || n);

    select count(*) into n from pg_indexes
    where schemaname = 'public' and tablename = 'conversations'
      and indexname = 'conversations_match_id_unique';
    perform harness.record('048', 'conversations.match_id unique index exists', n = 1, 'n=' || n);

    select count(*) into n from pg_proc
    where proname = 'record_like' and prosrc like '%pg_advisory_xact_lock%';
    perform harness.record('048', 'record_like serializes per-pair (advisory lock)', n = 1, 'n=' || n);

    select count(*) into n from pg_proc
    where proname = 'get_nearby_profiles' and prosrc like '%caller_account_blocked%';
    perform harness.record('048', 'get_nearby_profiles guards banned callers', n = 1, 'n=' || n);
end $$;

\echo '--- 048: mutual like credits referral for the LIKER and notifies ---'
-- Fixture seeded referral A -> I (pending). R likes I first, then I likes R:
-- the final like's LIKER is I (the referee), which the pre-048
-- `referee_id = new.liked_id` clause would have missed.
set role authenticated;
select harness.act(harness.uid_r());
do $$
begin
    perform public.record_like(harness.uid_i());
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_i());
do $$
declare
    v jsonb;
    n integer;
begin
    v := public.record_like(harness.uid_r());

    perform harness.record('048', 'mutual like produces a match',
        (v->>'matched')::boolean, v::text);

    select count(*) into n from public.referrals
    where referrer_id = harness.uid_a() and referee_id = harness.uid_i()
      and status = 'successful' and credited_at is not null;
    perform harness.record('048', 'referral credits when referee is the liker',
        n = 1, 'n=' || n);
end $$;
reset role;

do $$
declare
    n integer;
begin
    select count(*) into n from public.notifications
    where user_id in (harness.uid_r(), harness.uid_i()) and type = 'new_match';
    perform harness.record('048', 'new_match notification emitted for both users',
        n >= 2, 'n=' || n);
end $$;

\echo '--- 048: banned caller cannot browse the nearby deck ---'
set role authenticated;
select harness.act(harness.uid_e());
do $$
begin
    begin
        perform public.get_nearby_profiles(
            harness.uid_e(), 10, 0, 20000, null, 18, 100, 'nearby', null
        );
        perform harness.record('048', 'banned caller browse is rejected', false, 'returned rows');
    exception when others then
        perform harness.record('048', 'banned caller browse is rejected',
            sqlerrm = 'Account unavailable', sqlerrm);
    end;
end $$;
reset role;

\echo '--- 048: banned liker is excluded from received likes ---'
-- Seed a like FROM the banned account directly (service path, auth.uid() null).
select set_config('request.jwt.claim.sub', '', false);
insert into public.likes (liker_id, liked_id)
values (harness.uid_e(), harness.uid_j())
on conflict (liker_id, liked_id) do nothing;

set role authenticated;
select harness.act(harness.uid_j());
do $$
declare
    v_ids uuid[];
begin
    select array_agg(other_user_id) into v_ids
    from public.get_received_likes(100, 0);
    perform harness.record('048', 'banned liker E is absent from received likes',
        not coalesce(v_ids @> array[harness.uid_e()], false),
        'ids=' || coalesce(array_to_string(v_ids, ','), '<empty>'));
end $$;
reset role;

\echo '048 remediation suite complete'
