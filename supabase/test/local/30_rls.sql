-- ============================================================
-- Real-schema RLS / authorization matrix
-- Run AFTER 039/040/041 have been applied.
-- ============================================================

\set ON_ERROR_STOP on

\echo '--- RLS: profiles ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
begin
    select count(*) into n from public.profiles where id = harness.uid_b();
    perform harness.record('RLS', 'authenticated can read another profile', n = 1, 'rows=' || n);

    update public.profiles set city = 'Mumbai' where id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'cross-account profile update affects 0 rows', n = 0, 'rows=' || n);

    update public.profiles set city = 'Bengaluru' where id = harness.uid_a();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'owner profile update affects 1 row', n = 1, 'rows=' || n);
end $$;
reset role;

set role anon;
do $$
begin
    begin
        perform 1 from public.profiles limit 1;
        perform harness.record('RLS', 'anon cannot read profiles', false, 'read');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'anon cannot read profiles', true, 'permission denied');
    end;
end $$;
reset role;

\echo '--- RLS: likes and passes ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
begin
    select count(*) into n from public.likes
    where liker_id = harness.uid_a() or liked_id = harness.uid_a();
    perform harness.record('RLS', 'A reads likes sent or received', n = 3, 'rows=' || n);

    insert into public.passes (user_id, target_id) values (harness.uid_a(), harness.uid_c())
    on conflict (user_id, target_id) do nothing;
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A can create own pass', n = 1, 'rows=' || n);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_b());
do $$
declare
    n integer;
begin
    select count(*) into n from public.likes
    where liker_id = harness.uid_a() and liked_id = harness.uid_k();
    perform harness.record('RLS', 'B cannot read A-K private like', n = 0, 'rows=' || n);

    delete from public.passes where user_id = harness.uid_a() and target_id = harness.uid_c();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'B cannot delete A pass', n = 0, 'rows=' || n);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
begin
    delete from public.passes where user_id = harness.uid_a() and target_id = harness.uid_c();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A can delete own pass', n = 1, 'rows=' || n);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_c());
do $$
declare
    n integer;
begin
    select count(*) into n from public.likes
    where liker_id = harness.uid_a() or liked_id = harness.uid_a();
    perform harness.record('RLS', 'C cannot read A likes', n = 0, 'rows=' || n);

    begin
        insert into public.likes (liker_id, liked_id)
        values (harness.uid_a(), harness.uid_c());
        perform harness.record('RLS', 'C cannot forge a like from A', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'C cannot forge a like from A', true, 'RLS denied');
    end;

    -- 046: direct likes INSERT is revoked; likes go through record_like.
    begin
        insert into public.likes (liker_id, liked_id)
        values (harness.uid_c(), harness.uid_b());
        perform harness.record('RLS', 'C cannot insert a like directly (046 RPC-only)', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'C cannot insert a like directly (046 RPC-only)', true, 'permission denied');
    end;

    perform public.record_like(harness.uid_b());
    select count(*) into n from public.likes
    where liker_id = harness.uid_c() and liked_id = harness.uid_b();
    perform harness.record('RLS', 'C can create own like via record_like RPC', n = 1, 'rows=' || n);

    delete from public.likes where liker_id = harness.uid_a() and liked_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'C cannot delete A like', n = 0, 'rows=' || n);

    delete from public.likes where liker_id = harness.uid_c() and liked_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'C can delete own like', n = 1, 'rows=' || n);
end $$;
reset role;

\echo '--- RLS: matches and conversations ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
begin
    select count(*) into n from public.matches m
    where (m.user_a_id, m.user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    );
    perform harness.record('RLS', 'A reads own match', n = 1, 'rows=' || n);

    select count(*) into n from public.conversations c
    join public.matches m on m.id = c.match_id
    where (m.user_a_id, m.user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    );
    perform harness.record('RLS', 'A reads own conversation', n = 1, 'rows=' || n);

    select count(*) into n from public.conversation_members;
    perform harness.record('RLS', 'A sees own conversation membership only', n = 1, 'rows=' || n);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_c());
do $$
declare
    n integer;
begin
    select count(*) into n from public.matches m
    where (m.user_a_id, m.user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    );
    perform harness.record('RLS', 'C cannot read A-B match', n = 0, 'rows=' || n);

    select count(*) into n from public.conversations c
    join public.matches m on m.id = c.match_id
    where (m.user_a_id, m.user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    );
    perform harness.record('RLS', 'C cannot read A-B conversation', n = 0, 'rows=' || n);

    select count(*) into n from public.conversation_members;
    perform harness.record('RLS', 'C sees no membership in A-B conversation', n = 1, 'rows=' || n);

    begin
        insert into public.matches (user_a_id, user_b_id)
        values (least(harness.uid_a(), harness.uid_h()), greatest(harness.uid_a(), harness.uid_h()));
        perform harness.record('RLS', 'C cannot forge an unrelated match', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'C cannot forge an unrelated match', true, 'RLS denied');
    end;

    update public.matches set rematch_count = 99
    where (user_a_id, user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    );
    get diagnostics n = row_count;
    perform harness.record('RLS', 'C cannot update A-B match', n = 0, 'rows=' || n);

    delete from public.matches
    where (user_a_id, user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    );
    get diagnostics n = row_count;
    perform harness.record('RLS', 'C cannot delete A-B match', n = 0, 'rows=' || n);
end $$;
reset role;

\echo '--- RLS: messages ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
    v_conv uuid;
begin
    select c.id into v_conv
    from public.conversations c
    join public.matches m on m.id = c.match_id
    where (m.user_a_id, m.user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    )
    limit 1;

    select count(*) into n from public.messages where conversation_id = v_conv;
    perform harness.record('RLS', 'A reads messages in own conversation', n >= 1, 'rows=' || n);

    insert into public.messages (conversation_id, sender_id, text)
    values (v_conv, harness.uid_a(), 'RLS delete me');
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A can send a message to own conversation', n = 1, 'rows=' || n);

    begin
        insert into public.messages (conversation_id, sender_id, text)
        values (v_conv, harness.uid_b(), 'forged sender');
        perform harness.record('RLS', 'A cannot forge sender B', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'A cannot forge sender B', true, 'RLS denied');
    end;

    update public.conversation_members set last_read_at = now()
    where conversation_id = v_conv and user_id = harness.uid_a();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A can update own membership', n = 1, 'rows=' || n);

    update public.conversation_members set last_read_at = now()
    where conversation_id = v_conv and user_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A cannot update B membership', n = 0, 'rows=' || n);

    -- 046: delivered message text is immutable for clients (grant revoked
    -- except is_read, plus the content-protection trigger).
    begin
        update public.messages set text = 'edited by A'
        where conversation_id = v_conv and sender_id = harness.uid_a()
          and text = 'RLS delete me';
        get diagnostics n = row_count;
        perform harness.record('RLS', '046: A cannot edit own delivered message text', false, 'updated rows=' || n);
    exception when insufficient_privilege then
        perform harness.record('RLS', '046: A cannot edit own delivered message text', true, 'permission denied');
    end;
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_b());
do $$
declare
    n integer;
    v_conv uuid;
begin
    select c.id into v_conv
    from public.conversations c
    join public.matches m on m.id = c.match_id
    where (m.user_a_id, m.user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    )
    limit 1;

    begin
        update public.messages set text = 'edited by B'
        where conversation_id = v_conv and sender_id = harness.uid_a();
        get diagnostics n = row_count;
        perform harness.record('RLS', 'B cannot update A message', n = 0, 'rows=' || n);
    exception when insufficient_privilege then
        perform harness.record('RLS', 'B cannot update A message', true, 'permission denied');
    end;

    delete from public.messages
    where conversation_id = v_conv and sender_id = harness.uid_a();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'B cannot delete A message', n = 0, 'rows=' || n);

    begin
        insert into public.messages (conversation_id, sender_id, text)
        values (v_conv, harness.uid_a(), 'forged A');
        perform harness.record('RLS', 'B cannot forge sender A', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'B cannot forge sender A', true, 'RLS denied');
    end;
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
    v_conv uuid;
begin
    select c.id into v_conv
    from public.conversations c
    join public.matches m on m.id = c.match_id
    where (m.user_a_id, m.user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    )
    limit 1;

    delete from public.messages
    where conversation_id = v_conv and sender_id = harness.uid_a() and text = 'RLS delete me';
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A can delete own message', n = 1, 'rows=' || n);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_c());
do $$
declare
    n integer;
    v_conv uuid;
begin
    select c.id into v_conv
    from public.conversations c
    join public.matches m on m.id = c.match_id
    where (m.user_a_id, m.user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    )
    limit 1;

    select count(*) into n from public.messages where conversation_id = v_conv;
    perform harness.record('RLS', 'C reads no messages in A-B conversation', n = 0, 'rows=' || n);

    begin
        insert into public.messages (conversation_id, sender_id, text)
        values (v_conv, harness.uid_c(), 'outsider');
        perform harness.record('RLS', 'C cannot insert into A-B conversation', false, 'inserted');
    exception when insufficient_privilege or raise_exception then
        perform harness.record('RLS', 'C cannot insert into A-B conversation', true, sqlerrm);
    end;
end $$;
reset role;

set role anon;
do $$
declare
    n integer;
begin
    begin
        select count(*) into n from public.messages;
        perform harness.record('RLS', 'anon reads no messages', n = 0, 'rows=' || n);
    exception when insufficient_privilege then
        perform harness.record('RLS', 'anon reads no messages', true, 'permission denied');
    end;
end $$;
reset role;

\echo '--- RLS: photos ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
begin
    select count(*) into n from public.profile_photos
    where user_id = harness.uid_b() and moderation_status = 'approved';
    perform harness.record('RLS', 'A reads B approved photos', n = 4, 'rows=' || n);

    select count(*) into n from public.profile_photos
    where user_id = harness.uid_b() and moderation_status = 'pending';
    perform harness.record('RLS', 'A cannot read B pending photo', n = 0, 'rows=' || n);

    select count(*) into n from public.profile_photos
    where user_id = harness.uid_a() and moderation_status = 'pending';
    perform harness.record('RLS', 'A reads own pending photo', n = 1, 'rows=' || n);

    update public.profile_photos set photo_url = 'https://example.test/hacked.jpg'
    where user_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A cannot update B photos', n = 0, 'rows=' || n);

    delete from public.profile_photos where user_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A cannot delete B photos', n = 0, 'rows=' || n);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_c());
do $$
begin
    begin
        insert into public.profile_photos (user_id, photo_url, storage_path)
        values (harness.uid_a(), 'https://example.test/forged.jpg', 'forged.jpg');
        perform harness.record('RLS', 'C cannot upload a photo for A', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'C cannot upload a photo for A', true, 'RLS denied');
    end;
end $$;
reset role;

set role anon;
do $$
declare
    n integer;
begin
    begin
        select count(*) into n from public.profile_photos;
        perform harness.record('RLS', 'anon reads no photos', n = 0, 'rows=' || n);
    exception when insufficient_privilege then
        perform harness.record('RLS', 'anon reads no photos', true, 'permission denied');
    end;
end $$;
reset role;

\echo '--- RLS: plans ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
begin
    select count(*) into n from public.plans where id = 'a0000000-0000-4000-8000-000000000001';
    perform harness.record('RLS', 'A reads own private plan', n = 1, 'rows=' || n);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_b());
do $$
declare
    n integer;
begin
    select count(*) into n from public.plans where id = 'a0000000-0000-4000-8000-000000000001';
    perform harness.record('RLS', 'B cannot read A private plan', n = 0, 'rows=' || n);

    select count(*) into n from public.plans where id = 'b0000000-0000-4000-8000-000000000001';
    perform harness.record('RLS', 'B reads B public plan', n = 1, 'rows=' || n);

    update public.plans set title = 'hacked' where id = 'a0000000-0000-4000-8000-000000000001';
    get diagnostics n = row_count;
    perform harness.record('RLS', 'B cannot update A plan', n = 0, 'rows=' || n);

    delete from public.plans where id = 'a0000000-0000-4000-8000-000000000001';
    get diagnostics n = row_count;
    perform harness.record('RLS', 'B cannot delete A plan', n = 0, 'rows=' || n);

    begin
        insert into public.plans (creator_id, title, category, venue, time, privacy_level)
        values (harness.uid_a(), 'forged', 'Coffee', 'x', 'y', 'public');
        perform harness.record('RLS', 'B cannot create a plan as A', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'B cannot create a plan as A', true, 'RLS denied');
    end;

    begin
        insert into public.plan_participants (plan_id, user_id)
        values ('a0000000-0000-4000-8000-000000000001', harness.uid_b());
        perform harness.record('RLS', 'B cannot join A private plan', false, 'joined');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'B cannot join A private plan', true, 'RLS denied');
    end;
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_c());
do $$
declare
    n integer;
begin
    select count(*) into n from public.plans where id = 'a0000000-0000-4000-8000-000000000001';
    perform harness.record('RLS', 'C reads A private plan as participant', n = 1, 'rows=' || n);

    delete from public.plan_participants
    where plan_id = 'a0000000-0000-4000-8000-000000000001' and user_id = harness.uid_c();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'C can leave A private plan', n = 1, 'rows=' || n);

    begin
        insert into public.plan_participants (plan_id, user_id)
        values ('a0000000-0000-4000-8000-000000000001', harness.uid_a());
        perform harness.record('RLS', 'C cannot add another user to a plan', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'C cannot add another user to a plan', true, 'RLS denied');
    end;
end $$;
reset role;

-- restore C as a participant for the post-test fixture state
insert into public.plan_participants (plan_id, user_id)
values ('a0000000-0000-4000-8000-000000000001', harness.uid_c())
on conflict do nothing;

\echo '--- RLS: settings, notifications, device tokens ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
begin
    select count(*) into n from public.user_settings where user_id = harness.uid_a();
    perform harness.record('RLS', 'A reads own settings', n = 1, 'rows=' || n);

    update public.user_settings set language = 'en' where user_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A cannot update B settings', n = 0, 'rows=' || n);

    select count(*) into n from public.notifications where user_id = harness.uid_a();
    perform harness.record('RLS', 'A reads own notifications', n >= 1, 'rows=' || n);

    update public.notifications set is_read = true where user_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A cannot mark B notifications read', n = 0, 'rows=' || n);

    select count(*) into n from public.device_tokens where user_id = harness.uid_b();
    perform harness.record('RLS', 'A reads no B device tokens', n = 0, 'rows=' || n);

    update public.device_tokens set token = 'hacked' where user_id = harness.uid_b();
    get diagnostics n = row_count;
    perform harness.record('RLS', 'A cannot update B device token', n = 0, 'rows=' || n);

    begin
        insert into public.device_tokens (user_id, device_id, token, platform)
        values (harness.uid_b(), 'forged', 'forged', 'android');
        perform harness.record('RLS', 'A cannot insert a device token for B', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'A cannot insert a device token for B', true, 'RLS denied');
    end;
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_b());
do $$
declare
    n integer;
begin
    select count(*) into n from public.user_settings where user_id = harness.uid_a();
    perform harness.record('RLS', 'B reads no A settings', n = 0, 'rows=' || n);

    select count(*) into n from public.notifications where user_id = harness.uid_a();
    perform harness.record('RLS', 'B reads no A notifications', n = 0, 'rows=' || n);
end $$;
reset role;

\echo '--- RLS: interests ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
begin
    select count(*) into n from public.user_interests where user_id = harness.uid_a();
    perform harness.record('RLS', 'A reads own interests', n = 2, 'rows=' || n);

    select count(*) into n from public.interests;
    perform harness.record('RLS', 'authenticated reads the interest catalog', n >= 3, 'rows=' || n);

    select count(*) into n from public.interests
    where name in ('Coffee', 'Hiking', 'Live Music');
    perform harness.record('RLS', 'fixture interests are present', n = 3, 'rows=' || n);

    begin
        insert into public.user_interests (user_id, interest_id)
        select harness.uid_b(), id from public.interests limit 1;
        perform harness.record('RLS', 'A cannot add an interest for B', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'A cannot add an interest for B', true, 'RLS denied');
    end;
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_b());
do $$
declare
    n integer;
begin
    select count(*) into n from public.user_interests where user_id = harness.uid_a();
    perform harness.record('RLS', 'B reads no A interests', n = 0, 'rows=' || n);
end $$;
reset role;

set role anon;
do $$
begin
    begin
        perform 1 from public.interests limit 1;
        perform harness.record('RLS', 'anon cannot read interests', false, 'read');
    exception when insufficient_privilege then
        perform harness.record('RLS', 'anon cannot read interests', true, 'permission denied');
    end;
end $$;
reset role;

\echo '--- RLS: 046 master remediation ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
    v_conv uuid;
    v_fields jsonb;
begin
    -- F7: exact birthdate / referral code are not directly selectable.
    begin
        perform 1 from public.profiles where date_of_birth is not null limit 1;
        perform harness.record('RLS', '046: authenticated cannot SELECT date_of_birth directly', false, 'selected');
    exception when insufficient_privilege then
        perform harness.record('RLS', '046: authenticated cannot SELECT date_of_birth directly', true, 'permission denied');
    end;

    begin
        perform 1 from public.profiles where referral_code is not null limit 1;
        perform harness.record('RLS', '046: authenticated cannot SELECT referral_code directly', false, 'selected');
    exception when insufficient_privilege then
        perform harness.record('RLS', '046: authenticated cannot SELECT referral_code directly', true, 'permission denied');
    end;

    -- Own sensitive fields remain available self-scoped.
    v_fields := public.get_my_profile_fields();
    perform harness.record('RLS', '046: get_my_profile_fields returns own fields',
        v_fields ? 'date_of_birth' and v_fields ? 'referral_code', v_fields::text);

    -- F7 policy: inactive F is not readable by A; active B still is.
    select count(*) into n from public.profiles where id = harness.uid_f();
    perform harness.record('RLS', '046: A cannot read inactive F profile row', n = 0, 'rows=' || n);

    -- F5: reports/referrals direct inserts are revoked (RPC-only paths).
    begin
        insert into public.reports (reporter_id, reported_id, report_type)
        values (harness.uid_a(), harness.uid_b(), 'spam');
        perform harness.record('RLS', '046: direct reports INSERT is revoked', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', '046: direct reports INSERT is revoked', true, 'permission denied');
    end;

    begin
        insert into public.referrals (referrer_id, referee_id, referral_code, status)
        values (harness.uid_a(), harness.uid_b(), 'WKND-TEST046', 'pending');
        perform harness.record('RLS', '046: direct referrals INSERT is revoked', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record('RLS', '046: direct referrals INSERT is revoked', true, 'permission denied');
    end;

    -- F5e: delivered message text is immutable for clients.
    select c.id into v_conv
    from public.conversations c
    join public.matches m on m.id = c.match_id
    where (m.user_a_id, m.user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    ) limit 1;

    begin
        update public.messages set text = 'rewritten' where conversation_id = v_conv and sender_id = harness.uid_a();
        get diagnostics n = row_count;
        perform harness.record('RLS', '046: sender cannot rewrite delivered message text', false, 'updated rows=' || n);
    exception when insufficient_privilege then
        perform harness.record('RLS', '046: sender cannot rewrite delivered message text', true, 'permission denied');
    end;

    -- F13: notification content is server-assigned; is_read would be fine.
    begin
        update public.notifications set title = 'forged safety alert' where user_id = harness.uid_a();
        get diagnostics n = row_count;
        perform harness.record('RLS', '046: owner cannot rewrite notification content', false, 'updated rows=' || n);
    exception when insufficient_privilege then
        perform harness.record('RLS', '046: owner cannot rewrite notification content', true, 'denied');
    end;

    -- F13: owners can delete their own device tokens (sign-out revocation).
    delete from public.device_tokens where user_id = harness.uid_a();
    get diagnostics n = row_count;
    perform harness.record('RLS', '046: owner can delete own device tokens', n >= 1, 'rows=' || n);
end $$;
reset role;

-- F6: a banned caller cannot create likes even through the RPC.
set role authenticated;
select harness.act(harness.uid_e());
do $$
begin
    begin
        perform public.record_like(harness.uid_a());
        perform harness.record('RLS', '046: banned caller like is rejected', false, 'accepted');
    exception when others then
        perform harness.record('RLS', '046: banned caller like is rejected',
            sqlerrm = 'Account unavailable', sqlerrm);
    end;
end $$;
reset role;

\echo 'RLS matrix complete'
