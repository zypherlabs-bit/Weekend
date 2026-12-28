-- ============================================================
-- Account deletion behaviour on the real schema
-- Run AFTER 039/040/041/042 and after the interaction suites.
--
-- The Edge Function performs two steps: the SQL RPC below, then
-- `auth.admin.deleteUser` through the GoTrue Admin API. The local
-- harness can only simulate the second step with a trusted DELETE on
-- auth.users; the HTTP call itself is BLOCKED without Supabase.
-- ============================================================

\set ON_ERROR_STOP on

\echo '--- seed deletion-specific rows for K ---'
insert into public.referrals (id, referrer_id, referee_id, referral_code, status)
values ('f0000000-0000-4000-8000-000000000003', harness.uid_k(), harness.uid_i(),
        'WKND-DELETE-K', 'pending')
on conflict do nothing;

insert into public.verification_requests (id, user_id, status)
values ('f0000000-0000-4000-8000-000000000004', harness.uid_k(), 'pending')
on conflict do nothing;

insert into public.plans (id, creator_id, title, category, venue, time, description, privacy_level)
values ('a0000000-0000-4000-8000-000000000002', harness.uid_k(),
        'K deletion plan', 'Coffee', 'Koramangala', 'Friday 7pm', 'cleanup', 'public')
on conflict do nothing;

insert into public.notifications (id, user_id, type, title, body, data)
values ('c0000000-0000-4000-8000-000000000003', harness.uid_k(),
        'safety_alert', 'Deletion test', 'Row must cascade', '{}'::jsonb)
on conflict do nothing;

insert into public.device_tokens (id, user_id, device_id, token, platform)
values ('d0000000-0000-4000-8000-000000000003', harness.uid_k(),
        'device-k', 'token-k', 'android')
on conflict do nothing;

insert into public.blocks (blocker_id, blocked_id)
values (harness.uid_k(), harness.uid_a())
on conflict (blocker_id, blocked_id) do nothing;

insert into public.reports (reporter_id, reported_id, report_type, status)
select harness.uid_k(), harness.uid_r(), 'spam', 'resolved'
where not exists (
    select 1 from public.reports
    where reporter_id = harness.uid_k() and reported_id = harness.uid_r()
);

do $$
declare
    n integer;
begin
    select count(*) into n from public.profile_photos where user_id = harness.uid_k();
    perform harness.record('DELETION', 'K starts with approved photos', n = 4, 'rows=' || n);
    select count(*) into n from public.plans where creator_id = harness.uid_k();
    perform harness.record('DELETION', 'K starts with a plan', n = 1, 'rows=' || n);
    select count(*) into n from public.referrals where referrer_id = harness.uid_k();
    perform harness.record('DELETION', 'K starts with a referral', n = 1, 'rows=' || n);
end $$;

\echo '--- ownership and authentication guards ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
begin
    begin
        perform public.delete_user_account(harness.uid_k(), 'forged');
        perform harness.record('DELETION', 'A cannot delete K', false, 'deleted');
    exception when others then
        perform harness.record(
            'DELETION', 'A cannot delete K',
            sqlerrm = 'Not authorized to access another user''s data', sqlerrm
        );
    end;
end $$;
reset role;

set role anon;
do $$
begin
    begin
        perform public.delete_user_account(harness.uid_k(), 'anon');
        perform harness.record('DELETION', 'anon cannot execute delete_user_account', false, 'executed');
    exception when insufficient_privilege then
        perform harness.record('DELETION', 'anon cannot execute delete_user_account', true, 'permission denied');
    end;
end $$;
reset role;

\echo '--- K deletes their own account (SQL step) ---'
set role authenticated;
select harness.act(harness.uid_k());
do $$
declare
    v jsonb;
    n integer;
begin
    v := public.delete_user_account(harness.uid_k(), 'user_request');

    perform harness.record(
        'DELETION', 'delete_user_account reports success',
        (v->>'success')::boolean and v->>'user_id' = harness.uid_k()::text,
        v::text
    );

    select count(*) into n from public.referrals
    where referrer_id = harness.uid_k() or referee_id = harness.uid_k();
    perform harness.record('DELETION', 'referrals are removed', n = 0, 'rows=' || n);

    select count(*) into n from public.verification_requests where user_id = harness.uid_k();
    perform harness.record('DELETION', 'verification requests are removed', n = 0, 'rows=' || n);

    select count(*) into n from public.plans where creator_id = harness.uid_k();
    perform harness.record('DELETION', 'plans are removed', n = 0, 'rows=' || n);

    -- Documented gap: the RPC does not remove auth.users or profiles; the
    -- Edge Function must call auth.admin.deleteUser afterwards.
    select count(*) into n from public.profiles where id = harness.uid_k();
    perform harness.record(
        'DELETION', 'SQL step leaves the profile until the Admin API deletes auth.users (documented gap)',
        n = 1,
        'profiles=' || n
    );
    select count(*) into n from public.profile_photos where user_id = harness.uid_k();
    perform harness.record(
        'DELETION', 'SQL step leaves dependent rows until auth.users is deleted (documented gap)',
        n = 4,
        'photos=' || n
    );
end $$;
reset role;

-- The audit row is written by the RPC; it is read as the database owner
-- because moderation_events is not readable by regular users.
do $$
declare
    n integer;
begin
    select count(*) into n from public.moderation_events
    where user_id = harness.uid_k() and action = 'delete' and reason = 'user_request';
    perform harness.record('DELETION', 'deletion is audited', n = 1, 'rows=' || n);
end $$;

\echo '--- trusted Admin API step: auth.users delete cascades ---'
delete from auth.users where id = harness.uid_k();

do $$
declare
    n integer;
begin
    select count(*) into n from public.profiles where id = harness.uid_k();
    perform harness.record('DELETION', 'auth.users delete removes the profile', n = 0, 'rows=' || n);

    select count(*) into n from public.profile_photos where user_id = harness.uid_k();
    perform harness.record('DELETION', 'photos cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.user_settings where user_id = harness.uid_k();
    perform harness.record('DELETION', 'settings cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.user_interests where user_id = harness.uid_k();
    perform harness.record('DELETION', 'interests cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.notifications where user_id = harness.uid_k();
    perform harness.record('DELETION', 'notifications cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.device_tokens where user_id = harness.uid_k();
    perform harness.record('DELETION', 'device tokens cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.blocks
    where blocker_id = harness.uid_k() or blocked_id = harness.uid_k();
    perform harness.record('DELETION', 'blocks cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.reports
    where reporter_id = harness.uid_k() or reported_id = harness.uid_k();
    perform harness.record('DELETION', 'reports cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.likes
    where liker_id = harness.uid_k() or liked_id = harness.uid_k();
    perform harness.record('DELETION', 'likes cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.matches
    where user_a_id = harness.uid_k() or user_b_id = harness.uid_k();
    perform harness.record('DELETION', 'matches cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.conversations c
    join public.matches m on m.id = c.match_id
    where m.user_a_id = harness.uid_k() or m.user_b_id = harness.uid_k();
    perform harness.record('DELETION', 'conversations cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.messages where sender_id = harness.uid_k();
    perform harness.record('DELETION', 'sent messages cascade', n = 0, 'rows=' || n);

    select count(*) into n from public.moderation_events where user_id = harness.uid_k();
    perform harness.record('DELETION', 'moderation events are removed', n = 0, 'rows=' || n);
end $$;

\echo '--- deleted account is unreachable afterwards ---'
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
        'DELETION', 'deleted K is absent from discovery',
        not (v_ids @> array[harness.uid_k()]),
        'contains_k=' || (v_ids @> array[harness.uid_k()])::text
    );

    begin
        perform public.submit_report(harness.uid_k(), 'spam', 'deleted target');
        perform harness.record('DELETION', 'deleted K cannot be reported', false, 'accepted');
    exception when others then
        perform harness.record(
            'DELETION', 'deleted K cannot be reported',
            sqlerrm = 'Profile unavailable', sqlerrm
        );
    end;
end $$;
reset role;

\echo 'account deletion suite complete'
