-- ============================================================
-- 046 - Master security remediation (F1-F15)
-- ============================================================
-- Consolidates the master audit findings that survived the 038-045 chain:
--
--   F1  HIGH   profile_photos.storage_path was never bound to user_id: a
--              forged row naming a victim's path made the storage SELECT
--              policy (045) evaluate can_view_profile_media() against the
--              ATTACKER, granting cross-user reads of private photos
--              (V-06 residual), including photos of users who blocked,
--              banned or deleted themselves away from the attacker.
--              -> BEFORE INSERT/UPDATE trigger requiring the path to live
--                 under "<user_id>/", a partial UNIQUE index on
--                 storage_path, and the storage policy now also requires
--                 the object folder to equal the photo row's owner.
--   F8         profile_photos table SELECT ignored owner state/blocks.
--              -> own rows, or approved + can_view_profile_media(owner).
--   F7         Direct profiles SELECT exposed every row (exact DOB,
--              referral_code, inactive/deleted/banned/blocked rows) to
--              any authenticated user, bypassing every discovery RPC.
--              -> policy: own row OR can_view_profile_media(id);
--                 SELECT grants on date_of_birth / referral_code revoked;
--                 own values remain available via get_my_profile_fields().
--   F4         search_profiles (034) lost the is_active / deleted_at /
--              dating_profile_activated / unconditional-adult filters
--              present in 023/042: soft-deleted, inactive, non-activated
--              and NULL-DOB profiles surfaced via the 21-arg overload.
--              -> candidate CTE + age clause restored, caller-ban check.
--   F5         RPC-only business rules were reachable by direct table
--              writes (likes priority forge, report flood/status preset,
--              referral 'successful' forgery, ad-event fraud). Direct
--              INSERT revoked on likes/reports/referrals/ad_*; the shipped
--              client already uses record_like / submit_report /
--              record_referral / serve-ad. messages: UPDATE revoked except
--              is_read, plus a trigger forbidding content edits.
--   F6         Banned/deleted CALLERS were never checked (target-side
--              only). -> caller_account_blocked() helper enforced by
--              BEFORE INSERT triggers on likes/messages and inside
--              search_profiles / get_profiles_by_city (new) /
--              get_distance_to_user (new). Residual: get_nearby_profiles
--              (042) still lacks the caller check; tracked in
--              docs/SECURITY_RISK_REGISTER.md (F6-R).
--   F9         generate_referral_code(uuid) had no ownership check.
--              -> auth.uid() must equal p_user_id; backend contexts
--                 (auth.uid() null: signup trigger, backfills) keep working.
--   F11        is_plan_* helpers retained anon/PUBLIC EXECUTE oracles.
--              -> catalog-driven revoke sweep.
--   F13        support_tickets could be inserted pre-'resolved';
--              verification_requests clients could forge confidence/
--              detection signals; notifications content was owner-writable;
--              device_tokens had no DELETE policy (the client's FCM
--              revocation on sign-out silently matched 0 rows).
--              -> status/verdict forcing, notifications content trigger,
--                 own-row DELETE policy.
--   F15        mfa_recovery_codes owner-SELECT of hashes. -> revoked;
--              the count RPC is the supported path.
--
-- New privacy-preserving RPCs replacing direct-client birthdate reads:
--   get_my_profile_fields()                  own dob + referral_code only
--   get_profiles_by_city(p_user_id, ...)     age only, discovery filters
--   get_distance_to_user(p_user_id, target)  one coarse distance or NULL
--
-- Privilege/policy/trigger-only: no application row is read, changed or
-- deleted (the UNIQUE index build fails closed if duplicate paths exist,
-- which must then be reconciled by hand before deploying).
--
-- ROLLBACK: forward-fix only. Re-granting the revoked privileges or
-- dropping the triggers would restore the findings above.
-- ============================================================

-- ------------------------------------------------------------
-- 1. F6: caller-blocked helper (deleted or currently banned)
-- ------------------------------------------------------------
create or replace function public.caller_account_blocked(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
    select exists (
        select 1 from public.auth_user_state s
        where s.user_id = p_user
    );
$$;

revoke execute on function public.caller_account_blocked(uuid) from public, anon;
grant execute on function public.caller_account_blocked(uuid)
    to authenticated, service_role;

-- ------------------------------------------------------------
-- 2. F1 + F8: profile_photos path ownership, uniqueness, read scope
-- ------------------------------------------------------------
create or replace function public.enforce_photo_path_ownership()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
    if new.storage_path is not null then
        if new.storage_path !~ ('^' || new.user_id::text || '/[^/]+')
           or new.storage_path ~ '(^|/)\.\.?(/|$)'
           or new.storage_path like '/%' then
            raise exception 'storage_path must be inside the owner folder'
                using errcode = '42501';
        end if;
    end if;
    return new;
end;
$$;

drop trigger if exists on_profile_photo_path_ownership on public.profile_photos;
create trigger on_profile_photo_path_ownership
    before insert or update of storage_path, user_id
    on public.profile_photos
    for each row
    execute function public.enforce_photo_path_ownership();

revoke execute on function public.enforce_photo_path_ownership() from public, anon, authenticated;

create unique index if not exists profile_photos_storage_path_unique
    on public.profile_photos (storage_path)
    where storage_path is not null;

drop policy if exists "Users can read approved profile photos" on storage.objects;
create policy "Users can read approved profile photos"
    on storage.objects for select
    to authenticated
    using (
        bucket_id = 'profile-photos'
        and (
            exists (
                select 1 from public.profile_photos pp
                where pp.storage_path = name
                  and (storage.foldername(name))[1] = pp.user_id::text
                  and pp.moderation_status = 'approved'
                  and public.can_view_profile_media(pp.user_id)
            )
            or auth.uid()::text = (storage.foldername(name))[1]
        )
    );

drop policy if exists "users can read approved photos" on public.profile_photos;
create policy "users can read approved photos"
    on public.profile_photos
    for select
    to authenticated
    using (
        user_id = (select auth.uid())
        or (
            moderation_status = 'approved'
            and public.can_view_profile_media(user_id)
        )
    );

-- ------------------------------------------------------------
-- 3. F7: profiles SELECT scope + sensitive column grants
-- ------------------------------------------------------------
drop policy if exists "profiles are visible to authenticated users" on public.profiles;
create policy "profiles are visible to authenticated users"
    on public.profiles
    for select
    to authenticated
    using (
        (select auth.uid()) = id
        or public.can_view_profile_media(id)
    );

revoke select (date_of_birth, referral_code) on public.profiles from authenticated;
revoke select (date_of_birth, referral_code) on public.profiles from anon;
revoke select (date_of_birth, referral_code) on public.profiles from public;

-- Own sensitive fields, self-scoped. SECURITY DEFINER so the column-grant
-- revocation above does not break the owner's own read.
create or replace function public.get_my_profile_fields()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
    v_row public.profiles%rowtype;
begin
    if auth.uid() is null then
        raise exception 'Not authenticated' using errcode = '42501';
    end if;

    select * into v_row from public.profiles p where p.id = auth.uid();

    return jsonb_build_object(
        'date_of_birth', v_row.date_of_birth,
        'referral_code', v_row.referral_code
    );
end;
$$;

revoke execute on function public.get_my_profile_fields() from public, anon;
grant execute on function public.get_my_profile_fields() to authenticated;

-- ------------------------------------------------------------
-- 4. F4: search_profiles candidate/state filters restored (from 034 body)
-- ------------------------------------------------------------
create or replace function public.search_profiles(p_user_id uuid, p_limit integer DEFAULT 20, p_offset integer DEFAULT 0, p_max_distance_km double precision DEFAULT 50, p_search_lat double precision DEFAULT NULL::double precision, p_search_lon double precision DEFAULT NULL::double precision, p_search_city text DEFAULT NULL::text, p_genders text[] DEFAULT ARRAY[]::text[], p_age_min integer DEFAULT NULL::integer, p_age_max integer DEFAULT NULL::integer, p_interested_in text[] DEFAULT ARRAY[]::text[], p_relationship_intents text[] DEFAULT ARRAY[]::text[], p_cities text[] DEFAULT ARRAY[]::text[], p_interests text[] DEFAULT ARRAY[]::text[], p_languages text[] DEFAULT ARRAY[]::text[], p_smoking text DEFAULT NULL::text, p_drinking text DEFAULT NULL::text, p_exercise text DEFAULT NULL::text, p_children text DEFAULT NULL::text, p_pets text DEFAULT NULL::text, p_include_dealt boolean DEFAULT false)
 RETURNS TABLE(profile_id uuid, display_name text, age integer, gender text, bio text, city text, locality text, distance_km double precision, distance_label text, relationship_intent text, is_photo_verified boolean, verification_status text, trust_score integer, profile_completion integer, primary_photo_id uuid, primary_photo_path text, interests text[], languages text[], last_active_at timestamp with time zone, is_online boolean, is_spotlit boolean, compatibility_score numeric)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
    v_origin_lat double precision;
    v_origin_lon double precision;
    v_own_interests text[] := '{}'::text[];
begin
    -- ownership: a caller may only run their own search
    perform public.assert_self(p_user_id);

    -- F6: a deleted or currently banned caller may not browse at all.
    if public.caller_account_blocked(p_user_id) then
        raise exception 'Account unavailable' using errcode = '42501';
    end if;

    -- abuse caps
    p_limit := least(greatest(coalesce(p_limit, 20), 1), 50);
    p_offset := greatest(coalesce(p_offset, 0), 0);

    -- input validation: never trust the client
    if p_max_distance_km is not null
       and (p_max_distance_km < 0 or p_max_distance_km > 20000) then
        raise exception 'invalid distance';
    end if;
    if p_age_min is not null and (p_age_min < 18 or p_age_min > 120) then
        raise exception 'invalid age range';
    end if;
    if p_age_max is not null and (p_age_max < 18 or p_age_max > 120) then
        raise exception 'invalid age range';
    end if;
    if p_age_min is not null and p_age_max is not null
       and p_age_min > p_age_max then
        raise exception 'invalid age range';
    end if;
    if p_search_lat is not null and (p_search_lat < -90 or p_search_lat > 90) then
        raise exception 'invalid coordinates';
    end if;
    if p_search_lon is not null and (p_search_lon < -180 or p_search_lon > 180) then
        raise exception 'invalid coordinates';
    end if;

    -- resolve the search origin: an explicit geocoded destination (travel /
    -- explore) wins, otherwise the caller's own stored position. These
    -- coordinates describe the SEEKER, never a target.
    if p_search_lat is not null and p_search_lon is not null then
        v_origin_lat := p_search_lat;
        v_origin_lon := p_search_lon;
    else
        select pr.latitude, pr.longitude into v_origin_lat, v_origin_lon
          from public.profiles pr where pr.id = p_user_id;
    end if;

    -- the seeker's interests feed the SOFT "shared interests" score only
    select coalesce(array_agg(i.name), '{}'::text[])
      into v_own_interests
      from public.user_interests ui
      join public.interests i on i.id = ui.interest_id
     where ui.user_id = p_user_id;

    return query
    with candidate as (
        select
            p.id, p.display_name, p.date_of_birth, p.gender, p.bio, p.city,
            p.locality, p.latitude, p.longitude, p.relationship_intent,
            p.is_photo_verified, p.verification_status, p.trust_score,
            p.profile_completion, p.last_active_at, p.languages,
            p.smoking, p.drinking, p.exercise, p.children, p.pets,
            coalesce((
                select array_agg(i.name)
                  from public.user_interests ui
                  join public.interests i on i.id = ui.interest_id
                 where ui.user_id = p.id
            ), '{}'::text[]) as interests
        from public.profiles p
        left join public.user_settings us on us.user_id = p.id
        where p.id <> p_user_id
          -- F4: account-state + activation + unconditional adult floor
          -- (restores the 023/042 hard filters dropped by 034)
          and p.is_active
          and p.deleted_at is null
          and p.dating_profile_activated
          and p.date_of_birth is not null
          and date_part('years', age(p.date_of_birth))::int >= 18
          -- SNOOZE exclusion
          and not (coalesce(us.snooze_mode, false)
                   and (us.snooze_until is null or us.snooze_until > now()))
          -- INCOGNITO exclusion
          and (not coalesce(us.incognito_mode, false)
               or exists (select 1 from public.likes l2
                          where l2.liker_id = p.id
                            and l2.liked_id = p_user_id))
    )
    select
        c.id as profile_id,
        c.display_name,
        -- NULL when the birthday is unknown. Never fabricate an age.
        case when c.date_of_birth is not null
             then date_part('years', age(c.date_of_birth))::int
             else null end as age,
        c.gender,
        c.bio,
        c.city,
        c.locality,
        case
            when c.latitude is not null and c.longitude is not null
                 and v_origin_lat is not null and v_origin_lon is not null
            then round((st_distance(
                    st_point(c.longitude, c.latitude)::geography,
                    st_point(v_origin_lon, v_origin_lat)::geography) / 1000)::numeric, 1)::double precision
            else null
        end as distance_km,
        -- Privacy-safe label only: never coordinates, never a street address.
        case
            when c.latitude is null or c.longitude is null
                 or v_origin_lat is null or v_origin_lon is null then 'Nearby'
            when st_distance(st_point(c.longitude, c.latitude)::geography,
                             st_point(v_origin_lon, v_origin_lat)::geography) < 1000
                then 'Nearby'
            when st_distance(st_point(c.longitude, c.latitude)::geography,
                             st_point(v_origin_lon, v_origin_lat)::geography) < 25000
                then round((st_distance(st_point(c.longitude, c.latitude)::geography,
                             st_point(v_origin_lon, v_origin_lat)::geography) / 1000)::numeric, 0)::text
                     || ' km away'
            when nullif(btrim(c.city), '') is not null then btrim(c.city)
            else 'Around your area'
        end as distance_label,
        c.relationship_intent,
        c.is_photo_verified,
        c.verification_status,
        c.trust_score,
        c.profile_completion,
        -- Photo impressions need the real photo uuid: the client cannot
        -- invent one, so discovery reports the primary photo's id alongside
        -- its (privacy-safe) signed-URL path.
        (select pp.id from public.profile_photos pp
          where pp.user_id = c.id and pp.moderation_status = 'approved'
          order by pp.is_primary desc, pp.created_at asc limit 1) as primary_photo_id,
        (select pp.storage_path from public.profile_photos pp
          where pp.user_id = c.id and pp.moderation_status = 'approved'
          order by pp.is_primary desc, pp.created_at asc limit 1) as primary_photo_path,
        c.interests,
        c.languages,
        -- Raw last-seen only leaves the API when the owner consents.
        case when coalesce((select us2.show_online_now
              from public.user_settings us2 where us2.user_id = c.id), true)
             then c.last_active_at else null end as last_active_at,
        -- Online Now flag: consented + fresh.
        (coalesce((select us3.show_online_now
              from public.user_settings us3 where us3.user_id = c.id), true)
         and c.last_active_at > now() - interval '5 minutes') as is_online,
        (sw.id is not null) as is_spotlit,
        -- ===== SOFT RANKING: ORDER BY only, can never admit =============
        (
              -- distance relevance 0-30 (closer ranks higher)
              (30 - least(coalesce(
                    case when c.latitude is not null and c.longitude is not null
                              and v_origin_lat is not null and v_origin_lon is not null
                         then st_distance(st_point(c.longitude, c.latitude)::geography,
                                          st_point(v_origin_lon, v_origin_lat)::geography) / 1000
                    end, 1000), 1000) / 1000 * 30)
              -- shared interests: up to 25
            + (case when exists (select 1 from unnest(c.interests) mine
                                 where mine = any(v_own_interests))
                   then least(cardinality(c.interests), 5)::numeric * 5
                   else 0 end)
              -- relationship-intent compatibility: up to 20
            + (case when c.relationship_intent = 'Long-term relationship' then 20
                    when c.relationship_intent = 'Dating & Weekend Plans' then 16
                    when c.relationship_intent = 'Dating' then 12
                    when c.relationship_intent = 'New people & Friendships' then 8
                    else 0 end)
              -- profile completeness: up to 10
            + (least(coalesce(c.profile_completion, 0), 100)::numeric / 100 * 10)
              -- verification: up to 10
            + (case when c.is_photo_verified then 6 else 0 end)
            + (case when c.verification_status = 'verified' then 4 else 0 end)
              -- recent activity: up to 5
            + (case when c.last_active_at > now() - interval '3 days' then 5
                    when c.last_active_at > now() - interval '14 days' then 2
                    else 0 end)
              -- Spotlight: +40 while the candidate's window is live (soft only)
            + (case when sw.id is not null then 40 else 0 end)
        )::numeric as compatibility_score
    from candidate c
    left join lateral (
        select 1 as id from public.spotlight_windows w
        where w.user_id = c.id and w.starts_at <= now() and w.ends_at > now()
        limit 1
    ) sw on true
    where
        -- ========== HARD FILTERS (AND semantics) =======================
        -- 1. gender
        (p_genders is null or cardinality(p_genders) = 0
         or c.gender = any(p_genders))
        -- 2. interested_in
        and (p_interested_in is null or cardinality(p_interested_in) = 0
             or c.gender = any(p_interested_in))
        -- 3. age. The 046 candidate CTE already enforces the adult floor;
        --    an unknown age can never satisfy a hard age filter.
        and (c.date_of_birth is not null
            and date_part('years', age(c.date_of_birth))
                between coalesce(p_age_min, 18) and coalesce(p_age_max, 120))
        -- 4. distance
        and (
            p_max_distance_km is null
            or v_origin_lat is null
            or c.latitude is null
            or c.longitude is null
            or st_dwithin(
                   st_point(c.longitude, c.latitude)::geography,
                   st_point(v_origin_lon, v_origin_lat)::geography,
                   p_max_distance_km * 1000)
        )
        -- 5. relationship intent
        and (p_relationship_intents is null
             or cardinality(p_relationship_intents) = 0
             or c.relationship_intent = any(p_relationship_intents))
        -- 6. city
        and (p_cities is null or cardinality(p_cities) = 0
             or lower(btrim(coalesce(c.city, ''))) = any(
                    select lower(btrim(x)) from unnest(p_cities) as x))
        -- 7. interests (ANY semantics)
        and (p_interests is null or cardinality(p_interests) = 0
             or exists (select 1 from unnest(p_interests) want
                        where want = any(c.interests)))
        -- 8. languages (ANY semantics)
        and (p_languages is null or cardinality(p_languages) = 0
             or exists (select 1 from unnest(p_languages) want
                        where want = any(c.languages)))
        -- 9-13. lifestyle
        and (p_smoking  is null or c.smoking  = p_smoking)
        and (p_drinking is null or c.drinking = p_drinking)
        and (p_exercise is null or c.exercise = p_exercise)
        and (p_children is null or c.children = p_children)
        and (p_pets     is null or c.pets     = p_pets)
        -- ========== ALWAYS-ON EXCLUSIONS ================================
        -- blocked, in either direction
        and not exists (select 1 from public.blocks b
                        where b.blocker_id = p_user_id and b.blocked_id = c.id)
        and not exists (select 1 from public.blocks b
                        where b.blocker_id = c.id and b.blocked_id = p_user_id)
        -- deleted / banned / rejected / opted-out accounts
        and not exists (select 1 from public.auth_user_state s
                        where s.user_id = c.id and s.deleted_at is not null)
        and not exists (select 1 from public.auth_user_state s
                        where s.user_id = c.id and s.banned_until is not null
                          and s.banned_until > now())
        and c.verification_status <> 'rejected'
        and coalesce((select us.show_me_in_search from public.user_settings us
                      where us.user_id = c.id), true)
        -- already-processed profiles stay out of the deck unless asked for.
        -- NOTE: the OR semantics below are PRESERVED FROM 023/030 VERBATIM -
        -- see the migration header for why this rewrite does not change them.
        and (
            coalesce(p_include_dealt, false)
            or not exists (select 1 from public.likes l
                           where l.liker_id = p_user_id and l.liked_id = c.id)
            or not exists (select 1 from public.passes ps
                           where ps.user_id = p_user_id and ps.target_id = c.id)
            or not exists (select 1 from public.matches mm
                           where (mm.user_a_id = p_user_id and mm.user_b_id = c.id)
                              or (mm.user_b_id = p_user_id and mm.user_a_id = c.id))
        )
    order by is_spotlit desc nulls last,
             compatibility_score desc nulls last,
             distance_km asc nulls last,
             c.last_active_at desc nulls last
    limit p_limit offset p_offset;
end;
$function$;

revoke all on function public.search_profiles(
    uuid, integer, integer, double precision, double precision, double precision,
    text, text[], integer, integer, text[], text[], text[], text[], text[], text,
    text, text, text, text, boolean
) from public, anon;
grant execute on function public.search_profiles(
    uuid, integer, integer, double precision, double precision, double precision,
    text, text[], integer, integer, text[], text[], text[], text[], text[], text,
    text, text, text, text, boolean
) to authenticated;

-- ------------------------------------------------------------
-- 5. F7/F6: get_profiles_by_city + get_distance_to_user
-- ------------------------------------------------------------
create or replace function public.get_profiles_by_city(
    p_user_id uuid,
    p_city text,
    p_limit integer default 20
)
returns table (
    id uuid,
    display_name text,
    age integer,
    gender text,
    city text,
    bio text,
    relationship_intent text,
    verification_status text,
    trust_score integer,
    last_active_at timestamp with time zone,
    is_photo_verified boolean
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
    perform public.assert_self(p_user_id);

    if public.caller_account_blocked(p_user_id) then
        raise exception 'Account unavailable' using errcode = '42501';
    end if;

    if p_city is null or btrim(p_city) = '' then
        raise exception 'invalid city';
    end if;

    p_limit := least(greatest(coalesce(p_limit, 20), 1), 50);

    return query
    select
        p.id,
        p.display_name,
        date_part('years', age(p.date_of_birth))::int as age,
        p.gender,
        p.city,
        p.bio,
        p.relationship_intent,
        p.verification_status,
        p.trust_score,
        p.last_active_at,
        p.is_photo_verified
    from public.profiles p
    left join public.user_settings us on us.user_id = p.id
    where p.id <> p_user_id
      and lower(btrim(coalesce(p.city, ''))) = lower(btrim(p_city))
      and p.is_active
      and p.deleted_at is null
      and p.dating_profile_activated
      and p.date_of_birth is not null
      and date_part('years', age(p.date_of_birth))::int >= 18
      and p.display_name is not null
      and length(btrim(p.display_name)) > 0
      and not exists (
            select 1 from public.auth_user_state s
            where s.user_id = p.id
      )
      and not exists (
            select 1 from public.blocks b
            where (b.blocker_id = p_user_id and b.blocked_id = p.id)
               or (b.blocker_id = p.id and b.blocked_id = p_user_id)
      )
      and not (coalesce(us.snooze_mode, false)
               and (us.snooze_until is null or us.snooze_until > now()))
      and coalesce(us.show_me_in_search, true)
    order by p.last_active_at desc nulls last
    limit p_limit;
end;
$$;

revoke execute on function public.get_profiles_by_city(uuid, text, integer) from public, anon;
grant execute on function public.get_profiles_by_city(uuid, text, integer) to authenticated;

create or replace function public.get_distance_to_user(
    p_user_id uuid,
    p_target_id uuid
)
returns double precision
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
    v_me public.profiles%rowtype;
    v_target public.profiles%rowtype;
begin
    perform public.assert_self(p_user_id);

    if p_target_id is null or p_target_id = p_user_id then
        return null;
    end if;

    if public.caller_account_blocked(p_user_id) then
        return null;
    end if;

    -- Same visibility rule as media: active, not deleted/banned, not blocked.
    if not public.can_view_profile_media(p_target_id) then
        return null;
    end if;

    select * into v_me from public.profiles p where p.id = p_user_id;
    select * into v_target from public.profiles p where p.id = p_target_id;

    if v_me.latitude is null or v_me.longitude is null
       or v_target.latitude is null or v_target.longitude is null then
        return null;
    end if;

    return round((st_distance(
        st_point(v_target.longitude, v_target.latitude)::geography,
        st_point(v_me.longitude, v_me.latitude)::geography) / 1000)::numeric, 1)::double precision;
end;
$$;

revoke execute on function public.get_distance_to_user(uuid, uuid) from public, anon;
grant execute on function public.get_distance_to_user(uuid, uuid) to authenticated;

-- ------------------------------------------------------------
-- 6. F5: RPC-only writes + messages content lock
-- ------------------------------------------------------------
revoke insert on public.likes from authenticated, anon, public;
revoke insert on public.reports from authenticated, anon, public;
revoke insert on public.referrals from authenticated, anon, public;
revoke insert on public.ad_impressions from authenticated, anon, public;
revoke insert on public.ad_clicks from authenticated, anon, public;
revoke insert on public.ad_events from authenticated, anon, public;

revoke update on public.messages from authenticated, anon, public;
grant update (is_read) on public.messages to authenticated;

create or replace function public.protect_message_content()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
    -- Client callers (auth.uid() present) may not rewrite delivered text or
    -- its translation; the translate-message Edge Function writes via the
    -- service role (auth.uid() null) and is unaffected.
    if auth.uid() is not null
       and (new.text is distinct from old.text
            or new.translated_text is distinct from old.translated_text
            or new.is_translated is distinct from old.is_translated
            or new.target_language is distinct from old.target_language) then
        raise exception 'Message content is immutable once sent'
            using errcode = '42501';
    end if;
    return new;
end;
$$;

drop trigger if exists on_message_content_protected on public.messages;
create trigger on_message_content_protected
    before update on public.messages
    for each row
    execute function public.protect_message_content();

revoke execute on function public.protect_message_content() from public, anon, authenticated;

-- ------------------------------------------------------------
-- 7. F6: banned/deleted caller write guards
-- ------------------------------------------------------------
create or replace function public.reject_blocked_caller_write()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
    v_caller uuid;
begin
    -- Backend/seed paths (auth.uid() null) are trusted; every client path,
    -- including SECURITY DEFINER RPCs running under the caller's JWT, is
    -- checked. record_like carries the caller's uid in the JWT even though
    -- it executes as the definer.
    if auth.uid() is null then
        return new;
    end if;

    if tg_table_name = 'likes' then
        v_caller := new.liker_id;
    elsif tg_table_name = 'messages' then
        v_caller := new.sender_id;
    else
        return new;
    end if;

    if public.caller_account_blocked(v_caller) then
        raise exception 'Account unavailable' using errcode = '42501';
    end if;

    return new;
end;
$$;

drop trigger if exists on_like_caller_active on public.likes;
create trigger on_like_caller_active
    before insert on public.likes
    for each row
    execute function public.reject_blocked_caller_write();

drop trigger if exists on_message_caller_active on public.messages;
create trigger on_message_caller_active
    before insert on public.messages
    for each row
    execute function public.reject_blocked_caller_write();

revoke execute on function public.reject_blocked_caller_write() from public, anon, authenticated;

-- ------------------------------------------------------------
-- 8. F9: generate_referral_code ownership (from 017 body)
-- ------------------------------------------------------------
create or replace function public.generate_referral_code(p_user_id uuid)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_code text;
    v_try int := 0;
begin
    -- Ownership: a signed-in caller may only mint/read their OWN code.
    -- Backend contexts (signup trigger, backfills) run with auth.uid()
    -- null and keep working, mirroring the 009 service-role pattern.
    if auth.uid() is not null and auth.uid() <> p_user_id then
        raise exception 'Not authorized to access another user''s data'
            using errcode = '42501';
    end if;

    -- Reuse the existing code when there is one, so a code already shared in a
    -- QR invitation never changes.
    select p.referral_code into v_code
    from public.profiles p
    where p.id = p_user_id;

    if v_code is not null and v_code <> '' then
        return v_code;
    end if;

    loop
        v_code := 'WKND-' || upper(substr(replace(p_user_id::text, '-', ''), 1, 10));
        v_try := v_try + 1;

        exit when not exists (
            select 1 from public.profiles p where p.referral_code = v_code
        );
        exit when v_try > 20; -- deterministic per user; see register F9-R
    end loop;

    update public.profiles
       set referral_code = v_code
     where id = p_user_id;

    return v_code;
end;
$$;

-- ------------------------------------------------------------
-- 9. F11: revoke anon/PUBLIC EXECUTE oracles (catalog-driven)
-- ------------------------------------------------------------
do $$
declare
    r record;
begin
    for r in
        select p.oid::regprocedure::text as sig
        from pg_proc p
        join pg_namespace n on n.oid = p.pronamespace
        where n.nspname = 'public'
          and p.proname in (
            'is_plan_participant', 'is_plan_creator', 'is_plan_public',
            'detect_social_media_in_text'
          )
    loop
        execute format('revoke execute on function %s from public, anon', r.sig);
    end loop;
end $$;

-- ------------------------------------------------------------
-- 10. F13: support-tickets / verification verdicts / notifications /
--     device_tokens self-delete (from 033 / 026 bodies)
-- ------------------------------------------------------------
create or replace function public.validate_support_ticket()
returns trigger as $$
declare
    v_recent integer;
    v_me uuid := new.user_id;
begin
    new.subject := btrim(new.subject);
    new.details := btrim(new.details);
    -- F13: clients always open tickets; resolution is a backend action.
    new.status := 'open';

    if new.category in ('safety', 'scam') then
        new.priority := 'high';
    end if;

    if v_me is not null then
        select count(*) into v_recent
        from public.support_tickets t
        where t.user_id = v_me
          and t.created_at > now() - interval '24 hours';
        if v_recent >= 5 then
            raise exception 'Support ticket rate limit reached';
        end if;
    end if;

    return new;
end;
$$ language plpgsql
set search_path = public, pg_temp;

create or replace function public.protect_verification_verdict()
returns trigger as $$
begin
    -- Only the request's own author may create one.
    if tg_op = 'INSERT' then
        if new.user_id <> auth.uid()
           or new.status is distinct from 'pending' then
            raise exception 'Verification status is assigned by moderation';
        end if;
        -- F13: forged verdict metadata from a client session is discarded;
        -- the service-role moderation pipeline (auth.uid() null) supplies
        -- the real values.
        if auth.uid() is not null then
            new.confidence_score := null;
            new.detection_signals := '{}'::jsonb;
            new.reviewed_by := null;
            new.reviewed_at := null;
        end if;
    else
        if new.status is distinct from old.status
           or new.confidence_score is distinct from old.confidence_score
           or new.detection_signals is distinct from old.detection_signals
           or new.reviewed_by is distinct from old.reviewed_by
           or new.reviewed_at is distinct from old.reviewed_at then
            -- Unchanged by an authenticated caller = no-op, which keeps the
            -- moderation pipeline (service role, auth.uid() null) working.
            if auth.uid() is not null then
                raise exception 'Verification status is assigned by moderation';
            end if;
        end if;
    end if;

    return new;
end;
$$ language plpgsql
set search_path = public, pg_temp;

create or replace function public.protect_notification_content()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
    -- Owners may flip is_read on their own notifications; rewriting the
    -- sender-controlled content (e.g. forging a 'safety_alert') is denied.
    if auth.uid() is not null
       and (new.type is distinct from old.type
            or new.title is distinct from old.title
            or new.body is distinct from old.body
            or new.user_id is distinct from old.user_id) then
        raise exception 'Notification content is assigned by the server'
            using errcode = '42501';
    end if;
    return new;
end;
$$;

drop trigger if exists on_notification_content_protected on public.notifications;
create trigger on_notification_content_protected
    before update on public.notifications
    for each row
    execute function public.protect_notification_content();

revoke execute on function public.protect_notification_content() from public, anon, authenticated;

drop policy if exists "Users can delete their own device tokens" on public.device_tokens;
create policy "Users can delete their own device tokens"
    on public.device_tokens
    for delete
    to authenticated
    using ((select auth.uid())::text = user_id::text);

-- ------------------------------------------------------------
-- 11. F15: recovery-code hashes are RPC-only
-- ------------------------------------------------------------
revoke select on public.mfa_recovery_codes from authenticated;

-- ------------------------------------------------------------
-- 12. Fail closed if any 046 finding returns
-- ------------------------------------------------------------
do $$
declare
    v_col text;
begin
    foreach v_col in array array['date_of_birth', 'referral_code'] loop
        if has_column_privilege('authenticated', 'public.profiles', v_col, 'SELECT') then
            raise exception '046 not fixed: authenticated can SELECT profiles.%', v_col;
        end if;
    end loop;

    -- Table-level (not column-level) privilege checks: column grants live
    -- in pg_attribute.attacl and must not trip these assertions.
    foreach v_col in array array['likes', 'reports', 'referrals', 'ad_impressions', 'ad_clicks', 'ad_events'] loop
        if exists (
            select 1
            from pg_class c
            cross join lateral aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
            where c.oid = ('public.' || v_col)::regclass
              and a.grantee = 'authenticated'::regrole
              and a.privilege_type = 'INSERT'
        ) then
            raise exception '046 not fixed: authenticated still has direct INSERT on %', v_col;
        end if;
    end loop;

    if exists (
        select 1
        from pg_class c
        cross join lateral aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
        where c.oid = 'public.messages'::regclass
          and a.grantee = 'authenticated'::regrole
          and a.privilege_type = 'UPDATE'
    ) then
        raise exception '046 not fixed: authenticated still has table-level UPDATE on messages';
    end if;

    if not exists (
        select 1 from pg_indexes
        where schemaname = 'public'
          and indexname = 'profile_photos_storage_path_unique'
    ) then
        raise exception '046 not fixed: storage_path uniqueness index missing';
    end if;

    if not exists (
        select 1 from pg_policies
        where schemaname = 'public'
          and tablename = 'profiles'
          and policyname = 'profiles are visible to authenticated users'
          and qual like '%can_view_profile_media%'
    ) then
        raise exception '046 not fixed: profiles SELECT policy is not state-aware';
    end if;

    if exists (
        select 1 from pg_policies
        where schemaname = 'storage'
          and tablename = 'objects'
          and policyname = 'Users can read approved profile photos'
          and ('anon' = any(roles) or 'public' = any(roles))
    ) then
        raise exception '046 not fixed: storage read policy is not authenticated-only';
    end if;

    if has_function_privilege('anon', 'public.get_my_profile_fields()', 'EXECUTE') then
        raise exception '046 not fixed: anon can execute get_my_profile_fields';
    end if;

    if has_table_privilege('authenticated', 'public.mfa_recovery_codes', 'SELECT') then
        raise exception '046 not fixed: authenticated can SELECT mfa_recovery_codes directly';
    end if;

    -- service_role must retain its backend writes.
    if not has_table_privilege('service_role', 'public.likes', 'INSERT') then
        raise exception '046 over-revoked: service_role lost INSERT on likes';
    end if;
end $$;

-- ============================================================
-- END OF MIGRATION 046
-- ============================================================
