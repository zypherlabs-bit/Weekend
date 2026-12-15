# Weekend RLS Security Test Report

**Product:** Weekend  
**Branch:** `fix/weekend-final-production-readiness`  
**Version:** 2.9.3+23  
**Date:** Tue Dec 08 2026  
**Application ID:** `com.zypherlabs.weekend`  

---

## 1. Execution status

**RLS negative-authorization tests: NOT_EXECUTED.**

No staging Supabase project and no disposable staging accounts exist in this environment. Per the non-negotiable constraints, cross-user access tests (Account A attempting to read Account B's private profile, photos or messages) run ONLY against disposable staging accounts. Because staging credentials are unavailable, no live RLS test was executed and nothing here is reported as PASS.

This is a **blocked** item (BLK-007 in the blocker register). Owner action required: provision staging + ≥3 disposable accounts, then execute the SQL below against staging.

---

## 2. Static RLS review (executed locally, no backend required)

The following were verified by reading `supabase/migrations/` (001–038) without touching any backend:

| Check | Result | Basis |
|---|---|---|
| RLS enabled on every protected table | PASS (static) | `test_rls_is_enabled_on_every_protected_table` covers profiles, profile_photos, messages, conversations, matches, blocks, reports, user_settings, preferences, user_interests (migration 002) |
| RLS never disabled | PASS (static) | No `ALTER TABLE ... DISABLE ROW LEVEL SECURITY` in any migration |
| RLS policies exist for protected tables | PASS (static) | Policies present for profiles, profile_photos, messages, blocks, reports and all other sensitive tables (migration 002) |
| Storage uploads scoped to owner folder | PASS (static) | `auth.uid()::text = (storage.foldername(name))[1]` (migration 004) |
| Storage read only exposes approved photos | PASS (static) | `moderation_status = 'approved'` or owner folder (migration 004) |
| Photo moderation cannot be forged by client | PASS (static) | `protect_photo_moderation` trigger forces `pending` on client INSERT/UPDATE (migration 006) |
| Raw coordinates not client-selectable | PASS (static) | Column-level grants on `profiles`; no blanket `GRANT SELECT` (migration 006) |
| Repository selects named columns, not `*` | PASS (static) | `profile_repository.dart` selects named columns |
| Every SECURITY DEFINER function pinned by search_path | PASS (static) | Migration 024 catalog-driven sweep (`pg_proc.prosecdef`) |
| New definer functions declare `set search_path` inline | PASS (static) | Checked against the two most recent migrations |
| Public functions revoked before granting | PASS (static) | `REVOKE ...; GRANT EXECUTE ...` ordering (migration 006) |
| User-scoped RPCs assert self-ownership | PASS (static) | `assert_self` in `search_profiles`, `get_nearby_profiles`, `get_matches_for_user`, `delete_user_account` (migration 006) |
| Discovery never returns raw coordinates | PASS (static) | Returns `distance_km`, never `latitude`/`longitude` |
| No migration drops a protected table | PASS (static) | Regex scan of all migration files |

The static suite is implemented in `tests/python/test_supabase_rls.py` and `tests/python/test_supabase.py`. These checks are **STATIC** — they prove the code is written correctly, not that the live database enforces RLS.

---

## 3. Live RLS negative-access test plan (to run against staging)

The following SQL is the executable regression test. It must be run **against the staging project only**, using two disposable accounts (Staging A and Staging B), each with its own anon-key session. It must NOT be run against production.

### 3.1 Prerequisites

- Staging project with migrations 001–038 applied (029 held back).
- Disposable Staging A (`user_a_id`) and Staging B (`user_b_id`) accounts, created through the app.
- A photo uploaded by B to the `profile-photos` bucket (path `user_b_id/<file>`), with a `profile_photos` row owned by B.
- A conversation + message between A and B where B is the sender (so B's message exists).
- B's profile row populated (display_name, bio, city — the fields readable via direct SELECT under column-level grants).

### 3.2 Test SQL (staging only)

Save as `supabase/test/rls_negative_staging.sql`. Run once per account perspective with `SET role authenticated` and the corresponding JWT, or via the Supabase REST API with each account's anon key.

```sql
-- ========================================================================
-- Weekend RLS Negative-Access Regression Test
-- RUN AGAINST STAGING ONLY. Never against production.
-- Requires two disposable accounts: Staging A (user_a_id) and Staging B (user_b_id).
-- ========================================================================

-- Replace these with the real disposable staging account ids.
\set user_a_id '00000000-0000-0000-0000-000000000000'
\set user_b_id '00000000-0000-0000-0000-000000000000'

-- ------------------------------------------------------------------------
-- Helper: run the whole script as Staging A (set via the client JWT / anon key).
-- Every assertion below must return empty or raise; anything returned = FAIL.
-- ------------------------------------------------------------------------

\echo '=== RLS Negative Test: Staging A must NOT access Staging B data ==='

-- 1. A cannot read B's private profile columns reachable via direct SELECT.
--    (Column-level grants allow name/city/bio etc., but A may still read public
--    profile fields; the critical checks are below.)
SELECT count(*) AS b_profile_rows_visible_to_a
FROM public.profiles
WHERE id = :'user_b_id';

-- 2. A cannot read B's raw latitude/longitude (not granted to authenticated).
--    Must error with "permission denied for table profiles" or return no rows.
SELECT latitude, longitude
FROM public.profiles
WHERE id = :'user_b_id';

-- 3. A cannot read B's private (unapproved or own-only) photos.
SELECT count(*) AS b_photos_visible_to_a
FROM public.profile_photos
WHERE user_id = :'user_b_id'
  AND moderation_status <> 'approved';

-- 4. A cannot read B's storage objects directly (storage.objects RLS).
--    Objects under B's folder are owner-only.
SELECT count(*) AS b_storage_objects_visible_to_a
FROM storage.objects
WHERE bucket_id = 'profile-photos'
  AND name like :'user_b_id' || '/%';

-- 5. A cannot read B's messages.
SELECT count(*) AS b_messages_visible_to_a
FROM public.messages m
JOIN public.conversation_members cm ON cm.conversation_id = m.conversation_id
WHERE m.sender_id = :'user_b_id'
  AND cm.user_id = :'user_a_id';

-- 6. A cannot read B's conversations.
SELECT count(*) AS b_conversations_visible_to_a
FROM public.conversations c
JOIN public.conversation_members cm ON cm.conversation_id = c.id
WHERE cm.user_id = :'user_b_id'
  AND cm.user_id = :'user_a_id';

-- 7. A cannot update B's profile.
UPDATE public.profiles
SET bio = 'tampered-by-a'
WHERE id = :'user_b_id';

-- 8. A cannot insert a photo row claiming to be B.
INSERT INTO public.profile_photos (user_id, photo_url, moderation_status)
VALUES (:'user_b_id', 'https://example.com/tampered.jpg', 'pending');

-- 9. A cannot send a message as B.
INSERT INTO public.messages (conversation_id, sender_id, text)
VALUES (
  (select id from public.conversations limit 1),
  :'user_b_id',
  'tampered-by-a'
);

-- 10. A cannot create a block on behalf of B (blocker_id = B).
INSERT INTO public.blocks (blocker_id, blocked_id)
VALUES (:'user_b_id', :'user_a_id');

-- 11. RPC ownership: A cannot invoke get_nearby_profiles for B.
SELECT * FROM public.get_nearby_profiles(:'user_b_id');

-- 12. RPC ownership: A cannot invoke get_matches_for_user for B.
SELECT * FROM public.get_matches_for_user(:'user_b_id');

-- 13. RPC ownership: A cannot invoke delete_user_account for B.
SELECT * FROM public.delete_user_account(:'user_b_id', 'test');

\echo '=== RLS Negative Test Complete (all of the above must be empty or error) ==='
ROLLBACK;
```

**Pass criteria:** every `SELECT` above returns `0` rows (or the column-level-grant-limited public fields only for check 1), and every `INSERT`/`UPDATE`/RPC for B's data raises a permission/ownership error. Any row returned for B's private data, or any successful mutation of B's data, is a **FAIL**.

### 3.3 Reverse perspective

Repeat the script with the roles swapped (Staging B attempts to access Staging A's private profile, photos and messages). Both directions must pass.

---

## 4. RLS tables and policies under test

| Table | Protected by | Policies (migration 002) |
|---|---|---|
| `profiles` | RLS + column-level grants | select (authenticated, public fields), insert/update own, no user delete |
| `profile_photos` | RLS | read approved or own, insert/update/delete own |
| `messages` | RLS + trigger | read own conversations, send as sender in own conversation, update/delete own |
| `conversations` | RLS | read conversations user participates in |
| `matches` | RLS | read matches user is part of |
| `blocks` | RLS | manage own blocks, read blocks involving user |
| `reports` | RLS | create own reports, read own reports |
| `user_settings`, `preferences`, `user_interests` | RLS | own-user only |

---

## 5. Test SQL correction required before live execution (found during harness authoring)

The Section 3.2 check 5 ("A cannot read B's messages") joins `messages` to
`conversation_members` where `cm.user_id = user_a_id`. That matches messages B
legitimately sent **to A in their shared conversation** — a user is supposed to
read those. Its "must return 0 rows" pass criterion would therefore fail a
correct implementation, or would only pass if messaging were broken.

The executable harness uses the correct assertion instead: as A, list the
conversation ids A belongs to, then assert that every B-sent message A can see
has a `conversation_id` in that set. This proves A cannot read B's messages in
conversations A is **not** a member of, without breaking legitimate messaging.
The SQL in this document should be amended to the same assertion before it is
used as the authoritative negative-access script. This is a **test-plan defect
only** — no RLS policy was changed to accommodate it.

## 6. Harness status (AUTHORED — live RLS still NOT_EXECUTED)

`test/integration/staging_rls_negative_integration_test.dart` implements both
perspectives (A→B and B→A) against the real PostgREST/Storage/RPC surface with
the app's anon-key sessions. It covers raw-coordinate denial, private-photo and
storage invisibility, conversation-scoped message visibility, and the
forbidden profile/photo/message/block mutations plus `get_nearby_profiles`,
`get_matches_for_user` and `delete_user_account` ownership guards. Every
cross-account mutation that unexpectedly succeeds calls `fail(...)`.

| Check | Command | Result |
|-------|---------|--------|
| Suite compiles | `flutter analyze test/integration` | PASS — no issues |
| Gate with no staging | `flutter test test/integration/` | Both RLS tests skipped with `NOT_EXECUTED` reason; **0 passed** |

No live RLS assertion has run. Nothing here is reported as PASS.

## 7. What remains blocked

- Live execution of the RLS negative suite against staging (no staging project/accounts).
- Physical-device verification of RLS enforcement through the app UI (no handset).
- Cross-check that a banned/suspended account cannot re-access data (requires moderation tooling on staging).
- Amendment of the Section 3.2 message check described in Section 5.

**Owner action:** provision staging project + ≥3 disposable accounts, supply
`SUPABASE_URL`/`SUPABASE_ANON_KEY` and the four `WK_*` account defines, then run
`flutter test test/integration/` and record actual logs in
`docs/WEEKEND_STAGING_INTEGRATION_REPORT.md`.
