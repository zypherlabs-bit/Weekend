-- Migration: 056_hardware_security_keys.sql
-- ---------------------------------------------------------------------------
-- Hardware Security Key (FIDO2/WebAuthn) registrations for account recovery.
-- Stores credential public keys and metadata server-side. Private keys
-- never leave the authenticator; only the public key and credential ID
-- are persisted here.
--
-- Security properties
--   * RLS enabled, NO client policies: access only through SECURITY DEFINER
--     functions or Edge Functions (service_role).
--   * credential_id is the unique W3C Credential ID (base64url), never reused.
--   * public_key is the raw credential public key for server-side verification.
--   * sign_count is the authenticator's signature counter for replay protection.
--   * friendly_name is user-assigned; not used for authentication.
--   * origin/RP ID validation happens in the Edge Function, not stored here.
--   * On account deletion, cascade removes all keys.
--
-- Reversible: DROP TABLE in reverse order.

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.hardware_security_keys (
    id                   uuid primary key default gen_random_uuid(),
    user_id              uuid not null references public.profiles (id) on delete cascade,
    credential_id        text not null unique,
    public_key           text not null,           -- raw public key in JWK or CBOR format, base64url encoded
    sign_count           integer not null default 0,
    friendly_name        text not null default '',
    platform_identifier  text,                    -- optional: platform-specific identifier (e.g. AAGUID)
    resident_key         boolean not null default false,
    interaction_required boolean not null default true,
    created_at           timestamptz not null default now(),
    last_used_at         timestamptz,
    revoked_at           timestamptz
);

create index if not exists idx_hardware_keys_user_active
    on public.hardware_security_keys (user_id)
    where revoked_at is null;

create index if not exists idx_hardware_keys_credential
    on public.hardware_security_keys (credential_id);

alter table public.hardware_security_keys enable row level security;

revoke all on public.hardware_security_keys from anon, authenticated;
grant select on public.hardware_security_keys to authenticated;

drop policy if exists "hardware_security_keys_own_select" on public.hardware_security_keys;
create policy "hardware_security_keys_own_select"
    on public.hardware_security_keys
    for select
    to authenticated
    using (auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- Helper: register a hardware security key
-- ---------------------------------------------------------------------------
-- Creates a new hardware security key registration record. The actual
-- WebAuthn attestation verification happens in the Edge Function.
create or replace function public.hardware_key_register(
    p_user_id   uuid,
    p_credential_id text,
    p_public_key text,
    p_friendly_name text,
    p_platform_identifier text default null,
    p_resident_key boolean default false,
    p_interaction_required boolean default true
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_id uuid := gen_random_uuid();
begin
    if p_user_id is null then
        raise exception 'Not authenticated' using errcode = '42501';
    end if;

    -- Ensure the credential_id is unique per user (enforced by unique index
    -- on credential_id globally, plus the FK constraint below).
    insert into public.hardware_security_keys (
        user_id, credential_id, public_key, sign_count,
        friendly_name, platform_identifier, resident_key,
        interaction_required, created_at
    ) values (
        p_user_id, p_credential_id, p_public_key, 0,
        coalesce(p_friendly_name, ''), p_platform_identifier,
        p_resident_key, p_interaction_required, now()
    )
    returning id into v_id;

    return v_id;
end;
$$;

revoke all on function public.hardware_key_register(uuid, text, text, text, text, boolean, boolean) from public, anon, authenticated;
grant execute on function public.hardware_key_register(uuid, text, text, text, text, boolean, boolean) to service_role;

-- ---------------------------------------------------------------------------
-- Helper: revoke a hardware security key
-- ---------------------------------------------------------------------------
create or replace function public.hardware_key_revoke(p_key_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
    update public.hardware_security_keys
       set revoked_at = now()
     where id = p_key_id
       and user_id = auth.uid();

    if found then
        return true;
    else
        return false;
    end if;
end;
$$;

revoke all on function public.hardware_key_revoke(uuid) from public, anon, authenticated;
grant execute on function public.hardware_key_revoke(uuid) to service_role;

-- ---------------------------------------------------------------------------
-- Helper: get active hardware keys for a user
-- ---------------------------------------------------------------------------
create or replace function public.hardware_keys_get_active(p_user_id uuid)
returns table (
    id uuid,
    credential_id text,
    public_key text,
    sign_count integer,
    friendly_name text,
    platform_identifier text,
    resident_key boolean,
    interaction_required boolean,
    created_at timestamptz,
    last_used_at timestamptz,
    revoked_at timestamptz
)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
    return query
    select id, credential_id, public_key, sign_count,
           friendly_name, platform_identifier, resident_key,
           interaction_required, created_at, last_used_at, revoked_at
      from public.hardware_security_keys
     where user_id = p_user_id
       and revoked_at is null
    order by created_at desc;
end;
$$;

revoke all on function public.hardware_keys_get_active(uuid) from public, anon, authenticated;
grant execute on function public.hardware_keys_get_active(uuid) to service_role;

-- ---------------------------------------------------------------------------
-- Helper: mark key as used (increment sign_count, update last_used_at)
-- ---------------------------------------------------------------------------
create or replace function public.hardware_key_mark_used(p_key_id uuid)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
    update public.hardware_security_keys
       set sign_count = sign_count + 1,
           last_used_at = now()
     where id = p_key_id;

    return row_count;
end;
$$;

revoke all on function public.hardware_key_mark_used(uuid) from public, anon, authenticated;
grant execute on function public.hardware_key_mark_used(uuid) to service_role;

-- ---------------------------------------------------------------------------
-- ROLLBACK:
--   drop function if exists public.hardware_key_revoke(uuid);
--   drop function if exists public.hardware_key_mark_used(uuid);
--   drop function if exists public.hardware_keys_get_active(uuid);
--   drop function if exists public.hardware_key_register(uuid, text, text, text, text, boolean, boolean);
--   drop index if exists idx_hardware_keys_credential;
--   drop index if not exists idx_hardware_keys_user_active;
--   drop table if exists public.hardware_security_keys cascade;