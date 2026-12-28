-- Migration: 037_notification_preferences.sql
-- Persist per-category notification preferences so the server can honour them.
--
-- Why this exists
-- ---------------
-- The notification settings screen lets a user turn individual categories off
-- (New Matches, Messages, Message Likes, New Likes, Super Likes, Top Picks,
-- Profile activity, Weekend Plans, Safety & Security, Account & Login,
-- General). Those choices are held on the device so they take effect
-- immediately, but a server-side push sender has to be able to read them:
-- a sender that ignores them sends alerts the user asked not to receive.
--
-- Design
-- ------
-- The columns are additive and nullable-default-true, so a user who has never
-- opened the settings screen has every category on, which matches the app's
-- own default. `push_notifications_enabled` (migration 001) remains the master
-- switch and is unchanged.
--
-- No RLS is loosened. `user_settings` already restricts every statement to
-- `auth.uid() = user_id`; these are the user's own flags, so they ride on the
-- same policy. Nothing here grants `service_role` a new write path.
--
-- Applying this migration is an owner action: `supabase db push --linked`.
-- Until it is applied the client keeps working, because the device-side store
-- is the source of truth for what the app delivers, and the server-side
-- sender defaults every unknown category to enabled.

-- ============================================================
-- 1. Per-category switches, defaulting to ON
-- ============================================================
alter table public.user_settings
    add column if not exists notify_new_match boolean not null default true;

alter table public.user_settings
    add column if not exists notify_new_message boolean not null default true;

alter table public.user_settings
    add column if not exists notify_message_like boolean not null default true;

alter table public.user_settings
    add column if not exists notify_new_like boolean not null default true;

alter table public.user_settings
    add column if not exists notify_super_like boolean not null default true;

alter table public.user_settings
    add column if not exists notify_top_pick boolean not null default true;

alter table public.user_settings
    add column if not exists notify_profile_activity boolean not null default true;

alter table public.user_settings
    add column if not exists notify_plan_invitation boolean not null default true;

alter table public.user_settings
    add column if not exists notify_safety_alert boolean not null default true;

alter table public.user_settings
    add column if not exists notify_account_alert boolean not null default true;

alter table public.user_settings
    add column if not exists notify_general boolean not null default true;

-- ============================================================
-- 2. Presentation preferences the server must also respect
-- ============================================================
-- A user who asked for silent delivery must not get an audible push. The
-- channel on the device still owns the final say; these are the app's request.
alter table public.user_settings
    add column if not exists notify_silent boolean not null default false;

alter table public.user_settings
    add column if not exists notify_prefer_sound boolean not null default true;

alter table public.user_settings
    add column if not exists notify_prefer_vibration boolean not null default true;

-- ============================================================
-- 3. Index for the sender's fan-out query
-- ============================================================
-- The sender looks up a recipient's preferences by user_id, which is already
-- the unique key, so no new index is required. Documented rather than added,
-- because a second index on the unique column would be dead weight.

-- ============================================================
-- 4. Verification query (run after applying)
-- ============================================================
-- Every row must read true for a user who never changed anything, which proves
-- the defaults did not retroactively mute existing accounts:
--
--   select user_id, push_notifications_enabled, notify_new_match,
--          notify_new_message
--     from public.user_settings
--    limit 5;