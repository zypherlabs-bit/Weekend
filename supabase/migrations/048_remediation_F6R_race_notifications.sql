-- Migration: 048_remediation_F6R_race_notifications.sql
-- ============================================================
-- Closes documented residuals (SECURITY_RISK_REGISTER.md F6-R, F12) and
-- fixes three real defects found during the Tinder comparison audit:
--
--   P1-1  `referrals_updated_at` (003) calls `update_updated_at()` which sets
--         `new.updated_at`, but `public.referrals` has NO `updated_at` column.
--         Every mutual match that credits a pending referral runs
--         `update referrals set status='successful'` inside `check_mutual_like`,
--         which fires this trigger and raises
--         `record "new" has no field "updated_at"`, aborting the ENTIRE
--         like/match transaction (match silently lost + client error).
--         -> drop the broken trigger.
--
--   P1-2  A stale `on_like_insert` trigger (003) was never removed when 010
--         added `on_like_created`, so `check_mutual_like` ran TWICE per like.
--         -> drop the stale duplicate; `on_like_created` is canonical.
--
--   P1-3  Mutual-like "new_match" notifications were dropped by the 028/032
--         `check_mutual_like` rewrites, and `notify_on_like` returns early
--         when a match exists (expecting the old notification inserts). A
--         match therefore produced no notification at all.
--         -> `notify_on_like` now emits the two `new_match` rows itself when
--            a match exists, honouring `notify_new_match`.
--
--   P1-4  Concurrent reciprocal likes could each miss the other's like and
--         create no match (TOCTOU in `check_mutual_like`).
--         -> serialize per-pair like writes in `record_like` with an
--            advisory lock keyed on the ordered pair, and add a UNIQUE index
--            on `conversations.match_id` as defence-in-depth.
--
--   P1-5  F6-R: a deleted/banned CALLER could still browse via
--         `get_nearby_profiles`; and `get_received_likes` surfaced likes from
--         currently-banned accounts.
--         -> add `caller_account_blocked(p_user_id)` guard to the nearby RPC
--            and exclude `auth_user_state` members from received likes.
--
--   P2-6  F12: `authenticated` retained default TRUNCATE/REFERENCES/TRIGGER
--         grants on public tables (theoretical; PostgREST does not expose
--         DDL). -> catalog-driven revoke on all public tables.
--
--   P2-7  Per-category notification preferences (037) were never enforced.
--         -> `notify_on_like` / `notify_on_message` now consult them via the
--            new `user_wants_notification` helper.
--
-- This migration is forward-only and additive. No table row is read, changed
-- or deleted, and no RLS policy or grant is loosened.
-- ============================================================

-- ============================================================
-- 1. Remove the two stale/broken triggers
-- ============================================================
-- 1a. Duplicate mutual-like trigger (003) superseded by on_like_created (010).
drop trigger if exists on_like_insert on public.likes;

-- 1b. Trigger referencing a non-existent referrals.updated_at column (003).
drop trigger if exists referrals_updated_at on public.referrals;

-- ============================================================
-- 2. Notification preference helper (internal; SECURITY DEFINER triggers only)
-- ============================================================
create or replace function public.user_wants_notification(
    p_user uuid,
    p_category text
)
returns boolean
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
    v_flag boolean;
begin
    select case p_category
        when 'new_match'   then us.notify_new_match
        when 'new_like'    then us.notify_new_like
        when 'super_like'  then us.notify_super_like
        when 'new_message' then us.notify_new_message
        else true
    end into v_flag
    from public.user_settings us
    where us.user_id = p_user;

    -- Missing settings row (should not happen; handle_new_user creates one)
    -- defaults to enabled, matching the client's own default.
    return coalesce(v_flag, true);
end;
$$;

revoke all on function public.user_wants_notification(uuid, text)
    from public, anon, authenticated;
grant execute on function public.user_wants_notification(uuid, text)
    to service_role;

-- ============================================================
-- 3. notify_on_like: restore new_match + honour preferences
-- ============================================================
create or replace function public.notify_on_like()
returns trigger as $$
declare
    v_match_id uuid;
begin
    -- A mutual like produces a match (check_mutual_like runs first, under
    -- on_like_created). Notify BOTH users; this restores the new_match
    -- notification dropped by the 028/032 rewrites.
    select m.id into v_match_id
    from public.matches m
    where (m.user_a_id, m.user_b_id) in (
        (least(new.liker_id, new.liked_id), greatest(new.liker_id, new.liked_id))
    )
    limit 1;

    if v_match_id is not null then
        insert into public.notifications (user_id, type, title, body, data)
        select u.uid,
               'new_match',
               'It''s a match!',
               'You have a new match. Say hi!',
               jsonb_build_object(
                   'match_id', v_match_id,
                   'other_user',
                   case when u.uid = new.liker_id then new.liked_id else new.liker_id end
               )
        from (values (new.liker_id), (new.liked_id)) as u(uid)
        where public.user_wants_notification(u.uid, 'new_match');
        return new;
    end if;

    -- One-sided like -> notify the liked user only.
    if exists (
        select 1 from public.blocks b
        where (b.blocker_id = new.liked_id and b.blocked_id = new.liker_id)
           or (b.blocker_id = new.liker_id and b.blocked_id = new.liked_id)
    ) then
        return new;
    end if;

    if not public.user_wants_notification(
        new.liked_id,
        case when new.is_stand_out then 'super_like' else 'new_like' end
    ) then
        return new;
    end if;

    insert into public.notifications (user_id, type, title, body, data)
    values (
        new.liked_id,
        'new_like',
        'Someone liked you',
        case when new.is_stand_out
             then 'Someone stood out for you. See who.'
             else 'Someone liked your profile.'
        end,
        jsonb_build_object(
            'payload', jsonb_build_object(
                'type', 'new_like',
                'user_id', new.liker_id,
                'is_stand_out', new.is_stand_out
            )
        )
    );

    return new;
end;
$$ language plpgsql security definer
set search_path = public, pg_temp;

-- ============================================================
-- 4. notify_on_message: honour notify_new_message
-- ============================================================
create or replace function public.notify_on_message()
returns trigger as $$
declare
    v_other uuid;
    v_match_id uuid;
begin
    select cm.user_id into v_other
    from public.conversation_members cm
    where cm.conversation_id = new.conversation_id
      and cm.user_id <> new.sender_id
    limit 1;

    if v_other is null then
        return new;
    end if;

    select c.match_id into v_match_id
    from public.conversations c
    where c.id = new.conversation_id
    limit 1;

    -- A block that lands while a message is in flight should not produce a
    -- notification that leads back to a conversation that no longer exists.
    if exists (
        select 1 from public.blocks b
        where (b.blocker_id = new.sender_id and b.blocked_id = v_other)
           or (b.blocker_id = v_other and b.blocked_id = new.sender_id)
    ) then
        return new;
    end if;

    if not public.user_wants_notification(v_other, 'new_message') then
        return new;
    end if;

    insert into public.notifications (user_id, type, title, body, data)
    values (
        v_other,
        'new_message',
        'New message',
        coalesce(left(new.text, 80), 'You have a new message'),
        jsonb_build_object(
            'conversation_id', new.conversation_id,
            'match_id', v_match_id,
            'message_id', new.id,
            'sender', new.sender_id
        )
    );

    return new;
end;
$$ language plpgsql security definer
set search_path = public, pg_temp;

-- ============================================================
-- 4b. check_mutual_like: credit a referral for EITHER participant
-- ============================================================
-- The 028/032 rewrites narrowed referral crediting to
-- `referee_id = new.liked_id`, so a referral only ever credited when the
-- referee happened to be the LIKED user in the final (match-creating) like -
-- a coin flip. 010 credited either participant. Restore that, so a referred
-- user is credited when they match, regardless of who liked second.
create or replace function public.check_mutual_like()
returns trigger as $$
declare
    existing_like record;
    existing_match record;
    match_id uuid;
    v_a_gender text;
    v_b_gender text;
    v_initiator uuid;
begin
    if not (public.is_adult_user(new.liker_id)
            and public.is_adult_user(new.liked_id)) then
        raise exception 'Only verified adults can match on Weekend.'
            using errcode = 'check_violation';
    end if;

    select * into existing_like
    from public.likes
    where liker_id = new.liked_id and liked_id = new.liker_id;

    if existing_like.id is not null then
        select * into existing_match
        from public.matches
        where (user_a_id = new.liker_id and user_b_id = new.liked_id)
           or (user_a_id = new.liked_id and user_b_id = new.liker_id);

        if existing_match.id is not null then
            -- REMATCH: reopen a window ONLY when the previous one expired
            -- (or never existed) with zero messages, and never twice in
            -- 7 days. The existing conversation (if any) is preserved so no
            -- history is lost by a re-open.
            select mm.id into match_id
            from public.matches mm
            where mm.id = existing_match.id
              and (mm.expires_at is null or mm.expires_at <= now())
              and not exists (
                  select 1 from public.conversations cs
                  join public.messages msg on msg.conversation_id = cs.id
                  where cs.match_id = mm.id
              )
              and (mm.rematched_at is null
                   or mm.rematched_at < now() - interval '7 days')
            limit 1;

            if match_id is not null then
                -- recompute the initiation rule at reopen time
                select pr.gender into v_a_gender
                from public.profiles pr
                where pr.id = least(new.liker_id, new.liked_id);
                select pr.gender into v_b_gender
                from public.profiles pr
                where pr.id = greatest(new.liker_id, new.liked_id);

                v_initiator := case
                    when v_a_gender in ('Man', 'Woman')
                     and v_b_gender in ('Man', 'Woman')
                     and v_a_gender <> v_b_gender
                    then (case when v_a_gender = 'Woman'
                               then least(new.liker_id, new.liked_id)
                               else greatest(new.liker_id, new.liked_id)
                          end)
                    else null
                end;

                update public.matches
                   set expires_at = now() + interval '24 hours',
                       initiator_id = v_initiator,
                       extended_a_by = false,
                       extended_b_by = false,
                       rematch_count = rematch_count + 1,
                       rematched_at = now(),
                       window_opened_at = now()
                 where id = match_id;
            end if;

        else
            -- New match: order the pair, compute the initiator, open the
            -- 24-hour initiation window and create the conversation.
            if new.liker_id < new.liked_id then
                match_id := gen_random_uuid();
                insert into public.matches (id, user_a_id, user_b_id, created_at)
                values (match_id, new.liker_id, new.liked_id, now());
            else
                match_id := gen_random_uuid();
                insert into public.matches (id, user_a_id, user_b_id, created_at)
                values (match_id, new.liked_id, new.liker_id, now());
            end if;

            select pr.gender into v_a_gender
            from public.profiles pr
            where pr.id = least(new.liker_id, new.liked_id);
            select pr.gender into v_b_gender
            from public.profiles pr
            where pr.id = greatest(new.liker_id, new.liked_id);

            v_initiator := case
                when v_a_gender in ('Man', 'Woman')
                 and v_b_gender in ('Man', 'Woman')
                 and v_a_gender <> v_b_gender
                then (case when v_a_gender = 'Woman'
                           then least(new.liker_id, new.liked_id)
                           else greatest(new.liker_id, new.liked_id)
                      end)
                else null
            end;

            update public.matches
               set initiator_id = v_initiator,
                   expires_at = now() + interval '24 hours',
                   window_opened_at = now()
             where id = match_id;

            insert into public.conversations (id, match_id, created_at, updated_at)
            values (gen_random_uuid(), match_id, now(), now())
            returning id into match_id;

            insert into public.conversation_members (conversation_id, user_id, joined_at)
            values (match_id, new.liker_id, now());
            insert into public.conversation_members (conversation_id, user_id, joined_at)
            values (match_id, new.liked_id, now());

            -- 048: credit a pending referral for EITHER participant (010
            -- behaviour), never just the liked user.
            insert into public.referral_events (referral_id, event_type, created_at)
            select r.id, 'successful', now()
            from public.referrals r
            where r.status = 'pending'
              and (r.referee_id = new.liked_id or r.referee_id = new.liker_id)
            on conflict do nothing;

            update public.referrals
            set status = 'successful',
                credited_at = now()
            where status = 'pending'
              and (referee_id = new.liked_id or referee_id = new.liker_id);
        end if;
    end if;

    return new;
end;
$$ language plpgsql security definer
set search_path = public, pg_temp;

-- ============================================================
-- 5. record_like: serialize per-pair writes (P1-4 race fix)
-- ============================================================
create or replace function public.record_like(
    p_target_id uuid,
    p_is_stand_out boolean default false,
    p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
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

    -- Serialize like writes for this ordered pair. Two concurrent reciprocal
    -- likes would otherwise both run check_mutual_like before the other's row
    -- is visible and both skip match creation (TOCTOU). Holding an advisory
    -- lock across the insert lets the second writer observe the first's
    -- committed like and create the match. Keyed on the ordered pair so
    -- unrelated likes never contend.
    perform pg_advisory_xact_lock(hashtextextended(
        least(v_me::text, p_target_id::text) || ':' ||
        greatest(v_me::text, p_target_id::text),
        0
    ));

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
$$;

revoke all on function public.record_like(uuid, boolean, text) from public, anon;
grant execute on function public.record_like(uuid, boolean, text) to authenticated;

-- ============================================================
-- 6. get_nearby_profiles: banned/deleted CALLER cannot browse (F6-R)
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
returns table (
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
    v_limit integer := least(greatest(coalesce(p_limit, 20), 1), 50);
    v_offset integer := greatest(coalesce(p_offset, 0), 0);
    v_gender_set boolean := coalesce(cardinality(p_preferred_genders), 0) > 0;
    v_mode text := coalesce(p_discovery_mode, 'nearby');
    v_enforce_distance boolean := v_mode not in ('global', 'crossed_paths');
begin
    perform public.assert_self(p_user_id);

    -- F6-R: a deleted or currently-banned caller may not browse at all,
    -- matching search_profiles / get_profiles_by_city / get_distance_to_user.
    if public.caller_account_blocked(p_user_id) then
        raise exception 'Account unavailable' using errcode = '42501';
    end if;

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
$$;

revoke all on function public.get_nearby_profiles(
    uuid, integer, integer, double precision, text[], integer, integer, text, integer
) from public, anon;
grant execute on function public.get_nearby_profiles(
    uuid, integer, integer, double precision, text[], integer, integer, text, integer
) to authenticated;

comment on function public.get_nearby_profiles(
    uuid, integer, integer, double precision, text[], integer, integer, text, integer
) is 'Nearby discovery. Excludes deleted/banned accounts and rejects banned callers (048).';

-- ============================================================
-- 7. get_received_likes: exclude deleted AND currently-banned likers (F6-R)
-- ============================================================
create or replace function public.get_received_likes(
    p_limit integer default 50,
    p_offset integer default 0
)
returns table (
    like_id uuid,
    other_user_id uuid,
    display_name text,
    age integer,
    gender text,
    bio text,
    city text,
    relationship_intent text,
    primary_photo_path text,
    is_stand_out boolean,
    liked_at timestamptz,
    is_photo_verified boolean,
    trust_score integer,
    note text,
    priority_weight smallint
)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_me uuid := auth.uid();
begin
    if v_me is null then
        raise exception 'Not authenticated';
    end if;

    p_limit := least(coalesce(p_limit, 50), 100);
    p_offset := greatest(coalesce(p_offset, 0), 0);

    return query
    select
        l.id,
        p.id,
        p.display_name,
        case when p.date_of_birth is not null
             then date_part('years', age(p.date_of_birth))::int
             else null end,
        p.gender,
        p.bio,
        p.city,
        p.relationship_intent,
        (select pp.storage_path
           from public.profile_photos pp
          where pp.user_id = p.id
            and pp.moderation_status = 'approved'
          order by pp.is_primary desc, pp.sort_order asc, pp.created_at asc
          limit 1),
        l.is_stand_out,
        l.created_at,
        p.is_photo_verified,
        p.trust_score,
        l.note,
        l.priority_weight
    from public.likes l
    join public.profiles p on p.id = l.liker_id
    where l.liked_id = v_me
      -- Mutual likes are matches, not received likes.
      and not exists (
          select 1 from public.matches m
          where (m.user_a_id, m.user_b_id) in (
              (least(v_me, p.id), greatest(v_me, p.id))
          )
      )
      -- A pass means you declined and it should not resurface.
      and not exists (
          select 1 from public.passes ps
          where ps.user_id = v_me and ps.target_id = p.id
      )
      and not exists (
          select 1 from public.blocks b
          where (b.blocker_id = v_me and b.blocked_id = p.id)
             or (b.blocker_id = p.id and b.blocked_id = v_me)
      )
      -- 048/F6-R: a deleted OR currently-banned liker must not surface.
      -- auth_user_state (041) already only contains those two states.
      and not exists (
          select 1 from public.auth_user_state s
          where s.user_id = p.id
      )
    order by l.is_stand_out desc,
             l.priority_weight desc,
             l.created_at desc
    limit p_limit offset p_offset;
end;
$$;

revoke all on function public.get_received_likes(integer, integer) from public, anon;
grant execute on function public.get_received_likes(integer, integer) to authenticated;

-- ============================================================
-- 8. UNIQUE index on conversations.match_id (defence-in-depth)
-- ============================================================
do $$
declare
    v_dupes integer;
begin
    select count(*) into v_dupes from (
        select match_id from public.conversations
        group by match_id having count(*) > 1
    ) d;
    if v_dupes > 0 then
        raise exception '048: % duplicate conversation rows exist; reconcile before applying the unique index', v_dupes;
    end if;
end $$;

create unique index if not exists conversations_match_id_unique
    on public.conversations (match_id);

-- ============================================================
-- 9. F12: revoke default TRUNCATE/REFERENCES/TRIGGER from public tables
-- ============================================================
do $$
declare
    r record;
begin
    for r in
        select c.relname as tname
        from pg_class c
        join pg_namespace n on n.oid = c.relnamespace
        where n.nspname = 'public'
          and c.relkind in ('r', 'p')
    loop
        execute format(
            'revoke truncate, references, trigger on table public.%I from authenticated, anon, public',
            r.tname
        );
    end loop;
end $$;

-- ============================================================
-- 10. Fail closed if any 048 invariant regresses
-- ============================================================
do $$
begin
    -- The duplicate/broken triggers must be gone.
    if exists (
        select 1 from pg_trigger
        where tgname in ('on_like_insert', 'referrals_updated_at')
          and not tgisinternal
    ) then
        raise exception '048 not fixed: stale trigger still present';
    end if;

    -- record_like must contain the advisory-lock serialization.
    if not exists (
        select 1 from pg_proc
        where proname = 'record_like'
          and prosrc like '%pg_advisory_xact_lock%'
    ) then
        raise exception '048 not fixed: record_like advisory lock missing';
    end if;

    -- get_nearby_profiles must contain the caller-blocked guard.
    if not exists (
        select 1 from pg_proc
        where proname = 'get_nearby_profiles'
          and prosrc like '%caller_account_blocked%'
    ) then
        raise exception '048 not fixed: get_nearby_profiles caller guard missing';
    end if;

    -- The conversations.match_id unique index must exist.
    if not exists (
        select 1 from pg_indexes
        where schemaname = 'public'
          and tablename = 'conversations'
          and indexname = 'conversations_match_id_unique'
    ) then
        raise exception '048 not fixed: conversations.match_id unique index missing';
    end if;
end $$;

-- ============================================================
-- END OF MIGRATION 048
-- ============================================================
