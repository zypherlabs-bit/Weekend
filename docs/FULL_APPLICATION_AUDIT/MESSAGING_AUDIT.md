# Weekend Full Application Audit — Messaging Audit

**Verdict: VERIFIED (code-level). Live integration not tested (no Supabase credentials / no Realtime configured).**

## Conversation authorization

### Implementation
- `MessageRepository.sendMessage()` (message_repository.dart:158): looks up conversation by `match_id`; inserts message with `sender_id = auth.currentUser.id`
- `enforce_message_rules()` trigger (migration 026/032, section 5): `BEFORE INSERT` on `messages`
  - Verifies sender is a conversation member
  - Symmetric block check: either party blocking the other rejects the message
  - Initiation window: first message must come from `matches.initiator_id` when set (women-led rule); expired window blocks new messages
  - Rate limit: 20 messages/minute per sender
- `settle_first_message_window()` trigger: clears `expires_at`/`window_opened_at` after first message (match cannot silently expire after starting)
- `conversations` insert policy (migration 026 section 18): match participant may create a conversation for a match they're part of

### RLS
- `messages`, `conversations`, `conversation_members`: RLS enabled; participant-scoped policies
- `conversation_members` published to Realtime (migration 026) → unread counts stream
- `messages` published to Realtime (migration 010) → new messages stream

### Verified correctness
- ✅ Only two authorized participants can read/send (RLS + trigger re-derives membership)
- ✅ A user cannot read another user's conversation (RLS hides non-member rows)
- ✅ Cannot impersonate sender (`sender_id` from session JWT, not client param)
- ✅ Blocked user cannot send messages (symmetric block check in trigger)
- ✅ Unmatched user cannot initiate messaging (conversation lookup by match_id fails; no match = no conversation)
- ✅ Deleted user's conversation: `auth_user_state` exclusion; deletion cascades
- ✅ Realtime reconnection: single owned channel with `onCancel` cleanup (no leaks)
- ✅ Multiple simultaneous messages: merge by id, sorted by (timestamp, id)
- ✅ Message delivery during network interruption: Realtime stream + cursor pagination (`loadMessagesPage`)

### Message ordering / persistence
- `compareChatMessages()`: timestamp first, message id tie-breaker (deterministic)
- `mergeChatMessages()`: keyed by id, incoming wins (Realtime UPDATE replaces stale)
- Cursor pagination: `(created_at, id)` tuple filter, stable across equal timestamps
- `oldestChatMessage()` for backwards pagination cursor

### Not testable locally
- Realtime delivery (no Realtime configured locally)
- Message delivery during real network interruption
- Read receipts / typing indicators UI (implemented client-side but needs live Realtime)

## Unauthorized access matrix

| Attack vector | Control | Status |
|---|---|---|
| Read another user's conversation | RLS on `messages`/`conversation_members` (member-only) | PASS |
| Send as another user | `sender_id = auth.currentUser.id` (session-derived) | PASS |
| Blocked user sends | `enforce_message_rules` symmetric block check | PASS |
| Unmatched user initiates | No conversation row; insert policy requires match membership | PASS |
| Message injection via cursor | `beforeId` UUID-validated before `.or()` interpolation | PASS |
| Realtime eavesdropping | Realtime filter on `conversation_id` + RLS | PASS (code) |

## Limitations
- No live Realtime → realtime delivery not observed
- No Supabase credentials → end-to-end messaging not executed
- Push notification delivery for new messages blocked (FCM not configured; `send-notification` reports configuration missing)
