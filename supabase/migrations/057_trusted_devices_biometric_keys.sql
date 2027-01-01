-- Migration: 057_trusted_devices_biometric_keys.sql
-- ---------------------------------------------------------------------------
-- Add biometric device-bound key columns to trusted_devices.
-- The existing trusted_devices table uses a symmetric 256-bit key (key_hash,
-- key_ciphertext, key_iv) for the HMAC challenge-response in the
-- Trusted-Device Approval method (method 3). These new columns store the
-- asymmetric Keystore key public information for the Biometric + Device-Bound
-- Recovery method (method 1). A key_type flag disambiguates the two uses.
--
-- Security properties
--   * RLS stays enabled; only service_role and owner-authenticated RPCs
--     may write. The key_type column is not user-settable from the client.
--   * public_key, key_id, and key_algorithm are read-only for the owner;
--     only the Edge Function may insert/update these fields during
--     enrollment.
--   * key_progression is an atomic counter for replay prevention.
--
-- Reversible: ALTER TABLE in reverse (drop columns).

-- ---------------------------------------------------------------------------
-- Add biometric key columns to trusted_devices
-- ---------------------------------------------------------------------------
alter table public.trusted_devices
    add column if not exists key_type text not null default 'symmetric'
    check (key_type in ('symmetric', 'asymmetric'));

comment on column public.trusted_devices.key_type
    '"symmetric" = 256-bit HMAC key for trusted-device approval (method 3).
     "asymmetric" = Android Keystore key pair public info for biometric recovery (method 1).';

alter table public.trusted_devices
    add column if not exists public_key text;  -- raw public key material (SPKI/SER), base64url

comment on column public.trusted_devices.public_key
    'Asymmetric Keystore public key (SPKI format, base64url). Stored only when key_type="asymmetric".';

alter table public.trusted_devices
    add column if not exists key_id text;  -- Android Keystore key identifier

comment on column public.trusted_devices.key_id
    'Android Keystore key identifier (encrypted Alpesque). Stored only when key_type="asymmetric".';

alter table public.trusted_devices
    add column if not exists key_algorithm text;  -- e.g. "EC", "RSA"

comment on column public.trusted_devices.key_algorithm
    'Public key algorithm. Stored only when key_type="asymmetric".';

alter table public.trusted_devices
    add column if not exists key_progression integer not null default 0;

comment on column public.trusted_devices.key_progression
    'Monotonically increasing counter for replay prevention of challenges.';

-- ---------------------------------------------------------------------------
-- Index for fast lookup of asymmetric keys
-- ---------------------------------------------------------------------------
create index if not exists idx_trusted_devices_asymmetric
    on public.trusted_devices (user_id)
    where key_type = 'asymmetric' and revoked_at is null;

-- ---------------------------------------------------------------------------
-- Helper: register an asymmetric (biometric-bound) key on a trusted device
-- ---------------------------------------------------------------------------
create or replace function public.trusted_device_register_asymmetric(
    p_user_id   uuid,
    p_key_id text,
    p_public_key text,
    p_key_algorithm text
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_device_id uuid;
begin
    -- Find the user's trusted device that will receive the key registration.
    -- In practice the app knows which device (e.g. by platform identifier or
    -- last registered at), or we update the most recent active device.
    update public.trusted_devices
       set key_id = p_key_id,
           public_key = p_public_key,
           key_algorithm = p_key_algorithm,
           key_type = 'asymmetric',
           key_progression = 0,
           updated_at = now()
     where user_id = p_user_id
       and key_type = 'symmetric'  -- only upgrade existing symmetric devices
       and revoked_at is null
     order by registered_at desc
     limit 1;

    GET DIAGNOSTICS v_device_id = ROW_COUNT;

    -- If no existing symmetric device found, create a placeholder entry.
    -- The app will have already created the device during onboarding, so
    -- this path should rarely execute.
    if v_device_id = 0 then
        insert into public.trusted_devices (
            user_id, device_name, device_fingerprint,
            key_type, key_id, public_key, key_algorithm, key_progression,
            registered_at, is_active, revoked_at
        ) values (
            p_user_id, 'Unknown Device', '',
            'asymmetric', p_key_id, p_public_key, p_key_algorithm, 0,
            now(), true, null
        );
        return (select id from public.trusted_devices where user_id = p_user_id and key_type = 'asymmetric' order by registered_at desc limit 1);
    end if;

    return v_device_id;
end;
$$;

revoke all on function public.trusted_device_register_asymmetric(uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.trusted_device_register_asymmetric(uuid, text, text, text) to service_role;

-- ---------------------------------------------------------------------------
-- Helper: update key progression for replay prevention
-- ---------------------------------------------------------------------------
create or replace function public.trusted_device_update_progression(p_device_id uuid)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
    update public.trusted_devices
       set key_progression = key_progression + 1
     where id = p_device_id;

    get diagnostics = row_count;
    return row_count;
end;
$$;

revoke all on function public.trusted_device_update_progression(uuid) from public, anon, authenticated;
grant execute on function public.trusted_device_update_progression(uuid) to service_role;

-- ---------------------------------------------------------------------------
-- ROLLBACK:
--   drop index if exists idx_trusted_devices_asymmetric;
--   alter table public.trusted_devices drop column if exists key_progression;
--   alter table public.trusted_devices drop column if exists key_algorithm;
--   alter table public.trusted_devices drop column if exists key_id;
--   alter table public.trusted_devices drop column if exists public_key;
--   alter table public.trusted_devices drop column if exists key_type;
--   drop function if exists public.trusted_device_register_asymmetric(uuid, text, text, text);
--   drop function if exists public.trusted_device_update_progression(uuid);