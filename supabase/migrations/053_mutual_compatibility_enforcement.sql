-- ============================================================
-- 053 - Mutual age/gender compatibility enforcement at match time
-- ============================================================
-- STATUS: IMPLEMENTED - NOT YET APPLIED / NOT YET TESTED (no disposable
-- PostgreSQL + PostGIS cluster available in this environment; see
-- LOCATION_MATCHING_CERTIFICATION/UNRESOLVED_ISSUES.md).
--
-- Defect addressed
-- ----------------
-- `check_mutual_like` (migration 048) creates a match on a mutual like without
-- verifying that BOTH users' stored discovery preferences include each other.
-- Result: A could match B even when
--   * A's age is outside B's `preferred_age_min/max`, or
--   * A's gender is not in B's `interested_in`.
-- Discovery (get_nearby_profiles / search_profiles) is directional by design,
-- but a MATCH must be mutual per the documented product rule:
--
--   AgeCompatible(A, B)   = AgeOf(B) IN AgeRange(A) AND AgeOf(A) IN AgeRange(B)
--   GenderCompatible(A,B) = GenderOf(B) IN InterestedIn(A)
--                           AND GenderOf(A) IN InterestedIn(B)
--
-- Design decisions (consistent with the existing product defaults)
-- -----------------------------------------------------------------
--   * `interested_in` empty ('{}') means "all genders" - exactly what the
--     discovery RPCs already do for an empty filter. A missing preference is
--     NOT widened beyond this documented rule.
--   * `preferred_age_min/max`: the STORED value is used. A NULL column falls
--     back to 18 / 120 (matching the discovery RPCs' coalesce). NOTE the schema
--     default for `preferred_age_max` is 65 (migration 001), so a user who never
--     edited their age preference will be age-incompatible with anyone over 65.
--     This is the documented mutual-age rule; if the product intends "unset =
--     any adult", the schema default must be changed to 120 as a separate,
--     owner-approved migration.
--   * A null `date_of_birth` (unknown age) is never auto-compatible.
--   * Gender is read from `profiles.gender` (self-described) and
--     `profiles.interested_in` (self-declared); never inferred from any other
--     attribute.
--   * Likes are NOT rejected: the two like rows remain, so a later preference
--     change can still produce a match via the existing rematch path. This
--     keeps "can A like B?" (directional) separate from "can a match be
--     created?" (mutual), per the compatibility matrix.
--
-- Forward-only and additive. No table row is read, changed or deleted, and no
-- RLS policy, grant, or existing unique constraint is loosened.
-- ============================================================

-- ============================================================
-- 1. ages_compatible(a, b) - mutual age-range compatibility
-- ============================================================
create or replace function public.ages_compatible(p_a uuid, p_b uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
    v_a_age int;
    v_b_age int;
    v_a_min int;
    v_a_max int;
    v_b_min int;
    v_b_max int;
begin
    select date_part('years', age(date_of_birth))::int
      into v_a_age from public.profiles where id = p_a;
    select date_part('years', age(date_of_birth))::int
      into v_b_age from public.profiles where id = p_b;

    -- Unknown age must never be treated as automatically compatible.
    if v_a_age is null or v_b_age is null then
        return false;
    end if;

    -- preferred_age_min/max live on user_settings (001), not on profiles.
    select coalesce(us.preferred_age_min, 18), coalesce(us.preferred_age_max, 120)
      into v_a_min, v_a_max from public.user_settings us where us.user_id = p_a;
    select coalesce(us.preferred_age_min, 18), coalesce(us.preferred_age_max, 120)
      into v_b_min, v_b_max from public.user_settings us where us.user_id = p_b;

    -- No settings row (should not happen for a real user; handle_new_user
    -- creates one) falls back to the documented 18..120 default.
    v_a_min := coalesce(v_a_min, 18);
    v_a_max := coalesce(v_a_max, 120);
    v_b_min := coalesce(v_b_min, 18);
    v_b_max := coalesce(v_b_max, 120);

    return (v_b_age between v_a_min and v_a_max)
       and (v_a_age between v_b_min and v_b_max);
end;
$$;

revoke all on function public.ages_compatible(uuid, uuid)
    from public, anon, authenticated;
-- Internal helper: SECURITY DEFINER, callable only from trusted functions.
-- No direct client grant.

-- ============================================================
-- 2. genders_compatible(a, b) - mutual interested_in compatibility
-- ============================================================
create or replace function public.genders_compatible(p_a uuid, p_b uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
    v_a_gender text;
    v_b_gender text;
    v_a_interested text[];
    v_b_interested text[];
    v_a_wants_b boolean;
    v_b_wants_a boolean;
begin
    select gender, interested_in
      into v_a_gender, v_a_interested
      from public.profiles where id = p_a;
    select gender, interested_in
      into v_b_gender, v_b_interested
      from public.profiles where id = p_b;

    -- Empty interested_in means "all genders" (documented product rule).
    v_a_wants_b := (v_a_interested is null or cardinality(v_a_interested) = 0)
                    or (v_b_gender is not null and v_b_gender = any(v_a_interested));
    v_b_wants_a := (v_b_interested is null or cardinality(v_b_interested) = 0)
                    or (v_a_gender is not null and v_a_gender = any(v_b_interested));

    return coalesce(v_a_wants_b, false) and coalesce(v_b_wants_a, false);
end;
$$;

revoke all on function public.genders_compatible(uuid, uuid)
    from public, anon, authenticated;

-- ============================================================
-- 3. check_mutual_like - gate new match on mutual compatibility
-- ============================================================
-- Only the NEW-match branch changes. The REMATCH branch is intentionally left
-- untouched: a rematch only reopens a previously-valid match, so re-running the
-- compatibility gate there would block a legitimate reopen if a preference
-- changed and then changed back. The gate is enforced on the first creation.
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
            -- REMATCH: unchanged from 048.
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
            -- NEW MATCH: enforce mutual age AND gender compatibility before
            -- creating the match. The like rows remain so a later preference
            -- change can still match via the rematch path.
            if not public.ages_compatible(new.liker_id, new.liked_id)
               or not public.genders_compatible(new.liker_id, new.liked_id) then
                return new;  -- no match; likes are preserved
            end if;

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
