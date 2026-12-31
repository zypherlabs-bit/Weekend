# Weekend Swipe & Matching Live Verification

**Project:** Weekend (Flutter 3.41.9 / Dart 3.11.5, version 2.10.1+25)  
**Area:** Discovery feed, swipe gestures, mutual matching  
**Verdict: NOT TESTED** — live integration not executed (no Supabase credentials)

## Scope

Two-user and multi-user test suite covering the complete swipe/matching journey:
- Discovery eligibility
- Location and preference filters
- Left/right swipe
- Duplicate swipe rejection
- Concurrent reciprocal likes
- Atomic match creation
- Exactly one match per pair
- Match visibility for both users
- Blocking and matching interactions
- Deleted and suspended profile exclusion
- Pagination and feed consistency
- Realtime match notifications

Tested under concurrent requests and network interruption (planned; not executed).

## Test environment required (not provisioned)

| Requirement | Purpose | Blocker |
|-------------|---------|---------|
| `SUPABASE_URL` / `SUPABASE_ANON_KEY` | Client RPC calls | BLK-01 |
| Supabase service-role key | RLS/storage assertions | BLK-02 |
| Disposable PostgreSQL + PostGIS | Migration replay, distance checks | BLK-03 |
| Realtime enabled | Match notifications | BLK-01 |

Synthetic accounts only: User A, User B, User C (never real customer data).

## Planned test cases

### 1. Discovery eligibility

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-01 | Deleted profile excluded from feed | Not returned by `get_nearby_profiles` | NOT TESTED |
| SW-02 | Banned profile (`banned_until > now()`) excluded | Not returned | NOT TESTED |
| SW-03 | Non-adult profile (<18) excluded | Not returned | NOT TESTED |
| SW-04 | Profile without display name or DOB excluded | Not returned | NOT TESTED |
| SW-05 | `dating_profile_activated = false` excluded | Not returned | NOT TESTED |
| SW-06 | Snoozed profile excluded | Not returned | NOT TESTED |
| SW-07 | Incognito excluded (unless they liked viewer) | Not returned / exception | NOT TESTED |
| SW-08 | Already passed profile excluded | Not returned | NOT TESTED |
| SW-09 | Already liked profile excluded | Not returned | NOT TESTED |
| SW-10 | Already matched profile excluded | Not returned | NOT TESTED |
| SW-11 | Profile reported by viewer excluded | Not returned | NOT TESTED |
| SW-12 | Blocked user excluded in both directions | Not returned (blocker OR blocked) | NOT TESTED |
| SW-13 | Caller is blocked/banned → empty feed | Empty list, no error | NOT TESTED |

### 2. Location and preference filters

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-14 | Distance computed server-side via PostGIS | Only `distance_km` returned, no raw coords | NOT TESTED |
| SW-15 | Age filter (`p_age_min`/`p_age_max`) applied in SQL | Out-of-age profiles excluded | NOT TESTED |
| SW-16 | Gender preference filter applied in SQL | Non-matching genders excluded | NOT TESTED |
| SW-17 | Pagination `p_limit` capped 1-50 | Oversized limit clamped/rejected | NOT TESTED |
| SW-18 | Pagination `p_offset` stable across pages | No duplicates, no skips | NOT TESTED |

### 3. Left/right swipe

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-19 | Right swipe (like) recorded | `record_like` upserts, returns `LikeOutcome.recorded` or `matched` | NOT TESTED |
| SW-20 | Left swipe (pass) recorded | `record_pass` inserts pass, withdraws prior like | NOT TESTED |
| SW-21 | Swipe as authenticated user only (`auth.uid()`) | Anon rejected | NOT TESTED |
| SW-22 | Self-like rejected | Error, no like recorded | NOT TESTED |
| SW-23 | Invalid target rejected | Error, no like recorded | NOT TESTED |
| SW-24 | Note validation (<=140 chars, no social-media IDs) | Over-long/invalid note rejected | NOT TESTED |

### 4. Duplicate swipe rejection

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-25 | Repeated like upserts on `(liker_id, liked_id)` | Exactly one like row, no duplicates | NOT TESTED |
| SW-26 | Repeated pass upserts | Exactly one pass row | NOT TESTED |
| SW-27 | Like followed by pass deletes the like | Like removed, pass recorded | NOT TESTED |
| SW-28 | Pass followed by like withdraws prior pass | Pass removed, like recorded | NOT TESTED |

### 5. Concurrent reciprocal likes (race safety)

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-29 | A likes B and B likes A concurrently | Exactly one match created (advisory lock serializes) | NOT TESTED |
| SW-30 | Two concurrent likes A→B (duplicate) | Exactly one like, no duplicate match | NOT TESTED |
| SW-31 | Match created atomically inside trigger | Match + conversation + members in same txn | NOT TESTED |
| SW-32 | Exactly one match per pair | `conversations.match_id` unique index enforced | NOT TESTED |

### 6. Match visibility

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-33 | Both users see the match (`get_matches_for_user`) | Match returned for user_a and user_b | NOT TESTED |
| SW-34 | 24-hour initiation window set (`expires_at`) | Window present on new match | NOT TESTED |
| SW-35 | Initiator set (women-led rule for Man/Woman pairs) | `initiator_id` populated | NOT TESTED |

### 7. Blocking and matching interactions

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-36 | Block before match: `record_like` raises exception | No match created | NOT TESTED |
| SW-37 | Block after match: `enforce_block_unwind` deletes match | Match, likes, passes, messages removed both directions | NOT TESTED |
| SW-38 | Blocked user cannot like | Rejected by RPC + trigger mirror | NOT TESTED |

### 8. Deleted and suspended profile exclusion

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-39 | Deleted target cannot be liked | `auth_user_state` exclusion rejects | NOT TESTED |
| SW-40 | Banned target cannot be liked | `banned_until` guard rejects | NOT TESTED |
| SW-41 | Deleted caller cannot browse | `caller_account_blocked` guard | NOT TESTED |

### 9. Pagination and feed consistency

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-42 | Feed pagination returns consistent pages | No duplicate profiles across pages | NOT TESTED |
| SW-43 | Empty state returns `[]` on error | Repository never fabricates data | NOT TESTED |
| SW-44 | Network error recovery | Empty list returned, error state surfaced | NOT TESTED |

### 10. Realtime match notifications

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-45 | Match creation triggers Realtime notification | Both users receive match event | NOT TESTED |
| SW-46 | Realtime reconnection no leaks | Single owned channel, `onCancel` cleanup | NOT TESTED |

### 11. Concurrency and network interruption

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| SW-47 | Rapid consecutive swipes under real network | Each swipe recorded or card restored | NOT TESTED |
| SW-48 | App backgrounding/termination during swipe | No corrupted state, card restored on failure | NOT TESTED |
| SW-49 | Poor connectivity behavior | `LikeOutcome.failed` puts card back on deck | NOT TESTED |

## Code-level verification (PASS, not repeated)

The following were verified by code review and unit tests during the audit and are NOT repeated here:
- `record_like` serializes per-pair writes with `pg_advisory_xact_lock`
- `check_mutual_like` creates match/conversation/members inside the same trigger transaction
- `conversations.match_id` has a unique index
- `on conflict do update` absorbs duplicate swipes
- `LikeOutcome.failed` restores the card on failure
- Symmetric block check in `record_like` + `enforce_block_unwind` trigger
- Rate limits: 200 likes/hour actor cap, 150 inbound/hour flood guard

See `docs/FULL_APPLICATION_AUDIT/SWIPE_DISCOVERY_MATCHING_AUDIT.md`.

## Blocker register (swipe/matching)

| ID | Blocker | Required to unblock |
|----|---------|---------------------|
| BLK-01 | No live Supabase URL / anon key | Provide credentials via `--dart-define` |
| BLK-02 | No Supabase service-role key | Provide key for RLS/storage tests |
| BLK-03 | No local PostgreSQL + PostGIS | Provision disposable instance for migration replay |
| BLK-04 | `deno` not installed | Install Deno for Edge Function tests |

## Conclusion

**Verdict: NOT TESTED** (retained within overall AMBER).

No swipe/matching test case has been executed against a live backend. All 49 planned test cases require owner-provisioned Supabase credentials and infrastructure. Code-level controls are verified PASS but do not constitute live integration evidence.
