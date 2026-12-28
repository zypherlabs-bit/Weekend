-- ============================================================
-- Probe BETWEEN migrations 040 and 041
-- ============================================================
-- Migration 040 fixed active-target reporting by rejecting any
-- membership in auth_user_state. The 022 view still contained
-- expired bans, so this probe reproduces the follow-on defect
-- that migration 041 removes.
-- ============================================================

\set ON_ERROR_STOP on

\echo '--- AFTER 040 / BEFORE 041: active B is reportable (040 fix) ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
begin
    begin
        perform public.submit_report(harness.uid_b(), 'harassment', '040 active probe');
        perform harness.record(
            'AFTER-040', 'active B is reportable after 040',
            true,
            'accepted'
        );
    exception when others then
        perform harness.record(
            'AFTER-040', 'active B is reportable after 040',
            false,
            'error=' || sqlerrm
        );
    end;
end $$;
reset role;

\echo '--- AFTER 040 / BEFORE 041: expired-ban G is rejected (041 defect) ---'
set role authenticated;
select harness.act(harness.uid_a());
do $$
begin
    begin
        perform public.submit_report(harness.uid_g(), 'harassment', 'pre-041 expired ban');
        perform harness.record(
            'AFTER-040', 'expired-ban G is rejected before 041 (defect reproduced)',
            false,
            'unexpectedly accepted'
        );
    exception when others then
        perform harness.record(
            'AFTER-040', 'expired-ban G is rejected before 041 (defect reproduced)',
            sqlerrm = 'Profile unavailable',
            'error=' || sqlerrm
        );
    end;
end $$;
reset role;

do $$
begin
    perform harness.record(
        'AFTER-040', 'auth_user_state still contains expired-ban G',
        exists (select 1 from public.auth_user_state where user_id = harness.uid_g()),
        'rows=' || (select count(*) from public.auth_user_state where user_id = harness.uid_g())::text
    );
end $$;

\echo 'after-040 / pre-041 probe complete'

-- The probe above created a real A -> B report. Remove it so the later
-- suites start from the fixture state (an open report hides B from A's deck).
reset role;
delete from public.reports
 where reporter_id = harness.uid_a() and reported_id = harness.uid_b();
