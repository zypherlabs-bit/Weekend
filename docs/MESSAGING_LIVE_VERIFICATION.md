# Weekend Messaging Live Verification

**Project:** Weekend (Flutter 3.41.9 / Dart 3.11.5, version 2.10.1+25)  
**Area:** Conversations, message sending, Realtime delivery, read receipts  
**Verdict: NOT TESTED** — live integration not executed (no Supabase credentials / no Realtime configured)

## Scope

Actual integration tests for the messaging journey. Each test must reach its actual backend outcome (message persisted and delivered via Realtime), not merely a successful screen transition.

Synthetic accounts only: User A, User B (must have an existing match). Never real customer data.

## Test environment required (not provisioned)

| Requirement | Purpose | Blocker |
|-------------|---------|---------|
| `SUPABASE_URL` / `SUPABASE_ANON_KEY` | Client RPC / Realtime | BLK-01 |
| Supabase service-role key | RLS/storage assertions | BLK-02 |
| Realtime enabled | Message stream delivery | BLK-01 |

## Planned test cases

### 1. Conversation authorization

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| MSG-01 | Only two authorized participants can read/send | RLS + trigger re-derives membership | NOT TESTED |
| MSG-02 | User cannot read another user's conversation | RLS hides non-member rows | NOT TESTED |
| MSG-03 | Cannot impersonate sender | `sender_id` from session JWT, not client param | NOT TESTED |
| MSG-04 | Blocked user cannot send messages | `enforce_message_rules` symmetric block rejects | NOT TESTED |
| MSG-05 | Unmatched user cannot initiate | No conversation row; insert policy requires match membership | NOT TESTED |
| MSG-06 | Deleted user's conversation excluded | `auth_user_state` exclusion; deletion cascades | NOT TESTED |

### 2. Message sending and persistence

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| MSG-07 | Send message by match participant | Message inserted, `sender_id = auth.currentUser.id` | NOT TESTED |
| MSG-08 | First message from initiator (women-led window) | Window enforced when `matches.initiator_id` set | NOT TESTED |
| MSG-09 | Expired initiation window blocks new messages | Rejected after 24h if no first message | NOT TESTED |
| MSG-10 | First message settles window | `expires_at`/`window_opened_at` cleared after first message | NOT TESTED |
| MSG-11 | Message content validation (1-2000 chars, trimmed) | Empty/over-long rejected | NOT TESTED |
| MSG-12 | Rate limit 20 messages/minute per sender | Excess rejected by trigger | NOT TESTED |

### 3. Message ordering and persistence

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| MSG-13 | Deterministic ordering | timestamp first, message id tie-breaker | NOT TESTED |
| MSG-14 | Realtime merge by id | Incoming wins, sorted by (timestamp, id) | NOT TESTED |
| MSG-15 | Cursor pagination `(created_at, id)` | Stable across equal timestamps | NOT TESTED |
| MSG-16 | Backwards pagination cursor | `oldestChatMessage()` provides cursor | NOT TESTED |

### 4. Realtime delivery

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| MSG-17 | New message delivered via Realtime | Stream publishes to conversation members | NOT TESTED |
| MSG-18 | Realtime filter on `conversation_id` | Members only receive their conversation's messages | NOT TESTED |
| MSG-19 | Realtime reconnection no leaks | Single owned channel, `onCancel` cleanup | NOT TESTED |
| MSG-20 | Message delivery during network interruption | Stream + cursor pagination recovers | NOT TESTED |

### 5. Read receipts and typing indicators

| ID | Test | Expected result | Classification |
|----|------|-----------------|----------------|
| MSG-21 | Mark messages as read | `conversation_members.last_read_at` updated (own row only) | NOT TESTED |
| MSG-22 | Typing indicators | Client-side, needs live Realtime | NOT TESTED |

### 6. Unauthorized access matrix

| ID | Attack vector | Control | Classification |
|----|---------------|---------|----------------|
| MSG-23 | Read another user's conversation | RLS on `messages`/`conversation_members` (member-only) | NOT TESTED |
| MSG-24 | Send as another user | `sender_id = auth.currentUser.id` (session-derived) | NOT TESTED |
| MSG-25 | Blocked user sends | `enforce_message_rules` symmetric block check | NOT TESTED |
| MSG-26 | Unmatched user initiates | No conversation row; insert policy requires match | NOT TESTED |
| MSG-27 | Message injection via cursor | `beforeId` UUID-validated before interpolation | NOT TESTED |
| MSG-28 | Realtime eavesdropping | Realtime filter on `conversation_id` + RLS | NOT TESTED |

## Code-level verification (PASS, not repeated)

The following were verified by code review and unit tests during the audit and are NOT repeated here:
- `enforce_message_rules()` trigger: member check, symmetric block, initiation window, rate limit
- `settle_first_message_window()` trigger clears expiry after first message
- `conversations` insert policy: match participant may create conversation for a match they're part of
- `messages`, `conversations`, `conversation_members` RLS enabled with participant-scoped policies
- `conversation_members` and `messages` published to Realtime

See `docs/FULL_APPLICATION_AUDIT/MESSAGING_AUDIT.md`.

## Blocker register (messaging)

| ID | Blocker | Required to unblock |
|----|---------|---------------------|
| BLK-01 | No live Supabase URL / anon key | Provide credentials via `--dart-define` |
| BLK-02 | No Supabase service-role key | Provide key for RLS/storage tests |
| BLK-04 | `deno` not installed | Install Deno for Edge Function tests |

## Conclusion

**Verdict: NOT TESTED** (retained within overall AMBER).

No messaging test case has been executed against a live backend. Realtime message delivery has not been observed (no Realtime configured locally, no live project). All 28 planned test cases require owner-provisioned Supabase credentials and Realtime configuration. Code-level controls are verified PASS but do not constitute live integration evidence.
