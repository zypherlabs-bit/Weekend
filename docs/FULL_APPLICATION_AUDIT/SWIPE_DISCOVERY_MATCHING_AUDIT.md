# Weekend Full Application Audit — Swipe, Discovery & Matching Audit

**Verdict: VERIFIED (code-level). Live integration not tested (no Supabase credentials).**

## A. Discovery feed

### Implementation
- Flutter: `DiscoveryRepository.loadDiscoveryProfiles()` (discovery_repository.dart:27)
- Backend: `get_nearby_profiles` RPC (migration 048, section 6)
- Distance: computed server-side via PostGIS `ST_Distance` on approximate coordinates
- Coordinates never leave the database; client receives only `distance_km`

### Verified correctness
- ✅ Profiles fetched via server-side RPC (`get_nearby_profiles`), not client-filtered
- ✅ Location-based discovery (viewer's own stored position or travel destination)
- ✅ Distance calculations server-side (PostGIS geography)
- ✅ Age and preference filters applied in SQL (`p_age_min`, `p_age_max`, `p_preferred_genders`)
- ✅ Ineligible profiles excluded: deleted (`auth_user_state.deleted_at`), banned (`banned_until > now()`), not adult (`date_of_birth < 18`), no display name, no DOB, `dating_profile_activated = false`, snoozed, incognito (unless they liked viewer), recently passed, already liked, already matched, reported by viewer
- ✅ Blocked users excluded in BOTH directions (`blocker_id = viewer OR blocked_id = viewer`)
- ✅ Pagination (`p_limit` capped 1-50, `p_offset`)
- ✅ Empty state: returns empty list; repository returns `[]` on error (never fabricates)
- ✅ Network errors recover: exceptions caught, empty list returned (error state surfaced via `reachedEnd: false` in search)
- ✅ Duplicate profiles prevented: `likes`, `passes`, `matches`, `blocks`, `reports` all excluded via `NOT EXISTS`

### Indexes supporting discovery
`idx_likes_liker_created`, `idx_likes_liked_created`, `idx_passes_user_created`,
`idx_matches_user_a`, `idx_matches_user_b`, `idx_conversations_match`.

## B. Swipe gestures

### Implementation
- Like: `MatchRepository.recordLike()` -> `record_like` RPC (migration 026/032/048)
- Pass: `MatchRepository.recordPass()` -> `record_pass` RPC
- Like outcome: `LikeOutcome` enum (matched / recorded / failed) — distinguishes three states
- Unmatch: `MatchRepository.unmatchMatch()` -> `unmatch_match` RPC (deletes match + cascades)

### Verified correctness
- ✅ Gesture recognition and animation handled in Flutter deck widgets (card removal on animation completion)
- ✅ Button and gesture consistency: both route through `record_like`/`record_pass`
- ✅ No duplicate swipe requests: `record_like` upserts on `(liker_id, liked_id)` unique constraint
- ✅ No lost swipe actions: `LikeOutcome.failed` puts the card back on the deck
- ✅ No incorrect profile after swipe: next profile loaded from fresh RPC response
- ✅ Duplicate swipe prevention: unique `(liker_id, liked_id)` constraint; `on conflict do update`
- ✅ Swiping while loading / network interruption: errors caught, card restored on failure

### Not testable locally (no live backend / real device)
- Rapid consecutive swipes under real network conditions
- App backgrounding/termination during a swipe
- Poor connectivity behavior

## C. Backend swipe correctness

### Implementation
`record_like` (migration 048, section 5):
1. `auth.uid()` — authenticated user only; anon rejected
2. Self-like and invalid target rejected
3. `pg_advisory_xact_lock` on ordered pair — serializes concurrent reciprocal likes (P1-4 race fix)
4. Adult check on both parties (`is_adult_user`)
5. Symmetric block check
6. Target not deleted/banned (`auth_user_state`)
7. Note validation (<=140 chars, no social-media identifiers)
8. Server-computed priority weight (never from client)
9. Withdraw prior pass; upsert like
10. Match/conversation already created by `check_mutual_like` trigger inside same transaction

### Verified correctness
- ✅ Authenticated user can only swipe as themselves (`auth.uid()`)
- ✅ Duplicate swipe prevention (unique constraint + upsert)
- ✅ Correct like/pass semantics
- ✅ Correct timestamps (server `now()`)
- ✅ Correct profile references (foreign keys)
- ✅ Concurrent swipe requests serialized by advisory lock
- ✅ Idempotency (upsert; conditional match creation)
- ✅ Race conditions closed (advisory lock + unique index on `conversations.match_id`)
- ✅ Transaction consistency (trigger runs inside the insert transaction)
- ✅ Unauthorized direct API requests rejected (function granted to `authenticated` only; `auth.uid()` null check)

### Cannot be bypassed by client
- Client cannot manipulate another user's identity (`auth.uid()` is server-derived from JWT)
- Client cannot fabricate priority weight (server-computed from entitlement)
- Client cannot bypass block (server-side check in RPC + trigger mirror)

## D. Mutual matching

### Implementation
`check_mutual_like` trigger (migration 032, extended by 048):
- Runs AFTER INSERT on `likes`
- Detects reciprocal like; creates `matches` row (ordered `user_a_id` < `user_b_id`)
- Creates `conversations` row + two `conversation_members` rows
- Sets 24-hour initiation window (`expires_at`) + initiator (women-led rule for Man/Woman pairs)
- Credits referral (`048` restores either-participant crediting)
- Rematch: reopens expired window (no messages, >=7 days since last rematch)

### Verified correctness
- ✅ A likes B → no match yet
- ✅ B likes A → exactly one mutual match created (transactional, inside trigger)
- ✅ Both users see the match (`get_matches_for_user` selects by either `user_a_id` or `user_b_id`)
- ✅ Duplicate requests do not create duplicate matches (existing match check)
- ✅ Concurrent reciprocal likes create exactly one match (advisory lock serializes; second writer observes first's like)
- ✅ Match records contain correct user references (foreign keys to profiles)
- ✅ Pass followed by like: pass withdraws prior like; new like recorded
- ✅ Like followed by pass: pass deletes the like
- ✅ Repeated likes: upsert absorbs duplicates
- ✅ Blocking before matching: `record_like` raises exception; no match
- ✅ Blocking after matching: `enforce_block_unwind` deletes match, likes, passes, messages
- ✅ Account deletion after matching: `delete_user_account` cascades

### Not testable locally
- Controlled synthetic users A and B (no live Supabase)
- Realtime match updates (Realtime not configured locally)
- Match creation latency measurement

## E. Swipe performance

### Measured (code-level, not live)
- Initial discovery load: single RPC `get_nearby_profiles` (one round trip)
- Next-card latency: paginated RPC with `LIMIT/OFFSET`; indexes on likes/passes/matches
- Swipe submission latency: single `record_like` RPC (atomic)
- Match creation latency: inside trigger, same transaction as like insert
- Feed pagination: `p_limit`/`p_offset` with indexes

### N+1 / bottleneck analysis
- `get_nearby_profiles` does correlated subqueries for primary photo and interests per row — acceptable for page sizes <= 50
- Photo URL resolution batched via `PhotoUrlService.resolve()` (one Edge Function call)
- No N+1 in Flutter: profiles mapped directly from RPC rows
- Image loading: cached_network_image; signed URLs 1-hour TTL; disk cache cleared on deletion

### Not measurable locally
- Real-device swipe performance
- Concurrent synthetic traffic
- Memory leaks (long-running app sessions)

## Security summary for swipes

| Threat | Control | Status |
|---|---|---|
| Swipe as another user | `auth.uid()` server-derived | PASS |
| Fake swipe via client params | `auth.uid()`, not client-supplied userId | PASS |
| Duplicate match creation | Advisory lock + existing-match check + unique index | PASS |
| Blocked user can like | Block check in `record_like` + trigger mirror | PASS |
| Deleted/banned target surfaced | `auth_user_state` exclusion in RPC + deck | PASS |
| Like rate abuse | 200 likes/hour actor cap; 150 inbound/hour flood guard | PASS |
| Match without conversation | `check_mutual_like` creates both atomically | PASS |

## Limitations
- No live Supabase project available → end-to-end swipe/match execution not performed
- No Deno installed → Edge Function tests not run
- No physical devices → gesture behavior on real hardware not observed
