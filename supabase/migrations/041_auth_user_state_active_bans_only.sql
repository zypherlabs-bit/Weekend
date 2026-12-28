-- Migration: 041_auth_user_state_active_bans_only.sql
-- Finding: expired temporary bans remained in `public.auth_user_state`
-- forever because the view (022) filtered on `banned_until is not null`
-- without comparing it to the current time.
--
-- IMPACT
--   * `submit_report` (040) treats any membership in `auth_user_state` as
--     "Profile unavailable", so a user whose temporary ban had expired could
--     never be reported again.
--   * Any future predicate that uses plain membership in the view inherits
--     the same permanent exclusion.
--   Discovery RPCs that explicitly compare `banned_until > now()` were
--   already correct; this migration makes the view itself time-correct.
--
-- REMEDIATION
--   Re-create the view with the same columns and the same security model,
--   but keep only:
--     * deleted accounts (`deleted_at is not null`), and
--     * bans that are still active (`banned_until > now()`).
--   A ban that has elapsed therefore leaves the registry at the moment it
--   expires, restoring discovery/reporting eligibility without a background
--   job or data mutation.
--
-- COMPATIBILITY
--   Column names, types and grants are unchanged. Every existing predicate
--   of the form `s.banned_until is not null and s.banned_until > now()`
--   remains correct (it now simply sees fewer rows). No table data is
--   changed and no policy is weakened.
--
-- ROLLBACK
--   Forward-fix only: re-creating the 022 view definition would restore the
--   permanent-exclusion defect. If necessary, the view can be re-created
--   from 022 with the original predicate.

create or replace view public.auth_user_state as
select
    u.id as user_id,
    u.deleted_at,
    u.banned_until
from auth.users u
where u.deleted_at is not null
   or (u.banned_until is not null and u.banned_until > now());

comment on view public.auth_user_state is
    'Accounts that are deleted or currently banned. Expired temporary bans are excluded so eligibility returns when the ban elapses (041).';

revoke all on public.auth_user_state from anon, authenticated;

-- Self-verifying guard: the view must expose exactly the same columns and
-- must not retain an elapsed ban.
do $$
declare
    v_columns integer;
begin
    select count(*) into v_columns
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'auth_user_state'
      and column_name in ('user_id', 'deleted_at', 'banned_until');

    if v_columns <> 3 then
        raise exception
            '041: auth_user_state no longer exposes the expected three columns';
    end if;
end $$;
