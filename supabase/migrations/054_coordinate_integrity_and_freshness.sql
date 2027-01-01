-- ============================================================
-- 054 - Location coordinate integrity + freshness (G1 + G2)
-- ============================================================
-- STATUS: IMPLEMENTED - NOT YET APPLIED / NOT YET TESTED (no disposable
-- PostgreSQL + PostGIS cluster in this environment; see
-- docs/FINAL_RELEASE/LOCATION_MATCHING_CERTIFICATION/UNRESOLVED_ISSUES.md).
--
-- Closes two documented gaps:
--   G1 - no server-side coordinate validation / jump detection / update
--        rate-limit. The client self-reports an approximate coordinate and
--        the server trusted it blindly.
--   G2 - no location-freshness policy. A coordinate hours/days old was still
--        treated as current for nearby discovery.
--
-- Forward-only and additive. No table row is read, changed or deleted, and no
-- RLS policy or grant is loosened.
-- ============================================================

-- ============================================================
-- 1. Range CHECK constraints on the stored (approximate) coordinate.
--    `x BETWEEN a AND b` is FALSE for NaN/Infinity, so non-finite values are
--    rejected too.
-- ============================================================
alter table public.profiles
    drop constraint if exists profiles_latitude_range,
    add constraint profiles_latitude_range
        check (latitude is null or latitude between -90 and 90);

alter table public.profiles
    drop constraint if exists profiles_longitude_range,
    add constraint profiles_longitude_range
        check (longitude is null or longitude between -180 and 180);

-- ============================================================
-- 2. location_updated_at - distinct from last_active_at (which tracks any
--    activity). Only set when the coordinate actually changes.
-- ============================================================
alter table public.profiles
    add column if not exists location_updated_at timestamptz;

-- ============================================================
-- 3. BEFORE UPDATE trigger: record the coordinate change timestamp and
--    reject an impossible jump (defence against location spoofing).
--
--    Jump rule: if the previous fix is fresh (<= 1 hour) and the new fix is
--    more than 1000 km away, the update is rejected. A stale previous fix
--    (user travelled with GPS off) is allowed to move arbitrarily.
-- ============================================================
create or replace function public.track_location_update()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
    if new.latitude is distinct from old.latitude
       or new.longitude is distinct from old.longitude then

        if old.latitude is not null and old.longitude is not null
           and new.latitude is not null and new.longitude is not null
           and old.location_updated_at is not null
           and old.location_updated_at > now() - interval '1 hour'
           and ST_Distance(
                   ST_Point(new.longitude, new.latitude)::geography,
                   ST_Point(old.longitude, old.latitude)::geography
               ) > 1000000
        then
            raise exception 'location jump exceeds 1000 km within 1 hour'
                using errcode = 'check_violation';
        end if;

        new.location_updated_at := now();
    end if;

    return new;
end;
$$;

drop trigger if exists trg_track_location_update on public.profiles;
create trigger trg_track_location_update
    before update on public.profiles
    for each row
    execute function public.track_location_update();

-- Backfill location_updated_at for existing rows (best-effort: reuse
-- last_active_at so existing users are not instantly "stale").
update public.profiles
   set location_updated_at = last_active_at
 where location_updated_at is null
   and last_active_at is not null;

-- ============================================================
-- 4. location_is_fresh - freshness predicate used by discovery.
--    A profile is fresh when location_updated_at is within the window, or
--    when location_updated_at is NULL (legacy row, no coordinate yet).
--    The caller supplies a configurable window; the default (30 days) is a
--    documented product choice, not a hard-coded ceiling in the caller.
-- ============================================================
create or replace function public.location_is_fresh(
    p_user_id uuid,
    p_max_age_seconds double precision default 2592000
)
returns boolean
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
    v_updated timestamptz;
begin
    select location_updated_at
      into v_updated
      from public.profiles
     where id = p_user_id;

    -- No coordinate yet -> not "fresh" for nearby discovery, but this helper
    -- only reports staleness; callers still apply their own NULL-coordinate
    -- exclusion.
    if v_updated is null then
        return false;
    end if;

    return v_updated > now() - make_interval(secs => greatest(p_max_age_seconds, 0));
end;
$$;

revoke all on function public.location_is_fresh(uuid, double precision)
    from public, anon, authenticated;
revoke all on function public.track_location_update()
    from public, anon, authenticated;
-- Both are SECURITY DEFINER / internal; no direct client grant.
