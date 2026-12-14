-- ============================================================
-- V-05 (profiles INSERT) and V-06 (approved-photo read scope)
-- Run AFTER migration 045.
-- ============================================================
-- Every check is recorded in harness.results under 'V-05/V-06'.
-- Test-owned identities (dddd.../eeee...) are created and cleaned up in the
-- disposable local database only; no fixture or application row is deleted.
-- ============================================================

\set ON_ERROR_STOP on

\echo '--- V-05: effective privilege assertions ---'
do $$
declare
    v_protected text[] := array[
        'is_active', 'deleted_at', 'dating_profile_activated',
        'verification_status', 'is_photo_verified', 'trust_score',
        'profile_completion', 'has_minimum_photos', 'referral_code',
        'created_at', 'updated_at'
    ];
    v_col text;
begin
    perform harness.record(
        'V-05/V-06', 'authenticated has no table-level INSERT on profiles',
        not has_table_privilege('authenticated', 'public.profiles', 'INSERT'),
        'has_table_privilege=' || has_table_privilege('authenticated', 'public.profiles', 'INSERT')::text
    );
    perform harness.record(
        'V-05/V-06', 'anon has no table-level INSERT on profiles',
        not has_table_privilege('anon', 'public.profiles', 'INSERT'),
        'has_table_privilege=' || has_table_privilege('anon', 'public.profiles', 'INSERT')::text
    );
    foreach v_col in array v_protected loop
        perform harness.record(
            'V-05/V-06', 'authenticated cannot INSERT protected column ' || v_col,
            not has_column_privilege('authenticated', 'public.profiles', v_col, 'INSERT'),
            'has_column_privilege=' || has_column_privilege('authenticated', 'public.profiles', v_col, 'INSERT')::text
        );
    end loop;
    perform harness.record(
        'V-05/V-06', 'orphan-recovery columns remain insertable',
        has_column_privilege('authenticated', 'public.profiles', 'id', 'INSERT')
            and has_column_privilege('authenticated', 'public.profiles', 'display_name', 'INSERT')
            and has_column_privilege('authenticated', 'public.profiles', 'prompts', 'INSERT'),
        'id/display_name/prompts'
    );
    perform harness.record(
        'V-05/V-06', 'service_role keeps table-level INSERT',
        has_table_privilege('service_role', 'public.profiles', 'INSERT'),
        'has_table_privilege=' || has_table_privilege('service_role', 'public.profiles', 'INSERT')::text
    );
    perform harness.record(
        'V-05/V-06', 'anon cannot execute can_view_profile_media',
        not has_function_privilege('anon', 'public.can_view_profile_media(uuid)', 'EXECUTE'),
        'has_function_privilege=' || has_function_privilege('anon', 'public.can_view_profile_media(uuid)', 'EXECUTE')::text
    );
end $$;

\echo '--- V-05: authenticated INSERT attempts ---'
-- Two disposable identities with no profile row (the auth trigger creates one,
-- so it is removed first). Only these test-owned rows are touched.
insert into auth.users (id, email, email_confirmed_at)
values
    ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'v05-d@weekend.test', now()),
    ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'v05-e@weekend.test', now())
on conflict (id) do nothing;

delete from public.profiles
 where id in ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee');

set role authenticated;
select harness.act('dddddddd-dddd-dddd-dddd-dddddddddddd');
do $$
declare
    v_id uuid;
begin
    -- Backend-owned column: must be denied by the column grant.
    begin
        insert into public.profiles (id, display_name, is_active)
        values ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'Forged', false);
        perform harness.record(
            'V-05/V-06', 'INSERT with is_active is denied', false, 'row inserted');
    exception when insufficient_privilege then
        perform harness.record(
            'V-05/V-06', 'INSERT with is_active is denied', true, 'permission denied');
    end;

    -- Legitimate orphan-recovery payload: must succeed.
    begin
        insert into public.profiles (id, display_name, city, bio)
        values ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'Legit', 'Bengaluru', 'hello')
        returning id into v_id;
        perform harness.record(
            'V-05/V-06', 'orphan-recovery INSERT with editable columns succeeds',
            v_id = 'dddddddd-dddd-dddd-dddd-dddddddddddd'::uuid,
            coalesce(v_id::text, 'null'));
    exception when others then
        perform harness.record(
            'V-05/V-06', 'orphan-recovery INSERT with editable columns succeeds',
            false, sqlerrm);
    end;

    -- Cross-account: a valid payload filed under another user's id.
    begin
        insert into public.profiles (id, display_name)
        values ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'Impersonation');
        perform harness.record(
            'V-05/V-06', 'INSERT for another user is denied by RLS', false, 'row inserted');
    exception when insufficient_privilege then
        perform harness.record(
            'V-05/V-06', 'INSERT for another user is denied by RLS', true, 'row-level security');
    end;
end $$;
reset role;

\echo '--- V-06: storage read scope and path ownership ---'
delete from storage.objects where bucket_id = 'profile-photos';
insert into storage.objects (bucket_id, name, owner)
values
    ('profile-photos', harness.uid_b() || '/1.jpg', harness.uid_b()),
    ('profile-photos', harness.uid_a() || '/pending-object.jpg', harness.uid_a());

set role anon;
do $$
declare
    v_rows integer;
begin
    select count(*) into v_rows from storage.objects where bucket_id = 'profile-photos';
    perform harness.record(
        'V-05/V-06', 'anon reads no profile-photo objects', v_rows = 0, 'rows=' || v_rows);
end $$;
reset role;

set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    v_rows integer;
begin
    select count(*) into v_rows
      from storage.objects where name = harness.uid_b() || '/1.jpg';
    perform harness.record(
        'V-05/V-06', 'A reads B approved photo object', v_rows = 1, 'rows=' || v_rows);

    select count(*) into v_rows
      from storage.objects where name = harness.uid_a() || '/pending-object.jpg';
    perform harness.record(
        'V-05/V-06', 'A reads own pending object', v_rows = 1, 'rows=' || v_rows);

    begin
        insert into storage.objects (bucket_id, name, owner)
        values ('profile-photos', harness.uid_b() || '/evil.jpg', harness.uid_a());
        perform harness.record(
            'V-05/V-06', 'A cannot upload into B folder', false, 'object inserted');
    exception when insufficient_privilege then
        perform harness.record(
            'V-05/V-06', 'A cannot upload into B folder', true, 'policy denied');
    end;

    begin
        insert into storage.objects (bucket_id, name, owner)
        values ('profile-photos',
                harness.uid_a() || '/../' || harness.uid_b() || '/evil2.jpg',
                harness.uid_a());
        perform harness.record(
            'V-05/V-06', 'path traversal segment rejected', false, 'object inserted');
    exception when insufficient_privilege then
        perform harness.record(
            'V-05/V-06', 'path traversal segment rejected', true, 'policy denied');
    end;

    perform harness.record(
        'V-05/V-06', 'can_view_profile_media allows active unblocked owner',
        public.can_view_profile_media(harness.uid_b()), null);
end $$;
reset role;

\echo '--- V-06: state changes revoke visibility ---'
-- Block between B and the disposable test identity D: blocking unwinds matches
-- (enforce_block_unwind), so it must not involve a fixture match pair (A-B).
insert into public.blocks (blocker_id, blocked_id)
values (harness.uid_b(), 'dddddddd-dddd-dddd-dddd-dddddddddddd');
set role authenticated;
select harness.act('dddddddd-dddd-dddd-dddd-dddddddddddd');
do $$
declare
    v_rows integer;
begin
    select count(*) into v_rows
      from storage.objects where name = harness.uid_b() || '/1.jpg';
    perform harness.record(
        'V-05/V-06', 'block hides approved photo object', v_rows = 0, 'rows=' || v_rows);
    perform harness.record(
        'V-05/V-06', 'block makes can_view_profile_media false',
        not public.can_view_profile_media(harness.uid_b()), null);
end $$;
reset role;
delete from public.blocks
 where blocker_id = harness.uid_b()
   and blocked_id = 'dddddddd-dddd-dddd-dddd-dddddddddddd';

update public.profiles set is_active = false where id = harness.uid_b();
set role authenticated;
select harness.act(harness.uid_a());
do $$
begin
    perform harness.record(
        'V-05/V-06', 'inactive owner media is hidden',
        not public.can_view_profile_media(harness.uid_b()), null);
end $$;
reset role;
update public.profiles set is_active = true where id = harness.uid_b();

update public.profiles set deleted_at = now() where id = harness.uid_b();
set role authenticated;
select harness.act(harness.uid_a());
do $$
begin
    perform harness.record(
        'V-05/V-06', 'deleted owner media is hidden',
        not public.can_view_profile_media(harness.uid_b()), null);
end $$;
reset role;
update public.profiles set deleted_at = null where id = harness.uid_b();

update auth.users set banned_until = now() + interval '1 day' where id = harness.uid_b();
set role authenticated;
select harness.act(harness.uid_a());
do $$
begin
    perform harness.record(
        'V-05/V-06', 'banned owner media is hidden',
        not public.can_view_profile_media(harness.uid_b()), null);
end $$;
reset role;
update auth.users set banned_until = null where id = harness.uid_b();

\echo '--- 046: forged storage_path and photo read scope ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    n integer;
begin
    -- F1: a row naming B's object path under A's user_id is rejected by
    -- the path-ownership trigger, so it can never legitimise a read.
    begin
        insert into public.profile_photos (user_id, photo_url, storage_path)
        values (harness.uid_a(), harness.uid_b() || '/1.jpg', harness.uid_b() || '/1.jpg');
        perform harness.record(
            'V-05/V-06', '046: forged storage_path into B folder is rejected', false, 'inserted');
    exception when insufficient_privilege then
        perform harness.record(
            'V-05/V-06', '046: forged storage_path into B folder is rejected', true, 'trigger denied');
    end;

    -- F1: the same path cannot be registered twice.
    begin
        insert into public.profile_photos (user_id, photo_url, storage_path)
        values (harness.uid_a(), harness.uid_a() || '/1.jpg', harness.uid_a() || '/1.jpg');
        perform harness.record(
            'V-05/V-06', '046: duplicate storage_path is rejected', false, 'inserted');
    exception when unique_violation then
        perform harness.record(
            'V-05/V-06', '046: duplicate storage_path is rejected', true, 'unique violation');
    end;

    -- F8: approved photos of a banned owner are not listable, paths included.
    select count(*) into n from public.profile_photos where user_id = harness.uid_e();
    perform harness.record(
        'V-05/V-06', '046: banned owner photo rows are hidden', n = 0, 'rows=' || n);
end $$;
reset role;
