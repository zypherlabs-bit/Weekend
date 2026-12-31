# Weekend — Account Deletion Certification

**Execution date:** 2026-12-27  
**Target:** owner-confirmed Supabase project `ocypgybqfushqfzisnvs`

## Status: NOT CERTIFIED (blocked)

Account deletion was NOT exercised end-to-end in this session. Closing this item requires:

- `SUPABASE_SERVICE_ROLE_KEY` (BLK-02) — `auth.admin.deleteUser` / service-role deletion path is not available locally; `supabase/migrations/052_delete_user_account_service_role_only.sql` exists but was not deployed/applied against production.
- A disposable, owner-authorized deletion-test account (the `.env` documents `DEL_EMAIL=weekend.del.52f7d44a5d32@example.com` as owner-authorized for deletion, but its credentials were not used in this session).
- Two physical devices / app install for the client deletion flow (BLK-09).

The `scripts/live_supabase_e2e.py` account-deletion scenario mutates live production (owner-level SQL, cascade deletes, storage writes) and is fenced behind `WEEKEND_ALLOW_PROD_E2E=1` + a typed flag. It was NOT run.

## Certification statement

Account deletion (user confirmation, reauthentication, deletion workflow, data removal/anonymization, storage cleanup, session invalidation, deletion audit, post-deletion login behavior) is **NOT TESTED / NOT CERTIFIED**. It cannot be certified until BLK-02 and BLK-09 are resolved and explicit owner authorization is granted for any production-affecting deletion test.

No account was deleted and no production data was modified in this session.
