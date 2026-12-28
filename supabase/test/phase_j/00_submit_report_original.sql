-- F-022 reproduction fixture: the submit_report body as shipped in
-- migration 026 (inverted auth_user_state predicate). Used only by the local
-- Phase J SQL harness to prove the defect before applying migration 040.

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
begin
    if v_me is null then
        raise exception 'Not authenticated';
    end if;

    if p_reported_id is null or p_reported_id = v_me then
        raise exception 'Invalid report target';
    end if;

    -- 026 semantics: target MUST be in the deleted/banned registry.
    if not exists (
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

    select count(*) into v_recent
    from public.reports r
    where r.reporter_id = v_me
      and r.created_at > now() - interval '24 hours';

    if v_recent >= 20 then
        raise exception 'Too many reports submitted. Try again later.';
    end if;

    insert into public.reports
        (reporter_id, reported_id, report_type, description, status)
    values
        (v_me, p_reported_id, v_type,
         nullif(left(coalesce(p_description, ''), 2000), ''),
         'pending')
    on conflict do nothing;

    return jsonb_build_object(
        'submitted', true,
        'already_open',
        exists (
            select 1 from public.reports r
            where r.reporter_id = v_me
              and r.reported_id = p_reported_id
        )
    );
end;
$$;

revoke all on function public.submit_report(uuid, text, text)
    from public, anon;
grant execute on function public.submit_report(uuid, text, text)
    to authenticated;
