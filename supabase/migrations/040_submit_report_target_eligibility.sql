-- Migration: 040_submit_report_target_eligibility.sql
-- Finding: F-022 (Phase J) - submit_report rejected every report against an
-- active user, so reporting was non-functional for the whole product.
--
-- ROOT CAUSE
--   The 026 implementation required the target to exist in
--   public.auth_user_state:
--       if not exists (select 1 from public.auth_user_state s
--                      where s.user_id = p_reported_id) then
--           raise exception 'Profile unavailable';
--       end if;
--   auth_user_state (022) is deliberately the registry of DELETED or BANNED
--   users only. The predicate was inverted: a normal, active target was
--   rejected and only deleted/banned targets were accepted.
--
-- REMEDIATION
--   A target is valid when a live profile row exists AND the account is not
--   in the deleted/banned registry. Everything else in the function -
--   self-report rejection, category allow-list, 20/day rate limit, duplicate
--   absorption, authenticated-only execute grant - is unchanged.
--
-- PRODUCT POLICY (docs/safety-policy.md)
--   Reports are always accepted for a live target, including a target the
--   reporter has blocked: blocking is mutual visibility control, not a
--   reason to suppress a safety report. Deactivated-but-not-deleted rows
--   remain reportable; only deleted/banned targets are unavailable.
--
-- VERIFICATION
--   Re-run SAFETY-02 with two independent accounts after applying to
--   staging, then repeat the on-device report journey.

create or replace function public.submit_report(
    p_reported_id uuid,
    p_report_type text,
    p_description text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_me uuid := auth.uid();
    v_recent integer;
    v_type text;
    v_already_open boolean;
begin
    if v_me is null then
        raise exception 'Not authenticated';
    end if;

    if p_reported_id is null or p_reported_id = v_me then
        raise exception 'Invalid report target';
    end if;

    -- F-022 fix: the target must be a real, live profile. auth_user_state is
    -- the deleted/banned registry, so membership there makes the target
    -- unavailable; it must never be required for a normal report.
    if not exists (
        select 1
        from public.profiles p
        where p.id = p_reported_id
          and p.deleted_at is null
    ) or exists (
        select 1 from public.auth_user_state s
        where s.user_id = p_reported_id
    ) then
        raise exception 'Profile unavailable';
    end if;

    v_type := lower(trim(coalesce(p_report_type, '')));

    if v_type not in ('profile', 'photo', 'message', 'scam', 'harassment',
                      'inappropriate_content', 'impersonation',
                      'spam', 'underage', 'unsafe_behavior', 'other') then
        raise exception 'Invalid report category';
    end if;

    -- 20 reports a day. Enough for a determined genuine reporter, far too few
    -- for a queue-flooding script.
    select count(*) into v_recent
    from public.reports r
    where r.reporter_id = v_me
      and r.created_at > now() - interval '24 hours';

    if v_recent >= 20 then
        raise exception 'Too many reports submitted. Try again later.';
    end if;

    -- Capture the pre-insert state so `already_open` describes what the
    -- caller found, not the row this call just created.
    select exists (
        select 1 from public.reports r
        where r.reporter_id = v_me
          and r.reported_id = p_reported_id
          and r.status = 'pending'
    ) into v_already_open;

    -- An already-open report on the same person is not duplicated.
    insert into public.reports
        (reporter_id, reported_id, report_type, description, status)
    values
        (v_me, p_reported_id, v_type,
         nullif(left(coalesce(p_description, ''), 2000), ''),
         'pending')
    on conflict do nothing;

    -- The internal status is not returned: a user is told their report was
    -- received, not how moderation classified or queued it.
    return jsonb_build_object(
        'submitted', true,
        'already_open', v_already_open
    );
end;
$$;

revoke all on function public.submit_report(uuid, text, text)
    from public, anon;
grant execute on function public.submit_report(uuid, text, text)
    to authenticated;

comment on function public.submit_report(uuid, text, text) is
    'Validated, rate-limited safety report. Target must be a live profile; deleted/banned targets are unavailable (F-022 fix, migration 040).';
