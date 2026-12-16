# Backend Verification Report — Weekend 2.10.1+25

## Scope
Verification of the established Supabase backend architecture used by the
release build. Per the owner's instruction, no separate staging project was
created and staging is NOT a prerequisite. Only safe, non-destructive,
repository-based checks were performed. **No database connection, query,
migration, RLS change or data modification was executed.**

## Checks performed
- Identified the backend configuration actually compiled into the release
  artifacts using non-secret values only.
- Inventoried all migrations, RLS policies, storage policies, edge functions,
  realtime publications, foreign keys, indexes and grants.
- Reviewed input validation, rate limiting and account-deletion cleanup.
- Ran the repository's Node guard tests for staging/production target safety.

## Actual results

### Project identity (non-secret)
- Project ref / host: **`ocypgybqfushqfzisnvs.supabase.co`**.
- Present in `.env` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`), `admin/data/policy.json`,
  `docs/passkeys.md` and release documentation.
- Compiled into the APK (raw-byte search) and into the AAB native libraries and
  manifest. The WebAuthn relying-party ID in the built manifest is the same host.
- No service-role key exists in `.env`; no service-role key appears in source.
- Dart reads configuration only from `--dart-define` values with placeholder
  rejection, and release builds fail closed when unconfigured.

### Migrations
- 46 forward migrations, numbered 001–028 and 030–046. **029 is intentionally
  held** (vendor-owned `spatial_ref_sys`, documented BLOCKED).
- No duplicate numbers and no seed files. No down/reverse migrations; several
  files explicitly declare forward-fix-only.
- Clean-replay defects are documented and shimmed by the local harness:
  migration 006 grants columns created only in 012, and 003→006 changes OUT
  columns of two functions.

### RLS and policies
- RLS enabled on 22 core tables in migration 002, and on ads, interests, MFA
  recovery codes, device tokens, entitlement tables, opening moves, support
  tickets, email/auth tables and `profile_requirements` in later migrations.
- Migration 046 scopes profile SELECT to the owner or
  `can_view_profile_media()`, and hardens storage reads.
- `profile-requirements` uses `USING (true)` but is a read-only singleton with
  no user data, scoped `to authenticated`.
- Tables deliberately without client policies are service-role/internal only.

### Storage
- Single private bucket `profile-photos`, 10 MB, MIME `image/jpeg|png|webp`.
- All four policies scoped `to authenticated`, reject `..` and `.` path
  segments, and (046) require the first path segment to equal the photo row owner.
- Only approved photos are queried by the client; photo URLs are short-lived
  signed URLs from `get-photo-urls`.

### Edge functions (10)
| Function | Authorisation |
|---|---|
| `account-deletion` | JWT + password re-auth via anon client; service role for RPC/admin |
| `send-notification` | Caller JWT; re-derives relationship, checks blocks/settings |
| `get-photo-urls` | JWT verified; path allowlist; ownership/state/block rules; max 50 paths |
| `serve-ad` | JWT + ownership; HTTPS host allowlist |
| `translate-message`, `photo-verification`, `icebreaker`, `date-ideas` | JWT + membership/shape caps |
| `passkey-register`, `passkey-authenticate` | Retired; hard HTTP 410 |

No active function unconditionally trusts caller input. All currently use
`Access-Control-Allow-Origin: *`.

### Realtime, FKs, indexes
- `supabase_realtime` includes messages, conversations, notifications,
  conversation_members, likes and matches. No `REPLICA IDENTITY` statements.
- Core FKs cascade on user deletion; `set null` for report/photo refs.
- Unique constraints prevent duplicate likes, matches, blocks and referrals.
- Broad index coverage added across 001–046; `046` adds a unique storage-path index.

### Validation / rate limits
- Message anti-flood 20/min/sender; reports 20/day with dedupe; support tickets
  5/24h; `search_profiles` validates distance/age/coordinates and caps page size.
- `auth_rate_limit`, `email_suppression` are service-role-only tables.

### User deletion
- `handle_user_deletion()` BEFORE DELETE on `auth.users` clears dependent rows;
  cascades handle the rest.
- `delete_user_account(p_user_id)` is SECURITY DEFINER with self-assertion and a
  service-role path; the edge function performs password re-auth, recursive
  storage cleanup, then deletes the auth user.

### Guard tests
- 24 Node guard tests PASS: staging tooling refuses production URLs/keys,
  refuses free-text GO evidence, and never leaks DB passwords.

## Issues discovered
- Held migration 029 (`spatial_ref_sys`) is vendor-blocked.
- Residual risks F6-R (`get_nearby_profiles` missing banned-caller check),
  F9-R (deterministic referral codes), F12 (default-ALL grants), F14-R (no
  per-caller Gemini rate limits), FL-12 (HMAC keyed with public anon key),
  D1 (no Play Integrity). Fixes are gated on owner-authorised production changes.
- Realtime lacks explicit `REPLICA IDENTITY` for DELETE payloads.

## Fixes completed
None applied to the live backend. By design, this audit did not modify
production data, run migrations or change RLS policies.

## Outstanding blockers / NOT VERIFIED
- **BLOCKED:** live RLS policy state, storage policy state, realtime publication,
  edge-function deployment versions, auth provider settings and data content.
- **NOT VERIFIED:** migration 028 adult floor applied on the live project.
- **BLOCKED:** backup/restore verification and production migration authorisation.

## Production migration and backup readiness
- No backup was taken or verified in this work.
- No migration was applied and no RLS policy was changed.
- Any future production change requires: verified backup + restore test, written
  owner authorisation, a named change window, and read-only pre-checks.
- Migration 029 additionally requires vendor action on `spatial_ref_sys`.

## Exact next steps
1. Obtain written authorisation for read-only live verification (OA-10).
2. Record the live project identity, auth settings and policy state here.
3. Verify backup/restore before any migration (OA-11).
4. Triage residual risks and schedule owner-approved fixes (OA-13).
5. Do not point the release build at any invented staging or local backend.
