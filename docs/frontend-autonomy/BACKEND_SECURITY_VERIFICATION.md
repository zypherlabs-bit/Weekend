# Backend Security Verification

**Date:** 2026-12-20

## Scope

Static, read-only security review of the Weekend backend source
(migrations, Edge Functions, RPC grants, RLS, storage, and the staging
guard) plus a secrets scan of the client source and tracked Git files. No
production change was made. Live runtime behaviour (hosted RLS/GoTrue/
Storage/Realtime) remains NOT TESTED and requires staging.

## Results

| # | Area | Result | Evidence |
|---|---|---|---|
| 1 | Service-role key exposure | **PASS** | `grep` of `lib/` for `SERVICE_ROLE`, `jwt_secret`, private-key/JWT patterns returned nothing. Edge Functions read `SUPABASE_SERVICE_ROLE_KEY` only from `Deno.env` (server-side) and never return it to a client or embed it in a bundle. |
| 2 | RLS bypass risks | **PASS (static)** | `047`/`048` enable RLS with no client policies on deletion tables; `service_role` bypass is intentional. Client-facing tables keep narrow policies from prior migrations. Fresh local replay validated the RLS matrix (79/79). |
| 3 | Privileged RPC execution | **PASS (static)** | 047 functions revoked from `public/anon/authenticated`, granted `service_role` only. 048: `record_like`, `get_nearby_profiles`, `get_received_likes` granted `authenticated` (correct, user-facing); `user_wants_notification` is `service_role`-only internal. All `SECURITY DEFINER` with pinned `search_path`. |
| 4 | Edge Function authentication | **PASS (static)** | Both deletion functions prove identity server-side (password re-auth via throwaway client) and never trust caller-supplied identity. Mobile path verifies `authUserId === userId`. Web path requires `verify_jwt=false` but re-authenticates with credentials. |
| 5 | Rate limiting | **PASS (static)** | `check_deletion_rate_limit` serialises on the key hash via `pg_advisory_xact_lock`; web endpoint applies 8/hr per (IP,email/action). Mobile deletion is additionally gated by mandatory password re-auth. |
| 6 | Token security | **PASS (static)** | `gen_random_bytes(32)` tokens stored only as SHA-256 digests; single-use atomic consume (`UPDATE ... WHERE ... RETURNING`); expiry enforced; `status_token_hash` retained post-completion is non-personal. |
| 7 | User enumeration | **PASS (static)** | Web endpoint returns identical generic errors for unknown email vs wrong password; status returns `not_found` for any bad reference/token. |
| 8 | Storage access | **PASS (static)** | `profile-photos` is private; deletion walks the user prefix with depth<=6 and 5000-object cap, fail-closed (no silent truncation). |
| 9 | Secrets in Git history / source | **PASS (static)** | `git grep` for JWT/private-key/`sk_live_` patterns found nothing in tracked files. Tracked secret-like files are only `.env.example` placeholders and `tools/play_store_audit/test_secrets.py` (a secrets *scan*, not secrets). `.env`, `supabase/.env`, `supabase_setup.ps1` are git-ignored. |
| 10 | Staging isolation | **PASS (static)** | `supabase/test/staging/guard.mjs` is fail-closed: refuses known production refs, requires positive staging identification (`STAGING_ALLOWED_PROJECT_REFS`), verifies JWT `ref` claims match the URL, refuses identical anon/service keys, never reads `.env`, and redacts credentials from logs. |

## Not verified (live runtime)

- Hosted PostgREST RLS enforcement, GoTrue password/MFA/passkey policies,
  Storage server MIME/size enforcement, Realtime authorisation, and Edge
  Function behaviour against a live project — all require staging.

## Conclusion

No secrets or credential-exposure defects were found in client source,
Edge Function source, or tracked Git files. The deletion lifecycle, RPC
grant model, token handling, and anti-enumeration measures are sound by
static review and (for the SQL layer) by fresh local replay. Live runtime
security certification is **NOT TESTED** pending a staging project.
