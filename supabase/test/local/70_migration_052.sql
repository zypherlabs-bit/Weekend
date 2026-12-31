-- ============================================================
-- Migration 052 regression: delete_user_account is service_role-only
-- ============================================================

\set ON_ERROR_STOP on

do $$
declare
    v_auth boolean;
    v_anon boolean;
    v_service boolean;
begin
    select has_function_privilege('authenticated', 'public.delete_user_account(uuid, text)', 'EXECUTE') into v_auth;
    select has_function_privilege('anon', 'public.delete_user_account(uuid, text)', 'EXECUTE') into v_anon;
    select has_function_privilege('service_role', 'public.delete_user_account(uuid, text)', 'EXECUTE') into v_service;

    perform harness.record('M052', 'authenticated denied EXECUTE on delete_user_account', not v_auth, 'auth=' || v_auth);
    perform harness.record('M052', 'anon denied EXECUTE on delete_user_account', not v_anon, 'anon=' || v_anon);
    perform harness.record('M052', 'service_role retains EXECUTE on delete_user_account', v_service, 'service=' || v_service);
end $$;

-- Even for their OWN user id, an authenticated caller cannot bypass the
-- password re-auth, 047 lifecycle and storage cleanup enforced by the
-- account-deletion Edge Functions.
set role authenticated;
select harness.act(harness.uid_a());
do $$
declare
    v_result jsonb;
begin
    begin
        v_result := public.delete_user_account(harness.uid_a(), 'bypass_attempt');
        perform harness.record('M052', 'authenticated cannot call delete_user_account for own id', false, v_result::text);
    exception when insufficient_privilege then
        perform harness.record('M052', 'authenticated cannot call delete_user_account for own id', true, 'permission denied');
    end;
end $$;
reset role;

-- The service-role path (used by the Edge Functions) still works.
-- Set the JWT role claim too: `auth.role()` in this harness reads the
-- request JWT claim rather than the PostgreSQL session role.
set role service_role;
select set_config('request.jwt.claim.role', 'service_role', false);
do $$
declare
    v_result jsonb;
begin
    v_result := public.delete_user_account(harness.uid_c(), 'user_request');
    perform harness.record('M052', 'service_role can execute delete_user_account', (v_result->>'success')::boolean, v_result::text);
end $$;
reset role;
