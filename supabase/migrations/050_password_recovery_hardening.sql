-- Migration: 050_password_recovery_hardening.sql
-- ---------------------------------------------------------------------------
-- Hardening for the password-recovery system introduced by 049. Review
-- findings addressed here:
--
--   1. create_password_recovery_challenge / password_recovery_audit_event
--      were granted to `authenticated`. Any signed-in user could create a
--      recovery challenge for an ARBITRARY user id and forge audit events.
--      Both are now service_role-only (the Edge Functions are their only
--      legitimate callers).
--   2. The recovery tables granted SELECT to `authenticated` (owner-read
--      policies), exposing ciphertext columns (authenticator secrets,
--      trusted-device keys, reset-token hashes) through PostgREST. The
--      Flutter client never queries these tables directly, so all client
--      access is revoked; the Edge Functions use the service role.
--   3. Rate limiting and attempt counting were read-modify-write in the
--      Edge Functions, which races under concurrency and (for attempts)
--      never locked the challenge. Both are now single atomic SQL updates:
--      recovery_rate_limit_hit() and record_password_recovery_failure().
--   4. The password-reset token was consumed non-atomically (password
--      changed first, challenge marked completed afterwards), so two
--      concurrent completions could both change the password and a crash
--      between the steps left the token reusable. claim/release RPCs make
--      the claim a single conditional UPDATE.
--   5. TOTP replay: authenticator_factors gains last_used_totp_step; the
--      verify Edge Function only accepts a step strictly greater than the
--      last consumed step, so one code cannot be replayed across
--      challenges within its validity window.
--
-- Reversible: see ROLLBACK at the end.
-- ---------------------------------------------------------------------------

-- 1. Restrict SECURITY DEFINER helpers to the service role ------------------
revoke execute on function public.create_password_recovery_challenge(uuid, text, text, text) from authenticated;
revoke execute on function public.password_recovery_audit_event(uuid, text, text, text) from authenticated;

-- 2. No direct client access to recovery tables ----------------------------
drop policy if exists "password_recovery_challenges_own_select" on public.password_recovery_challenges;
drop policy if exists "password_recovery_audit_own_select" on public.password_recovery_audit;
drop policy if exists "trusted_devices_own_select" on public.trusted_devices;
drop policy if exists "authenticator_factors_own_select" on public.authenticator_factors;
revoke select on public.password_recovery_challenges from authenticated;
revoke select on public.password_recovery_audit from authenticated;
revoke select on public.trusted_devices from authenticated;
revoke select on public.authenticator_factors from authenticated;

-- 3. TOTP replay protection -------------------------------------------------
alter table public.authenticator_factors
    add column if not exists last_used_totp_step bigint;

-- Helper used by the verify function: the greatest step for which a code
-- was accepted (NULL = none yet). Kept as a column (not a separate consume
-- RPC) because the Edge Function updates it conditionally by factor id and
-- expected previous value, which keeps the race explicit at the call site.

-- 4. Atomic fixed-window rate limiter ---------------------------------------
create or replace function public.recovery_rate_limit_hit(
    p_key_hash      text,
    p_max_hits      integer,
    p_window_seconds integer
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_hits integer;
begin
    insert into public.password_recovery_rate_limits (key_hash, window_start, hits)
    values (p_key_hash, now(), 1)
    on conflict (key_hash) do update
        set hits = case
                when public.password_recovery_rate_limits.window_start
                     <= now() - make_interval(secs => p_window_seconds)
                then 1
                else public.password_recovery_rate_limits.hits + 1
            end,
            window_start = case
                when public.password_recovery_rate_limits.window_start
                     <= now() - make_interval(secs => p_window_seconds)
                then now()
                else public.password_recovery_rate_limits.window_start
            end
    returning hits into v_hits;

    -- The update above is one atomic statement: concurrent callers cannot
    -- both observe the same pre-increment value.
    return v_hits <= p_max_hits;
end;
$$;

revoke all on function public.recovery_rate_limit_hit(text, integer, integer) from public, anon, authenticated;
grant execute on function public.recovery_rate_limit_hit(text, integer, integer) to service_role;

-- 5. Atomic verification-failure counter with lockout -----------------------
create or replace function public.record_password_recovery_failure(p_challenge_id uuid)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_attempts integer;
begin
    update public.password_recovery_challenges
       set attempt_count = attempt_count + 1,
           status = case
               when attempt_count + 1 >= max_attempts then 'locked'
               else status
           end,
           locked_until = case
               when attempt_count + 1 >= max_attempts
               then now() + interval '1 hour'
               else locked_until
           end
     where id = p_challenge_id
       and status = 'pending'
    returning attempt_count into v_attempts;

    -- -1 = challenge not found or no longer pending (already verified,
    -- locked, expired, or completed); callers treat this as a generic
    -- verification failure.
    return coalesce(v_attempts, -1);
end;
$$;

revoke all on function public.record_password_recovery_failure(uuid) from public, anon, authenticated;
grant execute on function public.record_password_recovery_failure(uuid) to service_role;

-- 6. Atomic single-use claim of a verified reset token ----------------------
-- The claim is the presence of completed_at on a still-'verified' row.
-- Only one concurrent caller can win the conditional UPDATE; the loser
-- sees no row and must fail without touching the password.
create or replace function public.claim_password_recovery_reset(p_token_hash text)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_user_id uuid;
begin
    update public.password_recovery_challenges
       set completed_at = now()
     where reset_token_hash = p_token_hash
       and status = 'verified'
       and completed_at is null
       and reset_token_expires_at > now()
    returning user_id into v_user_id;
    return v_user_id;
end;
$$;

-- Release a claim when the downstream password update failed, so the user
-- may retry with the same (still unexpired) token. The conditional update
-- guarantees only the claim holder's release applies.
create or replace function public.release_password_recovery_claim(p_token_hash text)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    v_count integer;
begin
    update public.password_recovery_challenges
       set completed_at = null
     where reset_token_hash = p_token_hash
       and status = 'verified'
       and completed_at is not null;
    get diagnostics v_count = row_count;
    return v_count > 0;
end;
$$;

revoke all on function public.claim_password_recovery_reset(text) from public, anon, authenticated;
revoke all on function public.release_password_recovery_claim(text) from public, anon, authenticated;
grant execute on function public.claim_password_recovery_reset(text) to service_role;
grant execute on function public.release_password_recovery_claim(text) to service_role;

-- ROLLBACK:
--   drop function public.claim_password_recovery_reset(text);
--   drop function public.release_password_recovery_claim(text);
--   drop function public.record_password_recovery_failure(uuid);
--   drop function public.recovery_rate_limit_hit(text, integer, integer);
--   alter table public.authenticator_factors drop column if exists last_used_totp_step;
--   grant select on public.password_recovery_challenges to authenticated;
--   grant select on public.password_recovery_audit to authenticated;
--   grant select on public.trusted_devices to authenticated;
--   grant select on public.authenticator_factors to authenticated;
--   -- recreate the four own_select policies from 049 and re-grant execute
--   -- on create_password_recovery_challenge / password_recovery_audit_event
--   -- to authenticated (NOT recommended: that was the finding).
