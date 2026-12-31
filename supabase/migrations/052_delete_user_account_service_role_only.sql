-- ============================================================
-- 052: delete_user_account must be service_role-only
-- ============================================================
-- 006/038 granted EXECUTE on public.delete_user_account(uuid, text)
-- to `authenticated` (009 then added `assert_self`, so a user could
-- only pass their own UUID). That self-only guard is NOT sufficient:
-- calling the RPC directly through PostgREST with a live JWT deletes
-- referrals, verification_requests, plans, photos rows and writes a
-- moderation_events row while bypassing every control enforced by the
-- `account-deletion` / `account-deletion-web` Edge Functions:
--   * password re-authentication (no proof the person at the keyboard
--     owns the account),
--   * the auditable 047 deletion lifecycle (create/consume/mark),
--   * recursive private Storage object removal,
--   * auth.users deletion and session revocation.
-- It therefore leaves a half-deleted account whose auth identity and
-- private photos survive. The Flutter app NEVER calls this RPC
-- directly; only the service-role Edge Functions do.
--
-- This migration revokes EXECUTE from authenticated, anon and public,
-- retaining only service_role (and the owner). It is idempotent.

revoke all on function public.delete_user_account(uuid, text) from public, anon, authenticated;
grant execute on function public.delete_user_account(uuid, text) to service_role;

do $$
begin
    if has_function_privilege('authenticated', 'public.delete_user_account(uuid, text)', 'EXECUTE')
       or has_function_privilege('anon', 'public.delete_user_account(uuid, text)', 'EXECUTE')
       or not has_function_privilege('service_role', 'public.delete_user_account(uuid, text)', 'EXECUTE') then
        raise exception '052 failed: delete_user_account must be service_role-only';
    end if;
end $$;

comment on function public.delete_user_account(uuid, text) is
    'Service-role-only database cleanup step of the audited account-deletion Edge Function; never callable directly by authenticated clients.';
