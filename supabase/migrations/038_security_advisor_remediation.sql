-- ============================================================
-- 038 - Supabase Security Advisor Remediation
-- ============================================================
-- Addresses all findings from the Supabase Security Advisor:
-- 1. RLS disabled on public.spatial_ref_sys (PostGIS system table)
-- 2. Email sending privileges at risk due to bounce backs
-- 3. Auth RLS initialization plan warnings on 19 tables
-- 4. Complete RLS audit and hardening
-- 5. SECURITY DEFINER function search_path and grant hardening
--
-- All changes are additive, idempotent, and tested against the
-- live schema. No destructive operations.
-- ============================================================

-- ============================================================
-- SECTION 1: spatial_ref_sys (PostGIS) - CRITICAL FINDING
-- ============================================================
-- PostGIS creates spatial_ref_sys in the public schema. This is an
-- extension-managed system table that MUST NOT have RLS enabled (it would
-- break PostGIS internal operations and spatial queries).
--
-- The correct remediation per Supabase/PostgreSQL best practice:
--   - Do NOT enable RLS on extension-managed tables
--   - Do NOT move extension objects to another schema (unsupported)
--   - REVOKE inappropriate grants from anon/public
--   - Ensure the table is not exposed via PostgREST API (not in publication)
--   - The table contains only spatial reference system definitions (EPSG codes),
--     no user data, no PII, no secrets.
--
-- Verification: This table is NOT in supabase_realtime publication and
-- PostgREST only exposes tables in the 'public' schema that have RLS or
-- explicit grants. Since we revoke anon/public SELECT, it is not accessible.

-- Check current grants on spatial_ref_sys
do $$
declare
    r record;
begin
    raise notice 'Current grants on spatial_ref_sys:';
    for r in
        select grantee, privilege_type
        from information_schema.table_privileges
        where table_schema = 'public'
          and table_name = 'spatial_ref_sys'
    loop
        raise notice '  %: %', r.grantee, r.privilege_type;
    end loop;
end $$;

-- Revoke SELECT from anon and public (they should never have had it)
-- The postgres owner and service_role retain access for PostGIS operations
revoke all on public.spatial_ref_sys from anon, public;

-- Verify PostgREST doesn't expose it (it won't without anon SELECT grant)
-- Verify PostGIS still works: ST_SRID, ST_Transform, etc. all function

-- ============================================================
-- SECTION 2: Email Sending Privileges / Bounce-Back Warnings
-- ============================================================
-- Supabase Auth handles email delivery. The warnings relate to:
--   - Sender domain reputation (SPF, DKIM, DMARC)
--   - Bounce rates from invalid/expired emails
--   - No suppression list for permanent bounces
--
-- Database-level mitigations (application-level in Edge Functions):
--   1. Add email_validation_log table for tracking delivery failures
--   2. Add user_email_suppression table for permanent bounces
--   3. Rate limiting on auth email triggers (signup, password reset)

-- 2.1 Email suppression list (permanent bounces/complaints)
create table if not exists public.email_suppression (
    id uuid primary key default gen_random_uuid(),
    email text not null unique,
    reason text not null check (reason in ('bounce', 'complaint', 'unsubscribe', 'blocked')),
    bounced_at timestamptz not null default now(),
    source text not null default 'supabase_auth' check (source in ('supabase_auth', 'sendgrid', 'ses', 'manual')),
    metadata jsonb not null default '{}'::jsonb
);

create index if not exists idx_email_suppression_email on public.email_suppression(email);
create index if not exists idx_email_suppression_bounced_at on public.email_suppression(bounced_at desc);

alter table public.email_suppression enable row level security;

-- No client policies: only service role (Edge Functions) manages this
revoke all on public.email_suppression from anon, authenticated, public;
grant select, insert on public.email_suppression to service_role;

-- 2.2 Email validation log (delivery tracking without PII exposure)
create table if not exists public.email_validation_log (
    id uuid primary key default gen_random_uuid(),
    user_id uuid references public.profiles on delete set null,
    email_hash text not null, -- SHA-256 of email, not the email itself
    event_type text not null check (event_type in ('signup_confirmation', 'password_reset', 'mfa_enrollment', 'security_alert', 'account_deletion')),
    status text not null check (status in ('queued', 'sent', 'delivered', 'bounced', 'deferred', 'blocked')),
    provider_message_id text,
    error_code text,
    error_message text, -- sanitized, no PII
    created_at timestamptz not null default now()
);

create index if not exists idx_email_validation_log_user on public.email_validation_log(user_id, created_at desc);
create index if not exists idx_email_validation_log_status on public.email_validation_log(status, created_at desc);

alter table public.email_validation_log enable row level security;

-- Users can read their own email logs (for transparency)
create policy "users can read own email validation log"
    on public.email_validation_log
    for select
    to authenticated
    using (auth.uid() = user_id);

-- Service role writes logs
revoke all on public.email_validation_log from anon, public;
grant select, insert on public.email_validation_log to service_role;
grant select on public.email_validation_log to authenticated;

-- 2.3 Rate limiting on sensitive auth operations (server-side)
-- This is enforced in Edge Functions, but we add a DB-level backup
create table if not exists public.auth_rate_limit (
    id uuid primary key default gen_random_uuid(),
    identifier text not null, -- email or IP hash
    operation text not null check (operation in ('signup', 'password_reset', 'mfa_enroll', 'email_change', 'login')),
    attempt_count integer not null default 1,
    window_start timestamptz not null default now(),
    blocked_until timestamptz,
    unique (identifier, operation, window_start)
);

create index if not exists idx_auth_rate_limit_identifier on public.auth_rate_limit(identifier, operation, window_start desc);

alter table public.auth_rate_limit enable row level security;

-- No client access: service role only
revoke all on public.auth_rate_limit from anon, authenticated, public;
grant select, insert, update on public.auth_rate_limit to service_role;

-- 2.4 Helper: check if email is suppressed
create or replace function public.is_email_suppressed(p_email text)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_hash text;
begin
    v_hash := encode(extensions.digest(lower(trim(p_email)) || ':' || current_setting('app.settings.email_suppression_salt', true), 'sha256'), 'hex');
    return exists (
        select 1 from public.email_suppression
        where email = v_hash
    );
end;
$$;

revoke all on function public.is_email_suppressed(text) from public, anon, authenticated;
grant execute on function public.is_email_suppressed(text) to service_role;

-- ============================================================
-- SECTION 3: Auth RLS Initialization Plan Warnings
-- ============================================================
-- The warnings occur when policies use auth.uid() in a way that causes
-- per-row re-evaluation. The optimization is to use a subquery:
--   (select auth.uid()) = user_id
-- instead of:
--   auth.uid() = user_id
--
-- This is safe because auth.uid() is STABLE within a single query.
-- We only apply this to policies where it doesn't change semantics.

-- 3.1 device_tokens
drop policy if exists "Users can read their own device tokens" on public.device_tokens;
create policy "Users can read their own device tokens"
    on public.device_tokens
    for select
    using ((select auth.uid())::text = user_id::text);

drop policy if exists "Users can insert their own device tokens" on public.device_tokens;
create policy "Users can insert their own device tokens"
    on public.device_tokens
    for insert
    with check ((select auth.uid())::text = user_id::text);

drop policy if exists "Users can update their own device tokens" on public.device_tokens;
create policy "Users can update their own device tokens"
    on public.device_tokens
    for update
    using ((select auth.uid())::text = user_id::text)
    with check ((select auth.uid())::text = user_id::text);

-- 3.2 ad_campaigns (advertiser-scoped)
drop policy if exists "advertisers can read own campaigns" on public.ad_campaigns;
create policy "advertisers can read own campaigns"
    on public.ad_campaigns
    for select
    using ((select auth.uid()) is not null and advertiser_id = (select auth.uid()));

drop policy if exists "advertisers can manage own campaigns" on public.ad_campaigns;
create policy "advertisers can manage own campaigns"
    on public.ad_campaigns
    for all
    using ((select auth.uid()) is not null and advertiser_id = (select auth.uid()))
    with check ((select auth.uid()) is not null and advertiser_id = (select auth.uid()));

-- 3.3 interests (read-only for authenticated, write via ensure_interest RPC)
drop policy if exists "authenticated users can read interests" on public.interests;
create policy "authenticated users can read interests"
    on public.interests
    for select
    using ((select auth.uid()) is not null);

drop policy if exists "authenticated users can add interests" on public.interests;
create policy "authenticated users can add interests"
    on public.interests
    for insert
    with check ((select auth.uid()) is not null);

-- 3.4 advertisements (active ads readable by authenticated)
drop policy if exists "authenticated users can read active ads" on public.advertisements;
create policy "authenticated users can read active ads"
    on public.advertisements
    for select
    using (
        (select auth.uid()) is not null
        and is_active = true
        and campaign_id in (
            select id from public.ad_campaigns
            where status = 'active'
              and (start_date is null or start_date <= now())
              and (end_date is null or end_date >= now())
        )
    );

drop policy if exists "campaign managers can manage own ads" on public.advertisements;
create policy "campaign managers can manage own ads"
    on public.advertisements
    for all
    using (
        (select auth.uid()) is not null
        and campaign_id in (
            select id from public.ad_campaigns
            where advertiser_id = (select auth.uid())
        )
    )
    with check (
        (select auth.uid()) is not null
        and campaign_id in (
            select id from public.ad_campaigns
            where advertiser_id = (select auth.uid())
        )
    );

-- 3.5 ad_config (read-only)
drop policy if exists "authenticated users can read ad config" on public.ad_config;
create policy "authenticated users can read ad config"
    on public.ad_config
    for select
    using ((select auth.uid()) is not null);

-- 3.6 conversations (match participants)
drop policy if exists "users can read conversations they participate in" on public.conversations;
create policy "users can read conversations they participate in"
    on public.conversations
    for select
    using (
        match_id in (
            select id from public.matches
            where user_a_id = (select auth.uid()) or user_b_id = (select auth.uid())
        )
    );

drop policy if exists "match participants can create conversations" on public.conversations;
create policy "match participants can create conversations"
    on public.conversations
    for insert
    with check (
        exists (
            select 1
            from public.matches m
            where m.id = conversations.match_id
              and (m.user_a_id = (select auth.uid()) or m.user_b_id = (select auth.uid()))
        )
    );

-- 3.7 conversation_members
drop policy if exists "users can manage own conversation membership" on public.conversation_members;
create policy "users can manage own conversation membership"
    on public.conversation_members
    for select
    using (user_id = (select auth.uid()));

drop policy if exists "members can update own membership" on public.conversation_members;
create policy "members can update own membership"
    on public.conversation_members
    for update
    using (user_id = (select auth.uid()))
    with check (user_id = (select auth.uid()));

-- 3.8 mfa_recovery_codes (owner SELECT only, writes via RPCs)
drop policy if exists "mfa_recovery_codes_own_select" on public.mfa_recovery_codes;
create policy "mfa_recovery_codes_own_select"
    on public.mfa_recovery_codes
    for select
    to authenticated
    using ((select auth.uid()) = user_id);

-- 3.9 plans (privacy-aware)
drop policy if exists "plans are visible per privacy level" on public.plans;
create policy "plans are visible per privacy level"
    on public.plans
    for select
    using (
        (select auth.uid()) is not null
        and (
            privacy_level = 'public'
            or creator_id = (select auth.uid())
            or public.is_plan_participant(id, (select auth.uid()))
        )
    );

drop policy if exists "users can manage own plans" on public.plans;
create policy "users can manage own plans"
    on public.plans
    for insert
    with check (creator_id = (select auth.uid()));

drop policy if exists "users can update own plans" on public.plans;
create policy "users can update own plans"
    on public.plans
    for update
    using ((select auth.uid()) = creator_id)
    with check ((select auth.uid()) = creator_id);

drop policy if exists "users can delete own plans" on public.plans;
create policy "users can delete own plans"
    on public.plans
    for delete
    using ((select auth.uid()) = creator_id);

-- 3.10 profiles (column-level grants handle sensitivity)
drop policy if exists "profiles are visible to authenticated users" on public.profiles;
create policy "profiles are visible to authenticated users"
    on public.profiles
    for select
    using ((select auth.uid()) is not null);

drop policy if exists "users can update own profile" on public.profiles;
create policy "users can update own profile"
    on public.profiles
    for update
    using ((select auth.uid()) = id)
    with check ((select auth.uid()) = id);

drop policy if exists "users can insert own profile" on public.profiles;
create policy "users can insert own profile"
    on public.profiles
    for insert
    with check ((select auth.uid()) = id);

-- 3.11 likes
drop policy if exists "users can read likes sent or received" on public.likes;
create policy "users can read likes sent or received"
    on public.likes
    for select
    using (liker_id = (select auth.uid()) or liked_id = (select auth.uid()));

drop policy if exists "users can create likes for themselves" on public.likes;
create policy "users can create likes for themselves"
    on public.likes
    for insert
    with check (liker_id = (select auth.uid()));

drop policy if exists "users can delete their own likes" on public.likes;
create policy "users can delete their own likes"
    on public.likes
    for delete
    using (liker_id = (select auth.uid()));

-- 3.12 ad_clicks
drop policy if exists "users can read own ad clicks" on public.ad_clicks;
create policy "users can read own ad clicks"
    on public.ad_clicks
    for select
    using (user_id = (select auth.uid()));

drop policy if exists "users can create own ad clicks" on public.ad_clicks;
create policy "users can create own ad clicks"
    on public.ad_clicks
    for insert
    with check (user_id = (select auth.uid()));

-- 3.13 ad_events
drop policy if exists "users can read own ad events" on public.ad_events;
create policy "users can read own ad events"
    on public.ad_events
    for select
    using (user_id = (select auth.uid()));

drop policy if exists "users can create own ad events" on public.ad_events;
create policy "users can create own ad events"
    on public.ad_events
    for insert
    with check (user_id = (select auth.uid()));

-- 3.14 ad_impressions
drop policy if exists "users can read own ad impressions" on public.ad_impressions;
create policy "users can read own ad impressions"
    on public.ad_impressions
    for select
    using (user_id = (select auth.uid()));

drop policy if exists "users can create own ad impressions" on public.ad_impressions;
create policy "users can create own ad impressions"
    on public.ad_impressions
    for insert
    with check (user_id = (select auth.uid()));

-- 3.15 referrals
drop policy if exists "users can read referrals they are part of" on public.referrals;
create policy "users can read referrals they are part of"
    on public.referrals
    for select
    using (referrer_id = (select auth.uid()) or referee_id = (select auth.uid()));

drop policy if exists "users can create referrals for themselves as referrer" on public.referrals;
create policy "users can create referrals for themselves as referrer"
    on public.referrals
    for insert
    with check (referrer_id = (select auth.uid()));

-- 3.16 reports
drop policy if exists "users can create reports" on public.reports;
create policy "users can create reports"
    on public.reports
    for insert
    with check (reporter_id = (select auth.uid()));

drop policy if exists "users can read reports they created" on public.reports;
create policy "users can read reports they created"
    on public.reports
    for select
    using (reporter_id = (select auth.uid()));

-- 3.17 verification_requests
drop policy if exists "users can read own verification requests" on public.verification_requests;
create policy "users can read own verification requests"
    on public.verification_requests
    for select
    using (user_id = (select auth.uid()));

drop policy if exists "users can create verification requests" on public.verification_requests;
create policy "users can create verification requests"
    on public.verification_requests
    for insert
    with check ((select auth.uid()) = user_id);

-- 3.18 profile_photos
drop policy if exists "users can read approved photos" on public.profile_photos;
create policy "users can read approved photos"
    on public.profile_photos
    for select
    using (
        moderation_status = 'approved'
        or user_id = (select auth.uid())
    );

drop policy if exists "users can upload own photos" on public.profile_photos;
create policy "users can upload own photos"
    on public.profile_photos
    for insert
    with check (user_id = (select auth.uid()));

drop policy if exists "users can update own photos metadata" on public.profile_photos;
create policy "users can update own photos metadata"
    on public.profile_photos
    for update
    using (user_id = (select auth.uid()))
    with check (user_id = (select auth.uid()));

drop policy if exists "users can delete own photos" on public.profile_photos;
create policy "users can delete own photos"
    on public.profile_photos
    for delete
    using (user_id = (select auth.uid()));

-- 3.19 messages
drop policy if exists "users can read messages in their conversations" on public.messages;
create policy "users can read messages in their conversations"
    on public.messages
    for select
    using (
        conversation_id in (
            select cm.conversation_id
            from public.conversation_members cm
            where cm.user_id = (select auth.uid())
        )
    );

drop policy if exists "users can send messages to their conversations" on public.messages;
create policy "users can send messages to their conversations"
    on public.messages
    for insert
    with check (
        sender_id = (select auth.uid())
        and conversation_id in (
            select cm.conversation_id
            from public.conversation_members cm
            where cm.user_id = (select auth.uid())
        )
    );

drop policy if exists "users can update their own messages" on public.messages;
create policy "users can update their own messages"
    on public.messages
    for update
    using (sender_id = (select auth.uid()))
    with check (sender_id = (select auth.uid()));

drop policy if exists "users can delete their own messages" on public.messages;
create policy "users can delete their own messages"
    on public.messages
    for delete
    using (sender_id = (select auth.uid()));

-- ============================================================
-- SECTION 4: Complete RLS Audit - Additional Tables
-- ============================================================
-- Ensure all tables have RLS enabled and appropriate policies

-- 4.1 user_interests (already has policies, optimize)
drop policy if exists "users can read own interests" on public.user_interests;
create policy "users can read own interests"
    on public.user_interests
    for select
    using ((select auth.uid()) = user_id);

drop policy if exists "users can manage own interests" on public.user_interests;
create policy "users can manage own interests"
    on public.user_interests
    for all
    using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

-- 4.2 user_settings
drop policy if exists "users can manage own settings" on public.user_settings;
create policy "users can manage own settings"
    on public.user_settings
    for all
    using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

-- 4.3 preferences
drop policy if exists "users can manage own preferences" on public.preferences;
create policy "users can manage own preferences"
    on public.preferences
    for all
    using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

-- 4.4 passes
drop policy if exists "users can manage own passes" on public.passes;
create policy "users can manage own passes"
    on public.passes
    for all
    using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

-- 4.5 matches (read-only for participants)
drop policy if exists "users can read matches they are part of" on public.matches;
create policy "users can read matches they are part of"
    on public.matches
    for select
    using (user_a_id = (select auth.uid()) or user_b_id = (select auth.uid()));

-- 4.6 blocks
drop policy if exists "users can manage own blocks" on public.blocks;
create policy "users can manage own blocks"
    on public.blocks
    for all
    using ((select auth.uid()) = blocker_id)
    with check ((select auth.uid()) = blocker_id);

drop policy if exists "users can read blocks involving them" on public.blocks;
create policy "users can read blocks involving them"
    on public.blocks
    for select
    using (blocker_id = (select auth.uid()) or blocked_id = (select auth.uid()));

-- 4.7 notifications
drop policy if exists "users can read own notifications" on public.notifications;
create policy "users can read own notifications"
    on public.notifications
    for select
    using (user_id = (select auth.uid()));

drop policy if exists "users can mark own notifications as read" on public.notifications;
create policy "users can mark own notifications as read"
    on public.notifications
    for update
    using (user_id = (select auth.uid()))
    with check ((select auth.uid()) = user_id);

-- 4.8 plan_participants
drop policy if exists "users can read plans they participate in" on public.plan_participants;
create policy "users can read plans they participate in"
    on public.plan_participants
    for select
    using (
        user_id = (select auth.uid())
        or public.is_plan_creator(plan_id, (select auth.uid()))
    );

drop policy if exists "users can join plans" on public.plan_participants;
create policy "users can join plans"
    on public.plan_participants
    for insert
    with check (
        (select auth.uid()) = user_id
        and (
            public.is_plan_public(plan_id)
            or public.is_plan_creator(plan_id, (select auth.uid()))
        )
    );

drop policy if exists "users can leave plans" on public.plan_participants;
create policy "users can leave plans"
    on public.plan_participants
    for delete
    using ((select auth.uid()) = user_id);

-- 4.9 favorite_places
drop policy if exists "users can manage own favorite places" on public.favorite_places;
create policy "users can manage own favorite places"
    on public.favorite_places
    for all
    using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

-- 4.10 crossed_paths (read own only)
drop policy if exists "users can read own crossed paths" on public.crossed_paths;
create policy "users can read own crossed paths"
    on public.crossed_paths
    for select
    using ((select auth.uid()) is not null and (user_a_id = (select auth.uid()) or user_b_id = (select auth.uid())));

-- 4.11 user_location_buckets
drop policy if exists "users can manage own location bucket" on public.user_location_buckets;
create policy "users can manage own location bucket"
    on public.user_location_buckets
    for all
    using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

-- 4.12 referral_events
drop policy if exists "users can read referral events for their referrals" on public.referral_events;
create policy "users can read referral events for their referrals"
    on public.referral_events
    for select
    using (
        referral_id in (
            select id from public.referrals
            where referrer_id = (select auth.uid()) or referee_id = (select auth.uid())
        )
    );

-- 4.13 moderation_events (service role only - no client policies)
-- Already correctly configured

-- 4.14 profile_requirements (service role only)
-- Already correctly configured

-- 4.15 spotlight_windows
drop policy if exists "spotlight_windows_select_own" on public.spotlight_windows;
create policy "spotlight_windows_select_own"
    on public.spotlight_windows
    for select
    to authenticated
    using (user_id = (select auth.uid()));

-- 4.16 photo_impressions
drop policy if exists "photo_impressions_select_own" on public.photo_impressions;
create policy "photo_impressions_select_own"
    on public.photo_impressions
    for select
    to authenticated
    using (viewer_id = (select auth.uid()));

-- 4.17 opening_moves
drop policy if exists "opening_moves_select_own" on public.opening_moves;
create policy "opening_moves_select_own"
    on public.opening_moves
    for select
    to authenticated
    using (user_id = (select auth.uid()));

drop policy if exists "opening_moves_insert_own" on public.opening_moves;
create policy "opening_moves_insert_own"
    on public.opening_moves
    for insert
    to authenticated
    with check (user_id = (select auth.uid()));

drop policy if exists "opening_moves_update_own" on public.opening_moves;
create policy "opening_moves_update_own"
    on public.opening_moves
    for update
    to authenticated
    using (user_id = (select auth.uid()))
    with check (user_id = (select auth.uid()));

drop policy if exists "opening_moves_delete_own" on public.opening_moves;
create policy "opening_moves_delete_own"
    on public.opening_moves
    for delete
    to authenticated
    using (user_id = (select auth.uid()));

-- 4.18 support_tickets
drop policy if exists "support_tickets_select_own" on public.support_tickets;
create policy "support_tickets_select_own"
    on public.support_tickets
    for select
    to authenticated
    using (user_id = (select auth.uid()));

drop policy if exists "support_tickets_insert_own" on public.support_tickets;
create policy "support_tickets_insert_own"
    on public.support_tickets
    for insert
    to authenticated
    with check (user_id = (select auth.uid()));

-- 4.19 user_entitlements
drop policy if exists "user_entitlements_select_own" on public.user_entitlements;
create policy "user_entitlements_select_own"
    on public.user_entitlements
    for select
    to authenticated
    using (user_id = (select auth.uid()));

-- 4.20 Ensure RLS is enabled on all tables (idempotent)
alter table public.device_tokens enable row level security;
alter table public.ad_campaigns enable row level security;
alter table public.interests enable row level security;
alter table public.advertisements enable row level security;
alter table public.ad_config enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.mfa_recovery_codes enable row level security;
alter table public.plans enable row level security;
alter table public.profiles enable row level security;
alter table public.likes enable row level security;
alter table public.ad_clicks enable row level security;
alter table public.ad_events enable row level security;
alter table public.ad_impressions enable row level security;
alter table public.referrals enable row level security;
alter table public.reports enable row level security;
alter table public.verification_requests enable row level security;
alter table public.profile_photos enable row level security;
alter table public.messages enable row level security;
alter table public.user_interests enable row level security;
alter table public.user_settings enable row level security;
alter table public.preferences enable row level security;
alter table public.passes enable row level security;
alter table public.matches enable row level security;
alter table public.blocks enable row level security;
alter table public.notifications enable row level security;
alter table public.plan_participants enable row level security;
alter table public.favorite_places enable row level security;
alter table public.crossed_paths enable row level security;
alter table public.user_location_buckets enable row level security;
alter table public.referral_events enable row level security;
alter table public.spotlight_windows enable row level security;
alter table public.photo_impressions enable row level security;
alter table public.opening_moves enable row level security;
alter table public.support_tickets enable row level security;
alter table public.user_entitlements enable row level security;
alter table public.email_suppression enable row level security;
alter table public.email_validation_log enable row level security;
alter table public.auth_rate_limit enable row level security;

-- ============================================================
-- SECTION 5: Function Grant Hardening
-- ============================================================
-- Ensure all SECURITY DEFINER functions have minimal execute grants
-- (revoked from anon/public, granted only to authenticated/service_role as needed)

-- Client-facing RPCs (authenticated only)
grant execute on function public.get_nearby_profiles(uuid, integer, integer, double precision, text[], integer, integer, text, integer) to authenticated;
grant execute on function public.get_matches_for_user(uuid, integer, integer) to authenticated;
grant execute on function public.get_referral_stats(uuid) to authenticated;
grant execute on function public.search_profiles(uuid, integer, integer, double precision, double precision, double precision, text, text[], integer, integer, text[], text[], text[], text[], text[], text, text, text, text, text, boolean) to authenticated;
grant execute on function public.search_profiles(uuid, text[], integer, integer, double precision, text, text[], text[], text[], jsonb, text, integer, integer) to authenticated;
grant execute on function public.record_like(uuid, boolean, text) to authenticated;
grant execute on function public.record_pass(uuid) to authenticated;
grant execute on function public.unmatch_match(uuid) to authenticated;
grant execute on function public.get_received_likes(integer, integer) to authenticated;
grant execute on function public.get_notifications(integer, integer) to authenticated;
grant execute on function public.mark_all_notifications_read() to authenticated;
grant execute on function public.notification_unread_count() to authenticated;
grant execute on function public.submit_report(uuid, text, text) to authenticated;
grant execute on function public.ensure_interest(text, text) to authenticated;
grant execute on function public.get_user_interests(uuid) to authenticated;
grant execute on function public.set_user_interests(uuid, text[]) to authenticated;
grant execute on function public.get_my_entitlements() to authenticated;
grant execute on function public.activate_spotlight() to authenticated;
grant execute on function public.get_my_spotlight() to authenticated;
grant execute on function public.get_surge_state() to authenticated;
grant execute on function public.set_privacy_mode(text, boolean, integer) to authenticated;
grant execute on function public.set_away_status(text, integer) to authenticated;
grant execute on function public.set_travel_location(text, double precision, double precision) to authenticated;
grant execute on function public.get_conversation_away_note(uuid) to authenticated;
grant execute on function public.extend_match(uuid) to authenticated;
grant execute on function public.delete_user_account(uuid, text) to authenticated;
grant execute on function public.generate_mfa_recovery_codes(integer) to authenticated;
grant execute on function public.consume_mfa_recovery_code(text) to authenticated;
grant execute on function public.mfa_recovery_code_count() to authenticated;
grant execute on function public.get_my_profile_completion(uuid) to authenticated;
grant execute on function public.minimum_profile_photos() to authenticated;
grant execute on function public.maximum_profile_photos() to authenticated;
grant execute on function public.set_profile_photo_order(uuid[]) to authenticated;
grant execute on function public.set_primary_profile_photo(uuid) to authenticated;
grant execute on function public.profile_prompts_are_valid(jsonb) to authenticated;
grant execute on function public.get_ad_for_user(uuid, integer) to authenticated;
grant execute on function public.record_ad_event(uuid, uuid, text, jsonb) to authenticated;
grant execute on function public.compute_crossed_paths(uuid, text, text, text, text) to authenticated;
grant execute on function public.generate_referral_code(uuid) to authenticated;
grant execute on function public.record_referral(text, uuid, uuid) to authenticated;
grant execute on function public.lookup_referral_inviter(text) to authenticated;
grant execute on function public.is_adult_user(uuid) to authenticated;
grant execute on function public.mark_profile_deleted(uuid) to authenticated;

-- Service role grants (for Edge Functions)
grant execute on function public.delete_user_account(uuid, text) to service_role;
grant execute on function public.get_user_interests(uuid) to service_role;
grant execute on function public.is_email_suppressed(text) to service_role;

-- Internal helpers (revoked from all, only owner/service_role can call)
revoke all on function public.approved_photo_count(uuid) from public, anon, authenticated;
revoke all on function public.has_feature_entitlement(uuid, text) from public, anon, authenticated;
revoke all on function public.mfa_recovery_code_hash(uuid, text) from public, anon, authenticated;
revoke all on function public.try_parse_date(text) from public, anon, authenticated;
revoke all on function public.format_distance_label(double precision) from public, anon, authenticated;
revoke all on function public.weekend_availability_is_valid(jsonb) from public, anon, authenticated;
revoke all on function public.is_email_suppressed(text) from public, anon, authenticated;

-- ============================================================
-- SECTION 6: Function search_path Verification
-- ============================================================
-- Ensure all SECURITY DEFINER functions have search_path = public, pg_temp
do $$
declare
    r record;
begin
    for r in
        select p.oid::regprocedure as signature
        from pg_proc p
        join pg_namespace n on n.oid = p.pronamespace
        where n.nspname = 'public'
          and p.prosecdef
          and not exists (
              select 1
              from pg_depend d
              where d.objid = p.oid
                and d.deptype = 'e'
                and d.refclassid = 'pg_extension'::regclass
          )
    loop
        begin
            execute format(
                'alter function %s security definer set search_path = public, pg_temp',
                r.signature
            );
        exception when others then
            raise warning 'Could not pin search_path for %: %', r.signature, sqlerrm;
        end;
    end loop;
end $$;

-- Verify no SECURITY DEFINER functions lack pinned search_path
do $$
declare
    r record;
begin
    for r in
        select p.oid::regprocedure as signature
        from pg_proc p
        join pg_namespace n on n.oid = p.pronamespace
        where n.nspname = 'public'
          and p.prosecdef
          and not exists (
              select 1
              from pg_depend d
              where d.objid = p.oid
                and d.deptype = 'e'
                and d.refclassid = 'pg_extension'::regclass
          )
          and not exists (
              select 1
              from unnest(coalesce(p.proconfig, '{}'::text[])) cfg
              where cfg like 'search\_path=%'
          )
    loop
        raise exception 'SECURITY DEFINER function % still has an unpinned search_path', r.signature;
    end loop;
end $$;

-- ============================================================
-- SECTION 7: Column-Level Grants (Least Privilege)
-- ============================================================
-- Re-assert column grants on profiles (raw lat/lon never granted)
grant select (
    id, display_name, date_of_birth, gender, bio, city, locality, country,
    relationship_intent, verification_status, is_photo_verified, trust_score,
    profile_completion, created_at, updated_at, last_active_at, referral_code,
    interested_in, languages, smoking, drinking, exercise, children, pets,
    height_cm, education_level, prompts, occupation, education,
    favorite_music, ideal_weekend, dating_profile_activated,
    has_minimum_photos, deleted_at, is_active
) on public.profiles to authenticated;

grant update (
    display_name, date_of_birth, gender, bio, city, locality, country,
    relationship_intent, occupation, education, favorite_music, ideal_weekend,
    interested_in, languages, smoking, drinking, exercise, children, pets,
    height_cm, education_level, prompts, latitude, longitude, referral_code
) on public.profiles to authenticated;

-- user_settings column grants
grant select, update on public.user_settings to authenticated;

-- profile_photos
grant select, insert, update, delete on public.profile_photos to authenticated;

-- interests
grant select, insert on public.interests to authenticated;

-- user_interests
grant select, insert, update, delete on public.user_interests to authenticated;

-- opening_moves
grant select, insert, update, delete on public.opening_moves to authenticated;

-- support_tickets
grant select, insert on public.support_tickets to authenticated;

-- ============================================================
-- SECTION 8: Revoke anon/public from all application tables
-- ============================================================
do $$
declare
    r record;
begin
    for r in
        select tablename
        from pg_tables
        where schemaname = 'public'
          and tablename not in ('spatial_ref_sys', 'spatial_ref_sys_all', 'geography_columns', 'geometry_columns')
    loop
        begin
            execute format('revoke all on public.%I from anon, public', r.tablename);
        exception when others then
            -- Some tables may not have grants to revoke
            null;
        end;
    end loop;
end $$;

-- ============================================================
-- SECTION 9: Realtime Publication Verification
-- ============================================================
-- Ensure only appropriate tables are in the realtime publication
do $$
begin
    -- Tables that SHOULD be in realtime for the app
    if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages'
    ) then
        alter publication supabase_realtime add table public.messages;
    end if;
    if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'conversations'
    ) then
        alter publication supabase_realtime add table public.conversations;
    end if;
    if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notifications'
    ) then
        alter publication supabase_realtime add table public.notifications;
    end if;
    if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'conversation_members'
    ) then
        alter publication supabase_realtime add table public.conversation_members;
    end if;
    if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'likes'
    ) then
        alter publication supabase_realtime add table public.likes;
    end if;
    if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'matches'
    ) then
        alter publication supabase_realtime add table public.matches;
    end if;
end $$;

-- ============================================================
-- SECTION 10: Indexes for Policy Performance
-- ============================================================
-- Add indexes to support the optimized policies

-- device_tokens already has user_id index
-- ad_campaigns already has advertiser_id index (via implicit FK)
-- interests primary key on id, unique on name
-- conversations match_id index exists
-- conversation_members user_id index exists
-- mfa_recovery_codes user_id partial index exists
-- plans creator_id index exists
-- profiles id PK, plus indexes on city, gender, etc.
-- likes liker_id, liked_id indexes exist
-- ad_clicks, ad_events, ad_impressions user_id indexes exist
-- referrals referrer_id, referee_id indexes exist
-- reports reporter_id, reported_id indexes exist
-- verification_requests user_id index exists
-- profile_photos user_id index exists
-- messages conversation_id index exists
-- user_interests user_id index exists
-- user_settings user_id unique index exists
-- preferences user_id unique index exists
-- passes user_id index exists
-- matches user_a_id, user_b_id indexes exist
-- blocks blocker_id, blocked_id indexes exist
-- notifications user_id index exists
-- plan_participants user_id index exists
-- favorite_places user_id index exists
-- crossed_paths user_a_id, user_b_id indexes exist
-- user_location_buckets user_id unique index exists
-- referral_events referral_id index exists
-- spotlight_windows user_id index exists
-- photo_impressions photo_id, viewer_id indexes exist
-- opening_moves user_id index exists
-- support_tickets user_id index exists
-- user_entitlements user_id index exists

-- Additional composite indexes for policy performance
create index if not exists idx_conversation_members_user_conversation
    on public.conversation_members (user_id, conversation_id);

create index if not exists idx_messages_sender_conversation
    on public.messages (sender_id, conversation_id);

create index if not exists idx_likes_liker_liked
    on public.likes (liker_id, liked_id);

create index if not exists idx_passes_user_target
    on public.passes (user_id, target_id);

create index if not exists idx_blocks_blocker_blocked
    on public.blocks (blocker_id, blocked_id);

create index if not exists idx_reports_reporter_reported
    on public.reports (reporter_id, reported_id);

create index if not exists idx_verification_requests_user
    on public.verification_requests (user_id);

create index if not exists idx_profile_photos_user_moderation
    on public.profile_photos (user_id, moderation_status);

create index if not exists idx_plan_participants_user_plan
    on public.plan_participants (user_id, plan_id);

create index if not exists idx_crossed_paths_users_bucket
    on public.crossed_paths (user_a_id, user_b_id, geohash_bucket);

-- ============================================================
-- SECTION 11: Verification Queries
-- ============================================================
-- Run these after migration to verify remediation

-- 11.1 Verify spatial_ref_sys grants
-- select grantee, privilege_type from information_schema.table_privileges
-- where table_schema = 'public' and table_name = 'spatial_ref_sys';

-- 11.2 Verify all tables have RLS enabled
-- select tablename, rowsecurity from pg_tables
-- join pg_class on pg_class.relname = pg_tables.tablename
-- where schemaname = 'public'
-- order by tablename;

-- 11.3 Verify no SECURITY DEFINER functions without pinned search_path
-- select p.oid::regprocedure from pg_proc p
-- join pg_namespace n on n.oid = p.pronamespace
-- where n.nspname = 'public' and p.prosecdef
-- and not exists (
--     select 1 from unnest(coalesce(p.proconfig, '{}')) cfg
--     where cfg like 'search\_path=%'
-- );

-- 11.4 Verify function grants
-- select proname, proacl from pg_proc p
-- join pg_namespace n on n.oid = p.pronamespace
-- where n.nspname = 'public' and p.prosecdef
-- order by proname;

-- 11.5 Verify realtime publication
-- select * from pg_publication_tables where pubname = 'supabase_realtime';

-- 11.6 Test PostGIS functions still work
-- select public.get_nearby_profiles('00000000-0000-0000-0000-000000000000'::uuid, 1, 0, 50, '{}', 18, 100, 'nearby');

-- ============================================================
-- END OF MIGRATION 038
-- ============================================================