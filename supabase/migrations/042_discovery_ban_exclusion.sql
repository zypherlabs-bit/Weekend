-- Migration: 042_discovery_ban_exclusion.sql
-- Findings (local real-schema audit, Phase K):
--   * `get_nearby_profiles` (031) filtered `is_active` and `deleted_at` but
--     never consulted `auth_user_state`, so an account with an active
--     `auth.users.banned_until` stayed in the nearby discovery deck while its
--     profile row remained active. `search_profiles` already had the ban
--     predicate; the primary deck did not.
--   * `record_like` (032) rejected deleted targets but accepted a temporarily
--     banned target, allowing a match/message path to a banned account.
--
-- REMEDIATION
--   Re-create both functions with the same signatures, return types, security
--   model and business rules, adding only the account-state exclusions that
--   already exist in `search_profiles`. No RLS policy or grant is weakened.
--
-- VERIFICATION
--   `supabase/test/local/40_discovery_safety.sql` asserts that an activated,
--   currently-banned account never appears in the deck and cannot be liked,
--   while an expired-ban account is restored (041).
--
-- ROLLBACK
--   Forward-fix only; re-creating the 031/032 bodies would restore the
--   safety defect.

CREATE OR REPLACE FUNCTION public.get_nearby_profiles(p_user_id uuid, p_limit integer DEFAULT 20, p_offset integer DEFAULT 0, p_max_distance_km double precision DEFAULT 50, p_preferred_genders text[] DEFAULT ARRAY[]::text[], p_age_min integer DEFAULT 18, p_age_max integer DEFAULT 100, p_discovery_mode text DEFAULT 'nearby'::text, p_last_active_hours integer DEFAULT NULL::integer)
 RETURNS TABLE(profile_id uuid, display_name text, age integer, gender text, bio text, city text, distance_km double precision, is_photo_verified boolean, trust_score integer, primary_photo_path text, interests text[], relationship_intent text, last_active_at timestamp with time zone, compatibility_score numeric, is_online boolean, is_spotlit boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$

declare

    v_viewer_lat double precision;

    v_viewer_lon double precision;

    v_viewer_city text;

    v_limit integer := least(greatest(coalesce(p_limit, 20), 1), 50);

    v_offset integer := greatest(coalesce(p_offset, 0), 0);

    v_gender_set boolean := coalesce(cardinality(p_preferred_genders), 0) > 0;

    v_mode text := coalesce(p_discovery_mode, 'nearby');

    v_enforce_distance boolean := v_mode not in ('global', 'crossed_paths');

begin

    perform public.assert_self(p_user_id);



    if v_mode not in ('nearby', 'global', 'city', 'crossed_paths', 'travel') then

        v_mode := 'nearby';

    end if;



    select pr.latitude, pr.longitude, pr.city

      into v_viewer_lat, v_viewer_lon, v_viewer_city

    from public.profiles pr where pr.id = p_user_id;



    -- Travel mode: stored approximate destination only, valid for 7 days.

    if v_mode = 'travel' then

        select ts.travel_lat, ts.travel_lon, ts.travel_city

          into v_viewer_lat, v_viewer_lon, v_viewer_city

        from public.user_settings ts

        where ts.user_id = p_user_id

          and ts.travel_mode_enabled

          and ts.travel_started_at > now() - interval '7 days';



        -- Expired or non-existent travel configuration falls back to home.

        if v_viewer_lat is null or v_viewer_lon is null then

            select pr.latitude, pr.longitude, pr.city

              into v_viewer_lat, v_viewer_lon, v_viewer_city

            from public.profiles pr where pr.id = p_user_id;

            v_mode := 'nearby';

        end if;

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

        -- Raw last-seen only leaves the API when the owner consents.

        case when coalesce(us.show_online_now, true)

             then p.last_active_at else null end as last_active_at,

        (p.trust_score * 0.3)

        + (case when p.is_photo_verified then 15 else 0 end)

        + (case when p.last_active_at > now() - interval '7 days' then 20 else 0 end)

        + (case when sw.id is not null then 40 else 0 end)

            as compatibility_score,

        -- Online Now: consented, fresh (5 minutes), non-stale presence.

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
      -- Banned and deleted accounts must never enter the discovery deck.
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

      -- ADULT FLOOR (migration 028), unchanged.

      and p.date_of_birth is not null

      and date_part('years', age(p.date_of_birth))::int >= 18

      and date_part('years', age(p.date_of_birth))::int

            >= greatest(coalesce(p_age_min, 18), 18)

      and date_part('years', age(p.date_of_birth))::int

            <= coalesce(p_age_max, 120)

      and (not v_gender_set

           or (p.gender is not null and p.gender = any(p_preferred_genders)))

      -- SNOOZE excludes the candidate entirely until the window passes.

      and not (coalesce(us.snooze_mode, false)

               and (us.snooze_until is null or us.snooze_until > now()))

      -- INCOGNITO: a candidate is hidden from discovery unless they have

      -- already liked the viewer.

      and (not coalesce(us.incognito_mode, false)

           or exists (select 1 from public.likes l2

                      where l2.liker_id = p.id

                        and l2.liked_id = p_user_id))

      -- Recently Active filter (privacy-preserving aggregate window).

      and (p_last_active_hours is null

           or (p.last_active_at > now()

                 - make_interval(hours => greatest(coalesce(p_last_active_hours, 0), 0)::int)))

      and (

            v_mode not in ('global', 'city')

         or v_mode = 'global'

         or (v_mode = 'city' and p.city is not null

             and lower(btrim(p.city)) = lower(btrim(coalesce(v_viewer_city, ''))))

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

$function$;

CREATE OR REPLACE FUNCTION public.record_like(p_target_id uuid, p_is_stand_out boolean DEFAULT false, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$

declare

    v_me uuid := auth.uid();

    v_match_id uuid;

    v_conversation_id uuid;

    v_blocked boolean;

    v_weight smallint := 1;

    v_note text;

begin

    if v_me is null then

        raise exception 'Not authenticated';

    end if;



    if p_target_id is null or p_target_id = v_me then

        raise exception 'Invalid target';

    end if;



    -- Both parties must be proven adults.

    if not public.is_adult_user(v_me)

       or not public.is_adult_user(p_target_id) then

        raise exception 'Only verified adults can use Weekend matching.'

            using errcode = 'check_violation';

    end if;



    select exists (

        select 1 from public.blocks b

        where (b.blocker_id = v_me and b.blocked_id = p_target_id)

           or (b.blocker_id = p_target_id and b.blocked_id = v_me)

    ) into v_blocked;



    if v_blocked then

        raise exception 'You cannot like this user';

    end if;



    if exists (

        select 1 from public.auth_user_state s

        where s.user_id = p_target_id and s.deleted_at is not null

    ) then

        raise exception 'Profile unavailable';

    end if;

    -- A temporarily banned target is unavailable even if a stale deck or
    -- a direct id reaches this RPC.
    if exists (
        select 1 from public.auth_user_state s
        where s.user_id = p_target_id
          and s.banned_until is not null
          and s.banned_until > now()
    ) then
        raise exception 'Profile unavailable';
    end if;



    -- Note validation BEFORE any write (a note never originates from the

    -- client unvalidated).

    if p_note is not null and length(btrim(p_note)) > 0 then

        v_note := btrim(p_note);

        if length(v_note) > 140 then

            raise exception 'Note too long';

        end if;

        if (public.detect_social_media_in_text(v_note)->>'detected')::boolean then

            raise exception 'Note contains external social media identifiers';

        end if;

    end if;



    -- Priority Likes: the weight is server-computed. Never receives a

    -- client-supplied weight argument, so it cannot be fabricated.

    if public.has_feature_entitlement(v_me, 'priority_likes') then

        if p_is_stand_out then

            v_weight := 3;

        else

            v_weight := 2;

        end if;

    end if;



    delete from public.passes where user_id = v_me and target_id = p_target_id;



    insert into public.likes (liker_id, liked_id, is_stand_out,

                              priority_weight, note)

    values (v_me, p_target_id, p_is_stand_out, v_weight, v_note)

    on conflict (liker_id, liked_id) do update

        set is_stand_out = public.likes.is_stand_out or excluded.is_stand_out,

            priority_weight = excluded.priority_weight,

            note = coalesce(excluded.note, public.likes.note);



    select m.id into v_match_id

    from public.matches m

    where (m.user_a_id, m.user_b_id) in (

        (least(v_me, p_target_id), greatest(v_me, p_target_id))

    )

    limit 1;



    if v_match_id is not null then

        select c.id into v_conversation_id

        from public.conversations c

        where c.match_id = v_match_id

        limit 1;

    end if;



    return jsonb_build_object(

        'liked', true,

        'is_stand_out', p_is_stand_out,

        'priority_weight', v_weight,

        'matched', v_match_id is not null,

        'match_id', v_match_id,

        'conversation_id', v_conversation_id

    );

end;

$function$;

revoke all on function public.get_nearby_profiles(
    uuid, integer, integer, double precision, text[], integer, integer, text, integer
) from public, anon;
grant execute on function public.get_nearby_profiles(
    uuid, integer, integer, double precision, text[], integer, integer, text, integer
) to authenticated;

revoke all on function public.record_like(uuid, boolean, text) from public, anon;
grant execute on function public.record_like(uuid, boolean, text) to authenticated;

comment on function public.get_nearby_profiles(
    uuid, integer, integer, double precision, text[], integer, integer, text, integer
) is 'Nearby discovery. Excludes deleted and currently banned accounts (042).';

comment on function public.record_like(uuid, boolean, text) is
    'Records a like. Deleted and currently banned targets are unavailable (042).';
