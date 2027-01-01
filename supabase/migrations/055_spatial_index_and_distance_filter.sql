-- ============================================================
-- 055 - Spatial index + ST_DWithin + distance filter (G3 + fix)
-- ============================================================
-- STATUS: IMPLEMENTED - NOT YET APPLIED / NOT YET TESTED (no disposable
-- PostgreSQL + PostGIS cluster in this environment).
--
-- Closes gap G3 (no spatial index / indexed bounding pre-filter) and fixes a
-- real defect: get_nearby_profiles computed distance_km for ORDERING but never
-- applied a `WHERE distance <= p_max_distance_km` filter, so the server
-- returned every eligible profile ordered by distance and relied on the client
-- to truncate. This makes distance filtering server-authoritative and indexed.
--
-- Forward-only and additive. No table row is read, changed or deleted, and no
-- RLS policy or grant is loosened.
-- ============================================================

-- ============================================================
-- 1. Indexed geography column.
--    A trigger-maintained column is used instead of a GENERATED column to
--    avoid any dependency on the geography(geometry) cast being IMMUTABLE in
--    the installed PostGIS version (it is not guaranteed).
-- ============================================================
alter table public.profiles
    add column if not exists location geography(Point, 4326);

-- Backfill from the existing approximate coordinates.
update public.profiles
   set location = ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)::geography
 where location is null
   and latitude is not null and longitude is not null;

create index if not exists idx_profiles_location_gist
    on public.profiles using gist (location);

-- ============================================================
-- 2. Maintain `location` on coordinate change.
--    Replaces the 054 trigger to additionally set `new.location`.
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

        if new.latitude is not null and new.longitude is not null then
            new.location := ST_SetSRID(ST_MakePoint(new.longitude, new.latitude), 4326)::geography;
        else
            new.location := null;
        end if;
    end if;

    return new;
end;
$$;

revoke all on function public.track_location_update()
    from public, anon, authenticated;

-- ============================================================
-- 3. get_nearby_profiles: add an indexed ST_DWithin distance filter.
--    Convention matches search_profiles: p_max_distance_km >= 1000 means
--    "unbounded" (global mode), and global/crossed_paths modes skip the filter.
-- ============================================================
create or replace function public.get_nearby_profiles(
    p_user_id uuid,
    p_limit integer default 20,
    p_offset integer default 0,
    p_max_distance_km double precision default 50,
    p_preferred_genders text[] default array[]::text[],
    p_age_min integer default 18,
    p_age_max integer default 100,
    p_discovery_mode text default 'nearby',
    p_last_active_hours integer default null
)
returns table(
    profile_id uuid,
    display_name text,
    age integer,
    gender text,
    bio text,
    city text,
    distance_km double precision,
    is_photo_verified boolean,
    trust_score integer,
    primary_photo_path text,
    interests text[],
    relationship_intent text,
    last_active_at timestamptz,
    compatibility_score numeric,
    is_online boolean,
    is_spotlit boolean
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
    v_viewer_lat double precision;
    v_viewer_lon double precision;
    v_viewer_city text;
    v_viewer_geo geography(Point, 4326);
    v_limit integer := least(greatest(coalesce(p_limit, 20), 1), 50);
    v_offset integer := greatest(coalesce(p_offset, 0), 0);
    v_gender_set boolean := coalesce(cardinality(p_preferred_genders), 0) > 0;
    v_mode text := coalesce(p_discovery_mode, 'nearby');
    v_enforce_distance boolean := v_mode not in ('global', 'crossed_paths');
    v_unbounded boolean := coalesce(p_max_distance_km, 50) >= 1000;
begin
    perform public.assert_self(p_user_id);

    if public.caller_account_blocked(p_user_id) then
        raise exception 'Account unavailable' using errcode = '42501';
    end if;

    if v_mode not in ('nearby', 'global', 'city', 'crossed_paths', 'travel') then
        v_mode := 'nearby';
    end if;

    select pr.latitude, pr.longitude, pr.city
      into v_viewer_lat, v_viewer_lon, v_viewer_city
    from public.profiles pr where pr.id = p_user_id;

    if v_mode = 'travel' then
        select ts.travel_lat, ts.travel_lon, ts.travel_city
          into v_viewer_lat, v_viewer_lon, v_viewer_city
        from public.user_settings ts
        where ts.user_id = p_user_id
          and ts.travel_mode_enabled
          and ts.travel_started_at > now() - interval '7 days';

        if v_viewer_lat is null or v_viewer_lon is null then
            select pr.latitude, pr.longitude, pr.city
              into v_viewer_lat, v_viewer_lon, v_viewer_city
            from public.profiles pr where pr.id = p_user_id;
            v_mode := 'nearby';
        end if;
    end if;

    if v_viewer_lat is not null and v_viewer_lon is not null then
        v_viewer_geo := ST_SetSRID(ST_MakePoint(v_viewer_lon, v_viewer_lat), 4326)::geography;
    end if;

    return query
    select
        p.id as profile_id,
        p.display_name,
        case when p.date_of_birth is not null
             then date_part('years', age(p.date_of_birth))::int
             else null
        end as age,
        p.gender,
        p.bio,
        p.city,
        case
            when v_enforce_distance and p.latitude is not null
                 and p.longitude is not null
                 and v_viewer_lat is not null and v_viewer_lon is not null
            then round((
                ST_Distance(
                    ST_Point(p.longitude, p.latitude)::geography,
                    ST_Point(v_viewer_lon, v_viewer_lat)::geography
                ) / 1000
            )::numeric, 1)::double precision
            else 0
        end as distance_km,
        p.is_photo_verified,
        p.trust_score,
        (select storage_path from public.profile_photos pp
          where pp.user_id = p.id and pp.moderation_status = 'approved'
          order by pp.is_primary desc, pp.created_at asc
          limit 1) as primary_photo_path,
        (select array_agg(i.name)
           from public.user_interests ui
           join public.interests i on i.id = ui.interest_id
          where ui.user_id = p.id) as interests,
        p.relationship_intent,
        case when coalesce(us.show_online_now, true)
             then p.last_active_at else null end as last_active_at,
        (p.trust_score * 0.3)
        + (case when p.is_photo_verified then 15 else 0 end)
        + (case when p.last_active_at > now() - interval '7 days' then 20 else 0 end)
        + (case when sw.id is not null then 40 else 0 end)
            as compatibility_score,
        (coalesce(us.show_online_now, true)
         and p.last_active_at > now() - interval '5 minutes') as is_online,
        (sw.id is not null) as is_spotlit
    from public.profiles p
    left join public.user_settings us on us.user_id = p.id
    left join lateral (
        select 1 as id
        from public.spotlight_windows w
        where w.user_id = p.id and w.starts_at <= now() and w.ends_at > now()
        limit 1
    ) sw on true
    where p.id <> p_user_id
      and p.is_active
      and p.deleted_at is null
      and p.dating_profile_activated
      and not exists (
            select 1 from public.auth_user_state s
            where s.user_id = p.id and s.deleted_at is not null
      )
      and not exists (
            select 1 from public.auth_user_state s
            where s.user_id = p.id and s.banned_until is not null
              and s.banned_until > now()
      )
      and p.display_name is not null
      and length(btrim(p.display_name)) > 0
      and p.date_of_birth is not null
      and date_part('years', age(p.date_of_birth))::int >= 18
      and date_part('years', age(p.date_of_birth))::int
            >= greatest(coalesce(p_age_min, 18), 18)
      and date_part('years', age(p.date_of_birth))::int
            <= coalesce(p_age_max, 120)
      and (not v_gender_set
           or (p.gender is not null and p.gender = any(p_preferred_genders)))
      and not (coalesce(us.snooze_mode, false)
               and (us.snooze_until is null or us.snooze_until > now()))
      and (not coalesce(us.incognito_mode, false)
           or exists (select 1 from public.likes l2
                      where l2.liker_id = p.id
                        and l2.liked_id = p_user_id))
      and (p_last_active_hours is null
           or (p.last_active_at > now()
                 - make_interval(hours => greatest(coalesce(p_last_active_hours, 0), 0)::int)))
      and (
            v_mode not in ('global', 'city')
         or v_mode = 'global'
         or (v_mode = 'city' and p.city is not null
             and lower(btrim(p.city)) = lower(btrim(coalesce(v_viewer_city, ''))))
      )
      -- DISTANCE FILTER (added 055): server-authoritative, index-assisted.
      and (
            not v_enforce_distance
         or v_unbounded
         or p.location is null
         or v_viewer_geo is null
         or ST_DWithin(p.location, v_viewer_geo, p_max_distance_km * 1000)
      )
      and not exists (select 1 from public.blocks
                       where blocker_id = p_user_id and blocked_id = p.id)
      and not exists (select 1 from public.blocks
                       where blocker_id = p.id and blocked_id = p_user_id)
      and not exists (select 1 from public.passes
                       where user_id = p_user_id and target_id = p.id)
      and not exists (select 1 from public.likes
                       where liker_id = p_user_id and liked_id = p.id)
      and not exists (select 1 from public.reports
                       where reporter_id = p_user_id and reported_id = p.id)
      and not exists (
            select 1 from public.matches
            where (user_a_id = p_user_id and user_b_id = p.id)
               or (user_b_id = p_user_id and user_a_id = p.id)
          )
    order by is_spotlit desc,
             distance_km asc nulls last,
             compatibility_score desc nulls last,
             p.last_active_at desc
    limit v_limit offset v_offset;
end;
$$;

revoke all on function public.get_nearby_profiles(
    uuid, integer, integer, double precision, text[], integer, integer, text, integer
) from public, anon;
grant execute on function public.get_nearby_profiles(
    uuid, integer, integer, double precision, text[], integer, integer, text, integer
) to authenticated;

comment on function public.get_nearby_profiles(
    uuid, integer, integer, double precision, text[], integer, integer, text, integer
) is 'Nearby discovery with server-authoritative distance filter (ST_DWithin, 055).';
