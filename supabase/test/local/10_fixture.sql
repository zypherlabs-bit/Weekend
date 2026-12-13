-- ============================================================
-- Real-schema fixture for the local Supabase-compatible harness
-- ============================================================
-- Seeds independent identities and the state needed by the
-- SEC-01 / F-022 / RLS / safety / deletion / expired-ban suites.
-- Runs as the database owner (postgres) on a disposable database.
--
-- All identifiers are fixed so assertions can reference them.
-- ============================================================

\set ON_ERROR_STOP on

-- ------------------------------------------------------------
-- 0. Result collector
-- ------------------------------------------------------------
drop schema if exists harness cascade;
create schema harness;

create table harness.results (
    id bigserial primary key,
    section text not null,
    name text not null,
    ok boolean not null,
    detail text,
    recorded_at timestamptz not null default now()
);

create or replace function harness.record(
    p_section text,
    p_name text,
    p_ok boolean,
    p_detail text default null
)
returns void
language sql
security definer
set search_path = harness, pg_temp
as $$
    insert into harness.results (section, name, ok, detail)
    values (p_section, p_name, p_ok, p_detail);
$$;

-- Stable identities used by every suite.
create or replace function harness.uid_a() returns uuid language sql immutable as $$ select '11111111-1111-1111-1111-111111111111'::uuid $$;
create or replace function harness.uid_b() returns uuid language sql immutable as $$ select '22222222-2222-2222-2222-222222222222'::uuid $$;
create or replace function harness.uid_c() returns uuid language sql immutable as $$ select '33333333-3333-3333-3333-333333333333'::uuid $$;
create or replace function harness.uid_d() returns uuid language sql immutable as $$ select '44444444-4444-4444-4444-444444444444'::uuid $$;
create or replace function harness.uid_e() returns uuid language sql immutable as $$ select '55555555-5555-5555-5555-555555555555'::uuid $$;
create or replace function harness.uid_f() returns uuid language sql immutable as $$ select '66666666-6666-6666-6666-666666666666'::uuid $$;
create or replace function harness.uid_g() returns uuid language sql immutable as $$ select '77777777-7777-7777-7777-777777777777'::uuid $$;
create or replace function harness.uid_r() returns uuid language sql immutable as $$ select '88888888-8888-8888-8888-888888888888'::uuid $$;
create or replace function harness.uid_j() returns uuid language sql immutable as $$ select '99999999-9999-9999-9999-999999999999'::uuid $$;
create or replace function harness.uid_h() returns uuid language sql immutable as $$ select 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid $$;
create or replace function harness.uid_i() returns uuid language sql immutable as $$ select 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'::uuid $$;
create or replace function harness.uid_k() returns uuid language sql immutable as $$ select 'cccccccc-cccc-cccc-cccc-cccccccccccc'::uuid $$;

-- Set the request JWT subject. The caller must already be `authenticated`.
create or replace function harness.act(p_user uuid)
returns void
language sql
as $$
    select set_config('request.jwt.claim.sub', p_user::text, false);
    select set_config('request.jwt.claim.role', 'authenticated', false);
$$;

grant usage on schema harness to anon, authenticated, service_role;
revoke all on harness.results from anon, authenticated, service_role;
grant execute on function harness.record(text, text, boolean, text) to anon, authenticated, service_role;
grant execute on function harness.act(uuid) to anon, authenticated, service_role;

-- ------------------------------------------------------------
-- 1. Auth users (the trigger creates profiles/settings/preferences)
-- ------------------------------------------------------------
insert into auth.users (id, email, email_confirmed_at, raw_user_meta_data, banned_until, deleted_at)
values
    (harness.uid_a(), 'a@weekend.test', now(),
     '{"full_name":"Account A","date_of_birth":"1995-01-01","gender":"Woman","relationship_intent":"Dating"}'::jsonb,
     null, null),
    (harness.uid_b(), 'b@weekend.test', now(),
     '{"full_name":"Account B","date_of_birth":"1994-02-02","gender":"Man","relationship_intent":"Dating"}'::jsonb,
     null, null),
    (harness.uid_c(), 'c@weekend.test', now(),
     '{"full_name":"Account C","date_of_birth":"1993-03-03","gender":"Man","relationship_intent":"Long-term relationship"}'::jsonb,
     null, null),
    (harness.uid_d(), 'd@weekend.test', now(),
     '{"full_name":"Deleted D","date_of_birth":"1992-04-04","gender":"Man","relationship_intent":"Dating"}'::jsonb,
     null, now()),
    (harness.uid_e(), 'e@weekend.test', now(),
     '{"full_name":"Banned E","date_of_birth":"1991-05-05","gender":"Woman","relationship_intent":"Dating"}'::jsonb,
     now() + interval '7 days', null),
    (harness.uid_f(), 'f@weekend.test', now(),
     '{"full_name":"Inactive F","date_of_birth":"1990-06-06","gender":"Man","relationship_intent":"Dating"}'::jsonb,
     null, null),
    (harness.uid_g(), 'g@weekend.test', now(),
     '{"full_name":"Expired G","date_of_birth":"1989-07-07","gender":"Woman","relationship_intent":"Dating"}'::jsonb,
     now() - interval '1 day', null),
    (harness.uid_r(), 'r@weekend.test', now(),
     '{"full_name":"Reporter R","date_of_birth":"1988-08-08","gender":"Man","relationship_intent":"Dating"}'::jsonb,
     null, null),
    (harness.uid_j(), 'j@weekend.test', now(),
     '{"full_name":"Viewer J","date_of_birth":"1987-09-09","gender":"Woman","relationship_intent":"Dating"}'::jsonb,
     null, null),
    (harness.uid_h(), 'h@weekend.test', now(),
     '{"full_name":"Rate H","date_of_birth":"1986-10-10","gender":"Man","relationship_intent":"Dating"}'::jsonb,
     null, null),
    (harness.uid_i(), 'i@weekend.test', now(),
     '{"full_name":"Deletion I","date_of_birth":"1985-11-11","gender":"Woman","relationship_intent":"Dating"}'::jsonb,
     null, null),
    (harness.uid_k(), 'k@weekend.test', now(),
     '{"full_name":"Account K","date_of_birth":"1984-12-12","gender":"Man","relationship_intent":"Dating"}'::jsonb,
     null, null);

-- ------------------------------------------------------------
-- 2. Profiles
-- ------------------------------------------------------------
update public.profiles set
    city = 'Bengaluru', locality = 'Indiranagar', country = 'India',
    latitude = 12.9716, longitude = 77.5946,
    is_active = true, last_active_at = now()
where id in (harness.uid_a(), harness.uid_b(), harness.uid_c(),
             harness.uid_e(), harness.uid_g(), harness.uid_r(),
             harness.uid_j(), harness.uid_h(), harness.uid_i(),
             harness.uid_k());

update public.profiles set
    city = 'Bengaluru', latitude = 12.9720, longitude = 77.5950
where id = harness.uid_b();

update public.profiles set
    city = 'Mumbai', latitude = 19.0760, longitude = 72.8777
where id = harness.uid_c();

update public.profiles set
    is_active = false, last_active_at = now() - interval '180 days'
where id = harness.uid_f();

-- Deleted accounts are flagged in both the profile and auth record.
update public.profiles set
    deleted_at = now(), is_active = false
where id = harness.uid_d();

-- ------------------------------------------------------------
-- 3. Approved photos (minimum_profile_photos() = 4 activates discovery)
-- ------------------------------------------------------------
insert into public.profile_photos (user_id, photo_url, storage_path, is_primary, sort_order)
select u.id,
       'https://example.test/' || u.id::text || '/' || g || '.jpg',
       u.id::text || '/' || g || '.jpg',
       g = 1,
       g
from (
    values (harness.uid_a()), (harness.uid_b()), (harness.uid_c()),
           (harness.uid_e()), (harness.uid_g()), (harness.uid_j()),
           (harness.uid_r()), (harness.uid_h()), (harness.uid_i()),
           (harness.uid_k())
) as u(id)
cross join generate_series(1, 4) as g;

-- One pending photo for A and B so visibility can be tested.
insert into public.profile_photos (id, user_id, photo_url, storage_path, is_primary, sort_order)
values
    ('e0000000-0000-4000-8000-000000000001', harness.uid_a(),
     'https://example.test/a/pending.jpg', harness.uid_a()::text || '/pending.jpg', false, 5),
    ('e0000000-0000-4000-8000-000000000002', harness.uid_b(),
     'https://example.test/b/pending.jpg', harness.uid_b()::text || '/pending.jpg', false, 5);

-- The insert trigger auto-approves; the trusted backend can mark pending.
update public.profile_photos
   set moderation_status = 'pending'
 where id in ('e0000000-0000-4000-8000-000000000001',
              'e0000000-0000-4000-8000-000000000002');

-- ------------------------------------------------------------
-- 4. Interests
-- ------------------------------------------------------------
insert into public.interests (name, category) values
    ('Coffee', 'Lifestyle'),
    ('Hiking', 'Sports'),
    ('Live Music', 'Arts')
on conflict (name) do nothing;

insert into public.user_interests (user_id, interest_id)
select u.id, i.id
from (
    values (harness.uid_a()), (harness.uid_b()), (harness.uid_c()),
           (harness.uid_g()), (harness.uid_j()), (harness.uid_r())
) as u(id)
cross join public.interests i
where i.name in ('Coffee', 'Hiking')
on conflict (user_id, interest_id) do nothing;

-- ------------------------------------------------------------
-- 5. A mutually-liked match (trigger creates the conversation/members)
-- ------------------------------------------------------------
insert into public.likes (liker_id, liked_id) values
    (harness.uid_a(), harness.uid_b()),
    (harness.uid_b(), harness.uid_a())
on conflict (liker_id, liked_id) do nothing;

-- A one-way like used to prove that unrelated users cannot read it.
insert into public.likes (liker_id, liked_id) values
    (harness.uid_a(), harness.uid_k())
on conflict (liker_id, liked_id) do nothing;

-- First message: A is the woman initiator and therefore allowed to open.
insert into public.messages (conversation_id, sender_id, text)
select c.id, harness.uid_a(), 'Hello from A'
from public.conversations c
join public.matches m on m.id = c.match_id
where (m.user_a_id, m.user_b_id) in (
    (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
);

-- A second match used by the unmatch test (C <-> K).
insert into public.likes (liker_id, liked_id) values
    (harness.uid_c(), harness.uid_k()),
    (harness.uid_k(), harness.uid_c())
on conflict (liker_id, liked_id) do nothing;

-- ------------------------------------------------------------
-- 6. Plans
-- ------------------------------------------------------------
insert into public.plans (id, creator_id, title, category, venue, time, description, privacy_level)
values
    ('a0000000-0000-4000-8000-000000000001', harness.uid_a(),
     'Private plan A', 'Coffee', 'Indiranagar', 'Saturday 5pm', 'private', 'private'),
    ('b0000000-0000-4000-8000-000000000001', harness.uid_b(),
     'Public plan B', 'Hiking', 'Nandi Hills', 'Sunday 6am', 'public', 'public');

-- C is a participant in A's private plan (seeded by the backend).
insert into public.plan_participants (plan_id, user_id)
values ('a0000000-0000-4000-8000-000000000001', harness.uid_c());

-- ------------------------------------------------------------
-- 7. Notifications, device tokens, referral, verification request
-- ------------------------------------------------------------
insert into public.notifications (id, user_id, type, title, body, data)
values
    ('c0000000-0000-4000-8000-000000000001', harness.uid_a(),
     'new_message', 'New message', 'Account B sent a message', '{}'::jsonb),
    ('c0000000-0000-4000-8000-000000000002', harness.uid_b(),
     'new_like', 'New like', 'Someone liked you', '{}'::jsonb);

insert into public.device_tokens (id, user_id, device_id, token, platform)
values
    ('d0000000-0000-4000-8000-000000000001', harness.uid_a(),
     'device-a', 'token-a', 'android'),
    ('d0000000-0000-4000-8000-000000000002', harness.uid_b(),
     'device-b', 'token-b', 'android');

insert into public.referrals (id, referrer_id, referee_id, referral_code, status)
values ('f0000000-0000-4000-8000-000000000001', harness.uid_a(), harness.uid_i(),
        'WKND-REFERRAL', 'pending');

insert into public.verification_requests (id, user_id, status)
values ('f0000000-0000-4000-8000-000000000002', harness.uid_i(), 'pending');

-- ------------------------------------------------------------
-- 8. Harness invariants
-- ------------------------------------------------------------
do $$
declare
    v_count integer;
begin
    select count(*) into v_count from public.profiles;
    if v_count <> 12 then
        raise exception 'fixture: expected 12 profiles, found %', v_count;
    end if;

    select count(*) into v_count
    from public.profiles
    where id in (harness.uid_a(), harness.uid_b(), harness.uid_c(),
                 harness.uid_e(), harness.uid_g(), harness.uid_j(),
                 harness.uid_r(), harness.uid_h(), harness.uid_i(),
                 harness.uid_k())
      and dating_profile_activated;
    if v_count <> 10 then
        raise exception 'fixture: expected 10 activated profiles, found %', v_count;
    end if;

    select count(*) into v_count from public.matches;
    if v_count < 2 then
        raise exception 'fixture: expected at least 2 matches, found %', v_count;
    end if;

    select count(*) into v_count
    from public.conversations c
    join public.matches m on m.id = c.match_id
    where (m.user_a_id, m.user_b_id) in (
        (least(harness.uid_a(), harness.uid_b()), greatest(harness.uid_a(), harness.uid_b()))
    );
    if v_count <> 1 then
        raise exception 'fixture: expected one A-B conversation, found %', v_count;
    end if;
end $$;

\echo 'fixture: 12 identities, 10 activated profiles, A-B match/conversation/message, plans and safety data ready'
