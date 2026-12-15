-- ============================================================
-- Weekend local Supabase-compatible bootstrap
-- ============================================================
-- Creates the minimum platform objects that a real Supabase project
-- provides before application migrations run:
--   * PostgREST roles (anon / authenticated / service_role / authenticator)
--   * auth schema + auth.uid()/auth.role()/auth.jwt()
--   * storage schema + buckets/objects + folder helpers
--   * supabase_realtime publication
--
-- It deliberately contains NO application objects. Migrations 001-040 are
-- applied on top, so the harness exercises the real schema, grants, RLS
-- policies, views, functions and triggers that production runs.
--
-- This file is for an isolated local/test database only. Never point it at a
-- Supabase project: it creates roles and schemas that already exist there.
-- ============================================================

\set ON_ERROR_STOP on

-- ------------------------------------------------------------
-- 1. API roles
-- ------------------------------------------------------------
do $$
begin
    if not exists (select 1 from pg_roles where rolname = 'anon') then
        create role anon nologin noinherit;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'authenticated') then
        create role authenticated nologin noinherit;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'service_role') then
        create role service_role nologin noinherit bypassrls;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'authenticator') then
        create role authenticator login noinherit password 'local-postgrest';
    end if;
end $$;

grant anon, authenticated, service_role to authenticator;

-- ------------------------------------------------------------
-- 1b. Supabase-style default privileges
-- ------------------------------------------------------------
-- A real Supabase project grants ALL on new public tables, functions and
-- sequences to the API roles through ALTER DEFAULT PRIVILEGES. Migrations
-- then revoke or narrow specific objects. Without this block the local
-- replay would be missing privileges that production really has (for
-- example direct RLS-protected access to messages, plans and blocks), and
-- the harness would prove a schema that does not exist.
alter default privileges for role postgres in schema public
    grant all on tables to anon, authenticated, service_role;
alter default privileges for role postgres in schema public
    grant all on functions to anon, authenticated, service_role;
alter default privileges for role postgres in schema public
    grant all on sequences to anon, authenticated, service_role;

-- ------------------------------------------------------------
-- 2. auth schema (Supabase contract used by the migrations)
-- ------------------------------------------------------------
create schema if not exists auth;

create table if not exists auth.users (
    id uuid primary key,
    email text,
    phone text,
    email_confirmed_at timestamptz,
    phone_confirmed_at timestamptz,
    raw_user_meta_data jsonb default '{}'::jsonb,
    raw_app_meta_data jsonb default '{}'::jsonb,
    banned_until timestamptz,
    deleted_at timestamptz,
    created_at timestamptz default now(),
    updated_at timestamptz default now(),
    last_sign_in_at timestamptz
);

-- Same contract as Supabase: PostgREST sets request.jwt.claims (JSON); direct
-- SQL harnesses set the individual request.jwt.claim.* GUCs. Both must work.
create or replace function auth.uid()
returns uuid
language sql
stable
as $$
    select coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub'
    )::uuid
$$;

create or replace function auth.role()
returns text
language sql
stable
as $$
    select coalesce(
        nullif(current_setting('request.jwt.claim.role', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role'
    )
$$;

create or replace function auth.email()
returns text
language sql
stable
as $$
    select coalesce(
        nullif(current_setting('request.jwt.claim.email', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'email'
    )
$$;

create or replace function auth.jwt()
returns jsonb
language sql
stable
as $$
    select coalesce(
        nullif(current_setting('request.jwt.claims', true), '')::jsonb,
        jsonb_build_object(
            'sub', nullif(current_setting('request.jwt.claim.sub', true), ''),
            'role', nullif(current_setting('request.jwt.claim.role', true), ''),
            'email', nullif(current_setting('request.jwt.claim.email', true), '')
        )
    )
$$;

-- Supabase installs extensions outside public; migration 025 expects this schema.
create schema if not exists extensions;
grant usage on schema extensions to anon, authenticated, service_role;

grant usage on schema auth to anon, authenticated, service_role;

-- ------------------------------------------------------------
-- 3. storage schema (only what the migrations and policies touch)
-- ------------------------------------------------------------
create schema if not exists storage;

create table if not exists storage.buckets (
    id text primary key,
    name text not null,
    owner uuid,
    public boolean default false,
    avif_autodetection boolean default false,
    file_size_limit bigint,
    allowed_mime_types text[],
    created_at timestamptz default now(),
    updated_at timestamptz default now()
);

create table if not exists storage.objects (
    id uuid primary key default gen_random_uuid(),
    bucket_id text references storage.buckets(id),
    name text,
    owner uuid,
    owner_id text,
    metadata jsonb,
    path_tokens text[] generated always as (string_to_array(name, '/')) stored,
    created_at timestamptz default now(),
    updated_at timestamptz default now(),
    last_accessed_at timestamptz
);

alter table storage.objects enable row level security;

create or replace function storage.foldername(name text)
returns text[]
language plpgsql
immutable
as $$
declare
    _parts text[];
begin
    select string_to_array(name, '/') into _parts;
    return _parts[1:array_length(_parts, 1) - 1];
end
$$;

create or replace function storage.filename(name text)
returns text
language plpgsql
immutable
as $$
declare
    _parts text[];
begin
    select string_to_array(name, '/') into _parts;
    return _parts[array_length(_parts, 1)];
end
$$;

create or replace function storage.extension(name text)
returns text
language plpgsql
immutable
as $$
declare
    _parts text[];
    _filename text;
begin
    select string_to_array(name, '/') into _parts;
    _filename := _parts[array_length(_parts, 1)];
    return reverse(split_part(reverse(_filename), '.', 1));
end
$$;

grant usage on schema storage to anon, authenticated, service_role;
grant all on storage.buckets, storage.objects to service_role;
-- A real Supabase project grants the API roles access to storage tables and
-- lets RLS policies decide what they may do. Mirror that here so the storage
-- policy tests exercise RLS rather than a missing table grant.
grant select, insert, update, delete on storage.objects to anon, authenticated;
grant select on storage.buckets to anon, authenticated;

-- ------------------------------------------------------------
-- 4. Realtime publication (10/38 add tables to it)
-- ------------------------------------------------------------
do $$
begin
    if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
        create publication supabase_realtime;
    end if;
end $$;

-- ------------------------------------------------------------
-- 5. Probes
-- ------------------------------------------------------------
\echo 'bootstrap: roles, auth, storage and realtime publication ready'
select current_setting('server_version') as postgres_version,
       (select default_version from pg_available_extensions where name = 'postgis')
           as available_postgis_version;
