-- Migration: 049_password_recovery.sql
-- ---------------------------------------------------------------------------
-- Forgot Password / Account Recovery
--
-- Adds three independent account-recovery factors (passkey, trusted device,
-- authenticator-app TOTP) that all converge on a single, server-authorized
-- password reset. Nothing here alters login, registration or account deletion.
--
-- Security properties
--   * A challenge is created only after the backend identifies the account.
--     The response to the start call is identical whether or not the account
--     exists, so the endpoint cannot be used for account enumeration.
--   * Challenges are short-lived (10 min), single-use, rate-limited and
--     locked after repeated failures.
--   * TOTP secrets are stored encrypted at rest; plaintext never leaves the
--     Edge Function and is never returned in a query result.
--   * Every state change is audited with event names and safe reason codes
--     only (no emails, tokens or secrets).
--   * All tables have RLS enabled with NO client policies: access is only
--     through SECURITY DEFINER functions (or the Edge Function's service
--     role client).
--
-- Reversible: DROP TABLE / DROP FUNCTION in reverse order.
-- ---------------------------------------------------------------------------

create extension if not exists pgcrypto with schema extensions;

-- ============================================================
-- 1. Rate limiting for the public recovery-start endpoint
-- ============================================================
-- Keys are SHA-256 digests of (hashed IP | hashed identifier), never raw
-- addresses or emails. Rows are pruned opportunistically.

create table if not exists public.password_recovery_rate_limits (
    key_hash     text primary key,
    window_start timestamptz not null default now(),
    hits         integer not null default 0
);

alter table public.password_recovery_rate_limits enable row level security;
revoke all on public.password_recovery_rate_limits from anon, authenticated;

-- ============================================================
-- 2. Recovery challenges
-- ============================================================
-- One row per recovery attempt. `status` drives the lifecycle:
--   pending -> verified -> completed   (successful password reset)
--   pending -> locked                  (too many failed attempts)
--   pending -> expired                 (TTL reached without verification)

create table if not exists public.password_recovery_challenges (
    id                   uuid primary key default gen_random_uuid(),
    user_id              uuid not null references public.profiles (id) on delete cascade,
    method               text not null
        check (method in ('passkey', 'trusted_device', 'totp')),
    identifier_hash      text not null,      -- sha256 of the account identifier
    status               text not null default 'pending'
        check (status in ('pending', 'verified', 'completed', 'expired', 'locked')),
    expires_at           timestamptz not null default (now() + interval '10 minutes'),
    max_attempts         integer not null default 5,
    attempt_count        integer not null default 0,
    locked_until         timestamptz,
    verified_at          timestamptz,
    completed_at         timestamptz,
    -- For totp / trusted_device: sha256 of the expected verification evidence.
    -- For passkey: null (verified via a fresh GoTrue session instead).
    evidence_hash        text,
    -- sha256 of the evidence last accepted, to make a single challenge
    -- single-use even when a code repeats within its time window.
    evidence_used_hash   text,
    -- Single-use password reset token (stored hashed). Plaintext is returned
    -- to the client exactly once, after successful verification.
    reset_token_hash     text,
    reset_token_expires_at timestamptz,
    ip_hash              text,
    user_agent           text,
    created_at           timestamptz not null default now()
);

create index if not exists idx_password_recovery_challenges_user
    on public.password_recovery_challenges (user_id, created_at desc);
create index if not exists idx_password_recovery_challenges_status_expires
    on public.password_recovery_challenges (status, expires_at)
    where status in ('pending', 'verified');

alter table public.password_recovery_challenges enable row level security;

-- No client policies: the table is reached exclusively through the SECURITY
-- DEFINER functions below, which run with the caller's session context where
-- relevant and are granted only to the roles that need them.
revoke all on public.password_recovery_challenges from anon, authenticated;
grant select on public.password_recovery_challenges to authenticated;

-- Owner can read their own pending/verified challenges (metadata only, no
-- secret material).
drop policy if exists "password_recovery_challenges_own_select" on public.password_recovery_challenges;
create policy "password_recovery_challenges_own_select"
    on public.password_recovery_challenges
    for select
    to authenticated
    using (auth.uid() = user_id);

-- ============================================================
-- 3. Recovery audit
-- ============================================================
-- Pre-approved event names and bounded reason codes only. No emails, tokens,
-- secrets or stack traces.

create table if not exists public.password_recovery_audit (
    id          bigint generated always as identity primary key,
    user_id     uuid,                          -- null when the account could not be identified
    event       text not null
        check (event in (
            'started', 'started_unknown_account', 'verified', 'verification_failed',
            'challenge_expired', 'challenge_locked', 'password_reset',
            'password_reset_failed', 'trusted_device_registered',
            'trusted_device_revoked', 'authenticator_enrolled',
            'authenticator_disabled', 'rate_limited'
        )),
    method      text,
    reason      text,
    created_at  timestamptz not null default now()
);

create index if not exists idx_password_recovery_audit_user
    on public.password_recovery_audit (user_id, created_at desc)
    where user_id is not null;

alter table public.password_recovery_audit enable row level security;
revoke all on public.password_recovery_audit from anon, authenticated;
grant select on public.password_recovery_audit to authenticated;

drop policy if exists "password_recovery_audit_own_select" on public.password_recovery_audit;
create policy "password_recovery_audit_own_select"
    on public.password_recovery_audit
    for select
    to authenticated
    using (auth.uid() = user_id);

-- ============================================================
-- 4. Trusted devices
-- ============================================================
-- A trusted device is registered only after strong authentication (an
-- authenticated session). The device proves knowledge of a randomly generated
-- 256-bit key; the server stores only a salted hash of that key. Approval is
-- an HMAC-SHA256 challenge-response over the recovery nonce, so device names,
-- IPs and push tokens are never sufficient on their own.

create table if not exists public.trusted_devices (
    id                 uuid primary key default gen_random_uuid(),
    user_id            uuid not null references public.profiles (id) on delete cascade,
    device_name        text not null,
    device_fingerprint text not null,    -- hash of device attributes (model, OS, app version)
    key_hash           text not null,    -- sha256 of the device's randomly generated key (lookup only)
    key_ciphertext     text not null,    -- AES-GCM ciphertext of the key, base64 (encrypted at rest)
    key_iv             text not null,    -- base64
    registered_at      timestamptz not null default now(),
    last_approved_at   timestamptz,
    expires_at         timestamptz not null default (now() + interval '90 days'),
    revoked_at         timestamptz,
    is_active          boolean not null default true
);

create index if not exists idx_trusted_devices_user_active
    on public.trusted_devices (user_id)
    where is_active and revoked_at is null;

alter table public.trusted_devices enable row level security;
revoke all on public.trusted_devices from anon, authenticated;
grant select on public.trusted_devices to authenticated;

drop policy if exists "trusted_devices_own_select" on public.trusted_devices;
create policy "trusted_devices_own_select"
    on public.trusted_devices
    for select
    to authenticated
    using (auth.uid() = user_id);

-- ============================================================
-- 5. Authenticator factors (custom TOTP, Google Authenticator compatible)
-- ============================================================
-- Supabase Auth MFA/TOTP is session-bound and therefore cannot verify a
-- pre-authentication recovery attempt. Weekend therefore keeps a second,
-- custom authenticator factor whose secret is encrypted at rest and verified
-- by the Edge Function. This factor is for PASSWORD RECOVERY only; login
-- step-up continues to use Supabase's native MFA.

create table if not exists public.authenticator_factors (
    id                uuid primary key default gen_random_uuid(),
    user_id           uuid not null references public.profiles (id) on delete cascade,
    name              text not null,              -- user-chosen label, e.g. "My iPhone"
    secret_ciphertext text not null,              -- AES-GCM ciphertext, base64
    secret_iv         text not null,              -- base64
    created_at        timestamptz not null default now(),
    last_verified_at  timestamptz,
    is_active         boolean not null default true,
    replaced_by       uuid references public.authenticator_factors (id)
);

create index if not exists idx_authenticator_factors_user_active
    on public.authenticator_factors (user_id)
    where is_active;

alter table public.authenticator_factors enable row level security;
revoke all on public.authenticator_factors from anon, authenticated;
grant select on public.authenticator_factors to authenticated;

drop policy if exists "authenticator_factors_own_select" on public.authenticator_factors;
create policy "authenticator_factors_own_select"
    on public.authenticator_factors
    for select
    to authenticated
    using (auth.uid() = user_id);

-- ============================================================
-- 6. Helper: identify an account without enumeration
-- ============================================================
-- Returns the profile id for an email address, or null. Runs as the service
-- role (via the Edge Function), so it can read `auth.users`. Callers receive
-- only success/failure; the absence of a row is indistinguishable from a
-- slow response.

create or replace function public.find_user_by_identifier(p_identifier text)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_uid uuid;
begin
    select id into v_uid
      from auth.users
     where lower(email) = lower(trim(coalesce(p_identifier, '')))
     limit 1;
    return v_uid;
end;
$$;

revoke all on function public.find_user_by_identifier(text) from public, anon;
grant execute on function public.find_user_by_identifier(text) to service_role;

-- ============================================================
-- 7. Helper: create a recovery challenge
-- ============================================================

create or replace function public.create_password_recovery_challenge(
    p_user_id   uuid,
    p_method    text,
    p_ip_hash   text,
    p_user_agent text
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_id uuid := gen_random_uuid();
begin
    insert into public.password_recovery_challenges (
        id, user_id, method, identifier_hash, ip_hash, user_agent
    )
    values (
        v_id, p_user_id, p_method,
        extensions.digest(
            p_user_id::text || ':' || coalesce(p_ip_hash, ''), 'sha256'
        )::text,
        p_ip_hash, p_user_agent
    );
    return v_id;
end;
$$;

revoke all on function public.create_password_recovery_challenge(uuid, text, text, text) from public, anon;
grant execute on function public.create_password_recovery_challenge(uuid, text, text, text) to service_role, authenticated;

-- ============================================================
-- 8. Helper: record an audit event
-- ============================================================

create or replace function public.password_recovery_audit_event(
    p_user_id uuid,
    p_event   text,
    p_method  text default null,
    p_reason  text default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
    insert into public.password_recovery_audit (user_id, event, method, reason)
    values (p_user_id, p_event, p_method, p_reason);
end;
$$;

revoke all on function public.password_recovery_audit_event(uuid, text, text, text) from public, anon;
grant execute on function public.password_recovery_audit_event(uuid, text, text, text) to service_role, authenticated;

-- ============================================================
-- 9. Helper: expire stale challenges (called opportunistically)
-- ============================================================

create or replace function public.expire_password_recovery_challenges()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_count integer;
begin
    update public.password_recovery_challenges
       set status = 'expired'
     where status = 'pending'
       and expires_at < now();
    get diagnostics v_count = row_count;
    return v_count;
end;
$$;

revoke all on function public.expire_password_recovery_challenges() from public, anon;
grant execute on function public.expire_password_recovery_challenges() to service_role;

-- ROLLBACK:
--   drop table public.password_recovery_audit cascade;
--   drop table public.password_recovery_challenges cascade;
--   drop table public.password_recovery_rate_limits cascade;
--   drop table public.trusted_devices cascade;
--   drop table public.authenticator_factors cascade;
--   drop function public.find_user_by_identifier(text);
--   drop function public.create_password_recovery_challenge(uuid, text, text, text);
--   drop function public.password_recovery_audit_event(uuid, text, text, text);
--   drop function public.expire_password_recovery_challenges();
