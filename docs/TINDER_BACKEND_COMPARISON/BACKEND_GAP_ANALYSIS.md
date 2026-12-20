# Backend Gap Analysis — Weekend vs Tinder

**Date:** 2026-12-20
**Method:** Feature-by-feature comparison of Weekend's verified backend against Tinder's **publicly documented/observed** capabilities. "Gap" means a concrete, verifiable difference in Weekend's implementation; a Tinder capability whose internals are unknown is **not** assumed missing.

### Priority legend
- **P0** Critical (auth bypass / data exposure / RLS / takeover / broken deletion / cross-user access / admin authz / corruption / privacy)
- **P1** Essential product (registration / profile / discovery / matching / messaging / block-report / moderation / notifications / upload / location)
- **P2** Reliability & performance (indexes / pagination / retry / caching / monitoring / background)
- **P3** Competitive (ranking / quality signals / advanced verification / anti-spam / analytics)

---

## A. Authentication & account security

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Registration / login / logout | OBSERVED | GoTrue email/password + OAuth + anon (guest compiled out) | None | — | — |
| Email verification | OBSERVED | GoTrue `email_confirm=false` + double-confirm in config | None | — | — |
| Phone verification | OBSERVED | Not a primary path (email-first) | Minor | P3 | Optional (owner decision) |
| Passkeys | OBSERVED (modern apps) | Native WebAuthn (`client.auth.passkey.*`); retired 2 edge fns return 410 | None | — | — |
| Password reset / session mgmt / refresh rotation | INDUSTRY | GoTrue; refresh rotation enabled | None | — | — |
| MFA / recovery | INDUSTRY | TOTP + AAL2 cold-start step-up + recovery codes (RPC-only) | None | — | — |
| Device management | INDUSTRY | `device_tokens` upsert/revoke | None | — | — |
| Account suspension | PUBLICLY DOCUMENTED (ban) | `auth.users.banned_until` + `auth_user_state` view + write guards | None | — | — |
| Account deletion | UNKNOWN | In-app edge fn (password re-auth) + lifecycle (047) | End-to-end **not live-verified** | P0 (verification only) | Staging run; see §L |
| Rate limiting (auth) | PUBLICLY DOCUMENTED (gateway) | GoTrue limits + DB triggers (message/like/report/ticket) | No per-user edge-fn limits (Gemini) | P2 | residual F14-R |
| Suspicious-login / ATO protection | UNKNOWN | AAL2 step-up + password re-auth for deletion | Partial | P3 | Residual |

## B. User profiles

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Create/edit profile | OBSERVED | `profiles` INSERT/UPDATE (column-scoped grants) | None | — | — |
| Profile visibility | OBSERVED | RLS `own OR can_view_profile_media` | None | — | — |
| Completeness | INDUSTRY | `profile_completion` server-computed | None | — | — |
| Interests / bio / lifestyle | PUBLICLY DOCUMENTED | interests + bio + smoking/drinking/exercise/pets/children/height | None | — | — |
| Age handling | PUBLICLY DOCUMENTED (fuzzed) | exact DOB not SELECT-able; derived age only; adult floor | None | — | — |
| Photos / ordering | OBSERVED | `profile_photos` + `sort_order` + `set_profile_photo_order` | None | — | — |
| Photo validation | INDUSTRY | magic-byte client-side + moderation + size/mime limits | None | — | — |
| Verification | PUBLICLY DOCUMENTED | `verification_requests` + `photo-verification` (Gemini, fallback pending) | No liveness/ID tier | P3 | manual review + appeals (policy) |
| Suspension/deleted handling | OBSERVED | `auth_user_state` + `deleted_at` exclusions | None | — | — |

## C. Discovery & recommendation

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Nearby discovery | PUBLICLY DOCUMENTED | `get_nearby_profiles` (PostGIS `ST_DWithin`) | None | — | — |
| Location / age / gender / distance filters | PUBLICLY DOCUMENTED | server-side hard filters | None | — | — |
| Blocked / liked / passed / matched / reported exclusion | INDUSTRY | `NOT EXISTS` on each | None | — | — |
| Active-user prioritisation | PUBLICLY DOCUMENTED | `last_active_at` soft ranking (+ Spotlight) | None | — | — |
| Profile-quality ranking | PUBLICLY DOCUMENTED | `compatibility_score` (trust/verify/activity/spotlight + interests) | Less sophisticated than Tinder's ML | P3 | not now |
| Pagination / duplicate prevention | INDUSTRY | limit 50 cap + exclusions | None | — | — |
| Location updates | OBSERVED | client-persisted coarse coordinates (2 km grid + geohash) | None | — | — |
| **Banned/deleted caller browse** | — | `get_nearby_profiles` lacked caller guard | **FIXED 048** | P1 | `caller_account_blocked` |

## D. Matching & swipe

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Like / pass / mutual-like → match | PUBLICLY DOCUMENTED | `record_like` / `record_pass` + `check_mutual_like` trigger | None | — | — |
| Duplicate swipe prevention | INDUSTRY | UNIQUE(liker,liked) / UNIQUE(user,target) | None | — | — |
| **Atomic match creation** | INDUSTRY | TOCTOU race under concurrent reciprocal likes | **FIXED 048** | P1 | advisory lock + unique `conversations.match_id` |
| **Referral crediting** | n/a (Weekend-only) | `referrals_updated_at` trigger errored; clause narrowed to liked-only | **FIXED 048** | P1 | drop trigger + credit either participant |
| Match expiration / extend / rematch | OBSERVED (Tinder has Boost/rematch) | 24h initiation window + extend + rematch | None | — | — |
| Unmatch / block-after-match | PUBLICLY DOCUMENTED | `unmatch_match` + `enforce_block_unwind` | None | — | — |
| Match notifications | OBSERVED | **was lost** by 028/032 rewrites | **FIXED 048** | P1 | `notify_on_like` emits `new_match` |
| Match history | INDUSTRY | `get_matches_for_user` | None | — | — |

## E. Messaging

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| 1:1 messaging | OBSERVED | `messages` + member RLS | None | — | — |
| Read receipts | OBSERVED | `is_read` + `conversation_members.last_read_at`/`unread_count` | None | — | — |
| Ordering / pagination | INDUSTRY | `idx_messages_conversation_created` + client cursor | None | — | — |
| Realtime | OBSERVED | `supabase_realtime` publication + client streams | None | — | — |
| Cross-user access | INDUSTRY | member-only RLS + `enforce_message_rules` + `translate-message` membership re-check | None | — | — |
| Offline delivery | INDUSTRY | notifications + unread counters | None | — | — |
| Message deletion | OBSERVED | own-message delete; content immutable after send | None | — | — |
| Abuse detection | PUBLICLY DOCUMENTED (Safe Message Filters) | `score_message_risk` (`risk_flags`) + social-handle policy | Partial | P3 | residual |

## F. Location

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| GPS permission | OBSERVED | `ACCESS_FINE_LOCATION` rounded to 2 km grid | None | — | — |
| City/village detection | OBSERVED | client-derived `city`/`locality` + geohash buckets | None | — | — |
| Distance calculation | PUBLICLY DOCUMENTED (server-side) | server `ST_Distance` (never exposes coordinates) | None | — | — |
| Location privacy | PUBLICLY DOCUMENTED | coarse grid + `show_distance_enabled` + travel mode (approx dest) | None | — | — |
| Spoof resistance | UNKNOWN | server trusts client coords (documented) | Partial | P3 | Play Integrity (residual D1, owner decision) |
| No continuous history | — | only coarse `user_location_buckets` + crossed-paths | None | — | — |

## G. Image & media

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Upload / compression / resize | INDUSTRY | client `image_optimizer` + private bucket | None | — | — |
| Thumbnail / delivery | INDUSTRY | signed URLs via `get-photo-urls` (1h cache) | None (CDN via Supabase) | — | — |
| File validation | INDUSTRY | mime allowlist + size + magic bytes | None | — | — |
| Malware protection | INDUSTRY | mime/size only (no AV scan) | Partial | P3 | residual |
| Explicit-content moderation | PUBLICLY DOCUMENTED | `photo-verification` (Gemini) + manual `moderation_status` | Partial | P3 | keep fallback-pending + manual review |
| Face detection / duplicate-image / impersonation / AI-generated risk | PUBLICLY DOCUMENTED | Gemini vision + `detection_signals` | Partial | P3 | **no auto-ban on ML verdict** (policy) |
| Image deletion / account cleanup | INDUSTRY | own delete + edge-fn paginated walk | None | — | — |

## H. Verification

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Email / selfie verification | PUBLICLY DOCUMENTED | email (GoTrue) + selfie (photo-verification) | None | — | — |
| Face-consistency / liveness | PUBLICLY DOCUMENTED | Gemini single-photo check (no liveness) | Partial | P3 | owner decision (consent, retention) |
| Verification status / expiry / appeal / audit | PUBLICLY DOCUMENTED | `verification_status` + `verification_requests` (audit) + support | Partial | P3 | manual review + appeal |

## I. Notifications

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Match/message/like notifications | OBSERVED | DB triggers | **new_match restored 048** | P1 | done |
| Notification preferences | PUBLICLY DOCUMENTED | `notify_*` columns — **now enforced 048** | P2 | P2 | done |
| Push token mgmt | INDUSTRY | `device_tokens` upsert/revoke | None | — | — |
| FCM end-to-end | OBSERVED | `send-notification` edge fn present; **FCM disabled client-side** | Partial | P2 | Firebase project (owner) |
| Retry / dedupe | INDUSTRY | no retry queue | Partial | P3 | residual |

## J. Reporting & moderation

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Report profile/message/photo | PUBLICLY DOCUMENTED | `submit_report` (target eligibility) | None | — | — |
| Harassment / scam / impersonation / underage | PUBLICLY DOCUMENTED | report_type enum includes all | None | — | — |
| Moderator queue / evidence / escalation / appeals | PUBLICLY DOCUMENTED | `moderation_events` + `reports.status`; **no admin moderation UI** | Partial | P2 | admin moderation panel (owner) |
| Admin audit logs | INDUSTRY | admin JSONL audit (A4-R) + DB `moderation_events` | Partial | P2 | residual |

## K. Fraud & abuse prevention

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Fake accounts / bot swiping | PUBLICLY DOCUMENTED | verification + `enforce_interaction_rate_limit` + adult floor | Partial | P3 | Play Integrity (D1) |
| Spam messaging | PUBLICLY DOCUMENTED | 20 msg/min cap + `risk_flags` | None | — | — |
| Referral abuse | INDUSTRY | `record_referral` referee=self | **random codes residual F9-R** | P2 | random CSPRNG codes |
| Credential attacks | INDUSTRY | GoTrue + `auth_rate_limit` table | None | — | — |
| API scraping | PUBLICLY DOCUMENTED | server caps + column grants + RLS | Partial | P2 | per-user query budgets (FL-08) |

## L. Account deletion & privacy

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Identity verification | UNKNOWN | password re-auth (in-app + web) | None | — | — |
| Single-use token / expiry / rate limit | UNKNOWN | 047 lifecycle (hashed, single-use, TTL, rate limit) | None | — | — |
| Deletion queue / status / retry | UNKNOWN | `deletion_requests` state machine + safe reasons | None | — | — |
| DB / storage / auth cleanup | UNKNOWN | edge fn fail-closed walk + `delete_user_account` + `admin.deleteUser` | None (SQL proven; HTTP **not live-verified**) | P0 (verification) | staging run |
| Public deletion webpage | UNKNOWN | `account-deletion-web` + `docs/pages/delete-account.html` | **UNTRACKED — do not publish without approval** | — | owner action |

## M. Monetisation

| Feature | Tinder evidence | Weekend current state | Gap | Priority | Proposed fix |
|---|---|---|---|---|---|
| Subscriptions / receipts / entitlements | PUBLICLY DOCUMENTED | `user_entitlements` (all free, server-authoritative) + ads | None — **no paid tier required** | — | preserve free core |
| Advertisements | OBSERVED | `serve-ad` + ad tables + client timer | None | — | — |

---

## Comparison matrix summary

| Area | Weekend verified | Gap fixed this audit (048) | Open residual |
|---|---|---|---|
| Auth/security | Strong (RLS, MFA, AAL2) | — | F14-R edge rate limits, Play Integrity D1 |
| Profiles | Strong (column grants) | — | — |
| Discovery | Strong (hard filters, privacy) | caller-ban guard (F6-R) | per-user query budgets |
| Matching | Strong | **race**, **referral**, **new_match notification** | — |
| Messaging | Strong (RLS, immutable content) | — | abuse-detection depth |
| Location | Strong (privacy) | — | spoof resistance |
| Media | Good | — | AV scan, AI-image policy |
| Verification | Good (manual-review friendly) | — | liveness/ID tier (owner) |
| Notifications | Good | **preferences enforced**, **new_match restored** | FCM project |
| Moderation | Partial | — | admin moderation UI |
| Deletion | Good code, unverified live | — | staging E2E run |

*Full residual register: `docs/SECURITY_RISK_REGISTER.md`.*
