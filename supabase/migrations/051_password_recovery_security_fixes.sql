-- Migration: 051_password_recovery_security_fixes.sql
-- ---------------------------------------------------------------------------
-- Follow-up hardening from the 2026-12-21 production readiness audit of the
-- password-recovery system (migrations 049 + 050):
--
--   1. Deterministic server-side session revocation RPC:
--      `@supabase/supabase-js@2.45.6` does not expose `admin.signOutAllSessions`
--      (the feature-detect in `password-recovery-complete` was a silent no-op).
--      `revoke_user_sessions(p_user_id)` explicitly deletes the user's rows
--      from `auth.sessions` and `auth.refresh_tokens` as a service_role-only
--      SECURITY DEFINER function.
--   2. Cross-challenge passkey token replay protection:
--      Enforce uniqueness of non-null `evidence_used_hash` on
--      `password_recovery_challenges` so the same passkey assertion/session
--      cannot satisfy two challenges issued within the 60s freshness window.
--   3. Defense-in-depth on `password_recovery_challenges`:
--      Ensure `anon` and `authenticated` hold zero direct privileges on all
--      recovery tables and privileged helper RPCs.
--
-- NOT DEPLOYED AUTOMATICALLY. Apply only after explicit owner authorization.
-- Reversible: see ROLLBACK at the end.
-- ---------------------------------------------------------------------------

-- 1. Cross-challenge evidence replay protection ------------------------------
create unique index if not exists idx_password_recovery_challenges_evidence_used
    on public.password_recovery_challenges (evidence_used_hash)
    where evidence_used_hash is not null;

-- 2. Service-role-only deterministic session revocation ----------------------
create or replace function public.revoke_user_sessions(p_user_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
    if p_user_id is null then
        return false;
    end if;

    -- Refresh tokens store user_id as varchar in GoTrue's schema; sessions use uuid.
    delete from auth.refresh_tokens where user_id = p_user_id::text;
    delete from auth.sessions where user_id = p_user_id;
    return true;
exception
    when insufficient_privilege then
        -- Fail honestly rather than pretending sessions were revoked; caller
        -- reports sessionsRevoked=false so the limitation is observable.
        return false;
end;
$$;

revoke all on function public.revoke_user_sessions(uuid) from public, anon, authenticated;
grant execute on function public.revoke_user_sessions(uuid) to service_role;

-- 3. Re-assert zero client privileges on recovery tables & helpers -----------
revoke all on public.password_recovery_rate_limits from anon, authenticated;
revoke all on public.password_recovery_challenges from anon, authenticated;
revoke all on public.password_recovery_audit from anon, authenticated;
revoke all on public.trusted_devices from anon, authenticated;
revoke all on public.authenticator_factors from anon, authenticated;

revoke execute on function public.find_user_by_identifier(text) from public, anon, authenticated;
revoke execute on function public.create_password_recovery_challenge(uuid, text, text, text) from public, anon, authenticated;
revoke execute on function public.password_recovery_audit_event(uuid, text, text, text) from public, anon, authenticated;
revoke execute on function public.expire_password_recovery_challenges() from public, anon, authenticated;

-- ROLLBACK:
--   drop function if exists public.revoke_user_sessions(uuid);
--   drop index if exists public.idx_password_recovery_challenges_evidence_used;
