-- Migration: 047_deletion_lifecycle.sql
-- Purpose
-- -------
-- Add a server-side, idempotent, auditable account-deletion lifecycle that can
-- be driven from BOTH the mobile app and a public web resource without ever
-- placing privileged credentials in a client.
--
-- Lifecycle
--   requested -> identity_verified -> deletion_queued -> deletion_in_progress
--             -> completed
--   a recoverable failure is recorded as `failed` with a SAFE reason and a
--   controlled retry re-enters after fresh identity verification.
--
-- Security properties
--   * All client access is through SECURITY DEFINER functions granted ONLY to
--     service_role. RLS is enabled on every new table with NO client policies,
--     so anon/authenticated users cannot read or write these records directly.
--   * Verification tokens are generated server-side with 32 random bytes and
--     stored ONLY as SHA-256 digests. Plaintext exists only in the single
--     response that creates the request.
--   * Token consumption is an atomic UPDATE ... WHERE ... RETURNING, so a
--     concurrent duplicate confirm cannot double-execute a deletion.
--   * On completion the user identifier and email digest are scrubbed from the
--     request row (data minimisation); an opaque public reference and the
--     hashed status token remain so the requester can still confirm the
--     terminal `completed` state and a repeated confirm stays idempotent.
--   * No personal data is written to the audit table: only event names and
--     bounded, pre-approved safe reason codes.
--
-- This migration is forward-only and additive. It does not alter any
-- existing table, RLS policy or vendor-owned object.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
create table if not exists public.deletion_requests (
    id                       uuid primary key default gen_random_uuid(),
    public_reference         uuid not null unique default gen_random_uuid(),

    -- Set after identity verification, scrubbed to null on completion.
    user_id                  uuid,
    email_hash               text,

    status                   text not null default 'requested'
        check (status in (
            'requested', 'identity_verified', 'deletion_queued',
            'deletion_in_progress', 'completed', 'failed', 'expired'
        )),
    verification_method      text not null default 'password'
        check (verification_method in ('password', 'in_app_password')),

    -- Hashed, single-use confirmation credential + its expiry.
    confirm_token_hash       text,
    confirm_token_expires_at timestamptz,

    -- Separate non-privileged token used only for read-only status checks.
    status_token_hash        text,

    -- Bounded, non-identifying failure/retry information.
    failure_reason           text,
    attempts                 integer not null default 0,

    created_at               timestamptz not null default now(),
    identity_verified_at     timestamptz,
    deletion_queued_at       timestamptz,
    deletion_started_at      timestamptz,
    completed_at             timestamptz,
    updated_at               timestamptz not null default now()
);

create index if not exists deletion_requests_confirm_hash_idx
    on public.deletion_requests (confirm_token_hash)
    where confirm_token_hash is not null;
create index if not exists deletion_requests_status_hash_idx
    on public.deletion_requests (status_token_hash)
    where status_token_hash is not null;
create index if not exists deletion_requests_status_idx
    on public.deletion_requests (status, created_at desc);

create table if not exists public.deletion_audit (
    id          bigint generated always as identity primary key,
    request_id  uuid not null
        references public.deletion_requests (id) on delete cascade,
    event       text not null
        check (event in (
            'requested', 'identity_verified', 'queued', 'started',
            'completed', 'failed', 'retry', 'status_checked', 'rate_limited'
        )),
    -- Pre-approved safe codes only; never a stack trace, email or token.
    detail      text,
    created_at  timestamptz not null default now()
);
create index if not exists deletion_audit_request_idx
    on public.deletion_audit (request_id, created_at);

-- Rate-limit counters. Keys are SHA-256 digests of (IP | email/reference),
-- never raw addresses. Rows are pruned opportunistically by the checking RPC.
create table if not exists public.deletion_rate_limits (
    key_hash     text primary key,
    window_start timestamptz not null default now(),
    hits         integer not null default 0
);

-- RLS enabled with NO policies: only service_role (which bypasses RLS) can
-- touch these tables through the functions below.
alter table public.deletion_requests    enable row level security;
alter table public.deletion_audit       enable row level security;
alter table public.deletion_rate_limits enable row level security;

revoke all on public.deletion_requests    from anon, authenticated;
revoke all on public.deletion_audit       from anon, authenticated;
revoke all on public.deletion_rate_limits from anon, authenticated;

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
create or replace function public.deletion_audit_event(
    p_request_id uuid,
    p_event text,
    p_detail text default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
    insert into public.deletion_audit (request_id, event, detail)
    values (
        p_request_id,
        p_event,
        case when p_detail is null then null else left(p_detail, 80) end
    );
end;
$$;

create or replace function public.deletion_sha256(p_value text)
returns text
language sql
immutable
security definer
set search_path = extensions, public, pg_temp
as $$
    select encode(extensions.digest(p_value, 'sha256'), 'hex');
$$;

-- Atomic sliding-window rate limit. Returns true when the caller may proceed.
create or replace function public.check_deletion_rate_limit(
    p_key_hash text,
    p_window_seconds integer default 3600,
    p_max_hits integer default 5
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_now   timestamptz := now();
    v_start timestamptz;
    v_hits  integer;
begin
    -- Serialise on the key so a burst of concurrent requests cannot each see
    -- a stale count and all pass.
    perform pg_advisory_xact_lock(hashtext(p_key_hash)::bigint);

    delete from public.deletion_rate_limits
     where window_start < v_now - make_interval(secs => p_window_seconds);

    select window_start, hits into v_start, v_hits
      from public.deletion_rate_limits
     where key_hash = p_key_hash;

    if v_start is null
       or v_now - v_start >= make_interval(secs => p_window_seconds) then
        insert into public.deletion_rate_limits (key_hash, window_start, hits)
        values (p_key_hash, v_now, 1)
        on conflict (key_hash) do update
            set window_start = excluded.window_start, hits = 1;
        return true;
    end if;

    if v_hits >= p_max_hits then
        return false;
    end if;

    update public.deletion_rate_limits
       set hits = hits + 1
     where key_hash = p_key_hash;
    return true;
end;
$$;

-- Create a request AFTER the edge function has verified the credentials.
-- Tokens are minted here (never in a client) and returned exactly once.
create or replace function public.create_deletion_request(
    p_user_id uuid,
    p_email_hash text,
    p_verification_method text default 'password',
    p_ttl_minutes integer default 30
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
    v_row     public.deletion_requests%rowtype;
    v_confirm text;
    v_status  text;
begin
    if p_user_id is null then
        raise exception 'verified user id is required';
    end if;
    if p_email_hash is null or length(p_email_hash) <> 64 then
        raise exception 'invalid email digest';
    end if;

    v_confirm := encode(extensions.gen_random_bytes(32), 'hex');
    v_status  := encode(extensions.gen_random_bytes(32), 'hex');

    insert into public.deletion_requests (
        user_id, email_hash, status, verification_method,
        confirm_token_hash, confirm_token_expires_at, status_token_hash,
        identity_verified_at
    ) values (
        p_user_id, p_email_hash, 'identity_verified', p_verification_method,
        public.deletion_sha256(v_confirm),
        now() + make_interval(mins => greatest(p_ttl_minutes, 5)),
        public.deletion_sha256(v_status),
        now()
    ) returning * into v_row;

    perform public.deletion_audit_event(v_row.id, 'requested');
    perform public.deletion_audit_event(v_row.id, 'identity_verified');

    return jsonb_build_object(
        'reference',     v_row.public_reference,
        'confirm_token', v_confirm,
        'status_token',  v_status,
        'expires_at',    v_row.confirm_token_expires_at,
        'status',        v_row.status
    );
end;
$$;

-- Atomically spend the single-use confirmation token. A second call with the
-- same token returns null because the WHERE clause no longer matches.
create or replace function public.consume_deletion_confirmation(
    p_reference uuid,
    p_token text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
    v_row  public.deletion_requests%rowtype;
    v_hash text;
begin
    if p_reference is null or p_token is null or length(p_token) <> 64 then
        return null;
    end if;
    v_hash := public.deletion_sha256(lower(p_token));

    update public.deletion_requests
       set status = 'deletion_in_progress',
           deletion_started_at = now(),
           attempts = attempts + 1,
           updated_at = now()
     where public_reference = p_reference
       and confirm_token_hash = v_hash
       and status in ('identity_verified', 'deletion_queued', 'failed')
       and confirm_token_expires_at > now()
     returning * into v_row;

    if v_row.id is null then
        return null;
    end if;

    -- Token is single-use and no longer needed once consumed.
    update public.deletion_requests
       set confirm_token_hash = null,
           confirm_token_expires_at = null
     where id = v_row.id;

    perform public.deletion_audit_event(v_row.id, 'queued');
    perform public.deletion_audit_event(v_row.id, 'started');

    return jsonb_build_object(
        'reference', v_row.public_reference,
        'user_id',   v_row.user_id,
        'status',    'deletion_in_progress'
    );
end;
$$;

create or replace function public.get_deletion_status(
    p_reference uuid,
    p_status_token text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
    v_row public.deletion_requests%rowtype;
begin
    if p_reference is null or p_status_token is null
       or length(p_status_token) <> 64 then
        return jsonb_build_object('status', 'not_found');
    end if;

    select * into v_row
      from public.deletion_requests
     where public_reference = p_reference
       and status_token_hash = public.deletion_sha256(lower(p_status_token));

    if v_row.id is null then
        return jsonb_build_object('status', 'not_found');
    end if;

    perform public.deletion_audit_event(v_row.id, 'status_checked');

    return jsonb_build_object(
        'reference',      v_row.public_reference,
        'status',         v_row.status,
        'created_at',     v_row.created_at,
        'verified_at',    v_row.identity_verified_at,
        'completed_at',   v_row.completed_at,
        -- Safe, pre-approved reason code only; no private data.
        'failure_reason', v_row.failure_reason
    );
end;
$$;

-- Terminal state transition. `completed` scrubs personal identifiers.
create or replace function public.mark_deletion_result(
    p_reference uuid,
    p_success boolean,
    p_failure_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_row         public.deletion_requests%rowtype;
    v_safe_reason text;
begin
    -- Allow only bounded, pre-approved reason codes.
    v_safe_reason := case
        when p_failure_reason is null then null
        when p_failure_reason in (
            'cleanup_failed', 'storage_failed', 'auth_delete_failed',
            'function_timeout', 'partial_failure'
        ) then p_failure_reason
        else 'partial_failure'
    end;

    select * into v_row
      from public.deletion_requests
     where public_reference = p_reference
       and status = 'deletion_in_progress';

    if v_row.id is null then
        return jsonb_build_object('status', 'not_applicable');
    end if;

    if p_success then
        update public.deletion_requests
           set status = 'completed',
               completed_at = now(),
               user_id = null,
               email_hash = null,
               confirm_token_hash = null,
               confirm_token_expires_at = null,
               -- status_token_hash intentionally retained: it is a random
               -- digest, not personal data, and lets the requester verify
               -- the terminal state after completion.
               updated_at = now()
         where id = v_row.id;
        perform public.deletion_audit_event(v_row.id, 'completed');
        return jsonb_build_object(
            'status', 'completed', 'reference', p_reference);
    end if;

    update public.deletion_requests
       set status = 'failed',
           failure_reason = v_safe_reason,
           updated_at = now()
     where id = v_row.id;
    perform public.deletion_audit_event(v_row.id, 'failed', v_safe_reason);
    return jsonb_build_object(
        'status', 'failed', 'reference', p_reference);
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges: service_role only. anon/authenticated are explicitly revoked.
-- SECURITY DEFINER helpers are pinned to a safe search_path above.
-- ---------------------------------------------------------------------------
revoke all on function public.deletion_audit_event(uuid, text, text)
    from public, anon, authenticated;
revoke all on function public.deletion_sha256(text)
    from public, anon, authenticated;
revoke all on function public.check_deletion_rate_limit(text, integer, integer)
    from public, anon, authenticated;
revoke all on function public.create_deletion_request(uuid, text, text, integer)
    from public, anon, authenticated;
revoke all on function public.consume_deletion_confirmation(uuid, text)
    from public, anon, authenticated;
revoke all on function public.get_deletion_status(uuid, text)
    from public, anon, authenticated;
revoke all on function public.mark_deletion_result(uuid, boolean, text)
    from public, anon, authenticated;

grant execute on function public.deletion_audit_event(uuid, text, text)
    to service_role;
grant execute on function public.deletion_sha256(text) to service_role;
grant execute on function public.check_deletion_rate_limit(text, integer, integer)
    to service_role;
grant execute on function public.create_deletion_request(uuid, text, text, integer)
    to service_role;
grant execute on function public.consume_deletion_confirmation(uuid, text)
    to service_role;
grant execute on function public.get_deletion_status(uuid, text) to service_role;
grant execute on function public.mark_deletion_result(uuid, boolean, text)
    to service_role;

-- Administrative visibility (service-role / SQL only). The owner decides how
-- to expose this to the admin panel; it never exposes tokens or identifiers.
create or replace view public.admin_deletion_request_queue as
select
    public_reference as request_reference,
    status,
    created_at,
    identity_verified_at,
    deletion_started_at,
    completed_at,
    failure_reason,
    attempts
from public.deletion_requests;

revoke all on public.admin_deletion_request_queue
    from public, anon, authenticated;
grant select on public.admin_deletion_request_queue to service_role;
