# Weekend — Appwrite Security Architecture (Proposed, Conditional)

**Date:** 2026-12-31
**Status:** This is the architecture that WOULD be required if migration were
approved. It is documented to make the NO-GO decision concrete. It was **not
implemented** (no Appwrite environment available).

## Approach A — Appwrite TablesDB (rejected)

- No PostGIS → geodesic distance must be reimplemented in application code
  (Haversine in a function), losing the indexed spatial queries and reintroducing
  the precision/edge-case risks already mitigated by PostGIS.
- No SQL triggers or advisory locks → the concurrency-safe match creation
  (`check_mutual_like` + `pg_advisory_xact_lock` + unique constraints) must be
  rewritten as Appwrite Functions with application-level idempotency/locking.
- No RLS → every collection must get table-level + row-level permissions that
  do **not** cleanly express "only matched users can read a conversation" or
  "discovery eligibility".
- **Rejected:** loses core functionality without resolving EXT-04.

## Approach B — Appwrite Auth + Managed PostgreSQL (preferred if GO)

If Appwrite's managed PostgreSQL actually exposes PostGIS and a usable
connection role, the target shape would be:

1. **Auth:** Appwrite Auth (email/password); passkeys and TOTP **re-enrolled**
   (they cannot be migrated).
2. **Database:** Appwrite Managed PostgreSQL, schema replayed from the existing
   migrations **with the `auth.uid()` calls replaced** by a `current_user_id()`
   helper populated from the authenticated session (via an Appwrite Function
   or a trusted `SET` of `app.current_user`).
3. **Authorization:** keep RLS, but drive it from `app.current_user` instead of
   `auth.uid()`. This is the single largest rewrite (317 references).
4. **Storage:** Appwrite Storage bucket `profile-photos`, signed URLs for
   private photos.
5. **Functions:** port the 16 Deno functions to Appwrite Functions runtimes.
6. **Realtime:** Appwrite Realtime for chat/messages.
7. **Admin:** Next.js dashboard authenticated against Appwrite with server-side
   role verification and scoped API keys (never in the client bundle).

### Required security controls (non-negotiable)

- Restrictive permissions by default; no table-wide authenticated grants.
- Server API keys only on trusted infrastructure; never in Flutter/JS.
- Server-side ownership + relationship checks for every mutation.
- Rate limits on auth, likes, messages, uploads, discovery.
- Admin endpoints gated by server-side role verification.
- Abuse monitoring + audit logs.

### Open questions that block GO

- Does Appwrite Managed PostgreSQL support `postgis` and arbitrary extensions?
- Does it expose a role with `CREATE EXTENSION` / `ALTER TABLE` / trigger
  privileges, and can RLS reference a session-local user id?
- What is the managed-PostgreSQL backup/PITR and connection-pooling story?

Until these are verified in a real Appwrite environment, Approach B remains
**unverifiable**, which is one of the reasons the overall decision is NO-GO.
