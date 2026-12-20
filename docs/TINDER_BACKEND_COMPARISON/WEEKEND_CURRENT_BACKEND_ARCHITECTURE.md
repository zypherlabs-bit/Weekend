# Weekend — Current Backend Architecture

**Date:** 2026-12-20 · **Branch:** `remediation/backend-verification-account-deletion`
**Scope:** Complete backend discovery. Every claim below maps to a file/object in this repository.

---

## 1. Executive summary

Weekend's backend is a **Supabase** deployment (PostgreSQL + PostGIS + Auth + Storage + Edge Functions + Realtime), fronted by a **Flutter** mobile client and a **Next.js** release-control admin panel. The database is defined by **48 migrations** (`supabase/migrations/001…048`), with application logic implemented overwhelmingly as **SECURITY DEFINER PostgreSQL functions** (RPCs) and **triggers**, not as Edge Functions. RLS is enabled on every application table, and column-level grants scope the most sensitive fields (`latitude`, `longitude`, `date_of_birth`, `referral_code`).

The project reference is `ocypgybqfushqfzisnvs` (linked in `supabase/config.toml` / `supabase/.temp`), matching the historical reference. The client keeps **no secrets** — Supabase URL/anon key are compile-time `String.fromEnvironment`, FCM is disabled (no Firebase project), and all privileged work (deletion, moderation, push) is server-side.

---

## 2. Architecture diagram (logical)

```
┌─────────────────────────────────────────────────────────────────────────┐
│                            Flutter client (Android/iOS)                 │
│  lib/features (screens) → lib/repositories → lib/services → lib/providers│
│  Auth: Supabase GoTrue (email/password, OAuth, passkeys, TOTP MFA)      │
│  Realtime: messages, conversations, notifications                       │
│  Storage: private bucket "profile-photos" (signed URLs via get-photo-urls)│
└───────────────┬─────────────────────────────────────────────────────────┘
                │ PostgREST (REST/RPC) + Realtime (WAL) + Storage API + GoTrue
                ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                          Supabase platform layer                        │
│  PostgREST → public schema RLS (anon / authenticated)                   │
│  Realtime → supabase_realtime publication (messages, conversations,     │
│             notifications)                                              │
│  Storage → storage.objects RLS policies (private profile-photos)        │
│  Auth → auth.users (source of truth for identity + banned_until/deleted_at)│
│  Edge Functions (Deno): account-deletion, account-deletion-web,          │
│     serve-ad, send-notification, get-photo-urls, photo-verification,     │
│     translate-message, icebreaker, date-ideas, passkey-* (410 retired)   │
└───────────────┬─────────────────────────────────────────────────────────┘
                │ SQL (SECURITY DEFINER functions + triggers + RLS)
                ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                    PostgreSQL (PostGIS, pgcrypto, uuid-ossp)            │
│  30+ application tables · 60+ functions · ~50 triggers · 2 views        │
│  RLS on every app table · column grants · advisory locks                │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## 3. Database (final state, migrations 001–048)

### 3.1 Core identity & profile

| Table | Purpose | Key constraints |
|---|---|---|
| `profiles` | User profile (1:1 with `auth.users`) | PK `id` → `auth.users` CASCADE; adult DOB trigger; `is_active` / `deleted_at` / `dating_profile_activated` soft state; `referral_code` unique-partial; GIST index on `ST_Point(lon,lat)::geography` |
| `profile_photos` | Photos | `moderation_status` (pending/approved/rejected); partial-unique `is_primary`; partial-unique `storage_path`; path-ownership trigger (046) |
| `user_settings` | Discovery + privacy + notification prefs | 1:1; `incognito_mode`, `snooze_mode`, `travel_*`, `show_online_now`, `notify_*` |
| `preferences` | `show_me_to`, `discovery_mode` | 1:1 |
| `interests` / `user_interests` | Master interest list + junction | name immutable |

### 3.2 Matching & conversation

| Table | Purpose | Key constraints |
|---|---|---|
| `likes` | Directed like | UNIQUE(liker, liked); `priority_weight`, `note`; direct INSERT revoked (RPC-only) |
| `passes` | Directed pass | UNIQUE(user, target) |
| `matches` | Mutual like result | UNIQUE(user_a, user_b) ordered pair; `expires_at`, `initiator_id`, `rematch_*` |
| `conversations` | One per match | `match_id` unique (048) |
| `conversation_members` | Membership + read state | UNIQUE(conv, user); `last_read_at`, `unread_count` |
| `messages` | Chat | content immutable client-side (046); `risk_flags`; read receipts |
| `blocks` | Block | UNIQUE(blocker, blocked); unwind trigger |

### 3.3 Safety, moderation, verification

| Table | Purpose |
|---|---|
| `reports` | User reports (one-open-per-pair) |
| `moderation_events` | Audit trail (service role only) |
| `verification_requests` | Photo-verification requests (verdict protected) |
| `support_tickets` | Support (status forced `open`) |
| `auth_user_state` (view) | Deleted OR currently-banned accounts |
| `deletion_requests` / `deletion_audit` / `deletion_rate_limits` | Auditable deletion lifecycle (047) |

### 3.4 Product / monetisation / engagement

| Table | Purpose |
|---|---|
| `plans` / `plan_participants` | Weekend Plans (free, ad-funded product) |
| `ad_campaigns` / `advertisements` / `ad_impressions` / `ad_clicks` / `ad_events` / `ad_config` | Ads |
| `user_entitlements` | Server-authoritative feature grants (**all free by default**) |
| `spotlight_windows`, `discovery_surges`, `photo_impressions`, `opening_moves` | Engagement features |
| `crossed_paths` / `crossed_paths_log` / `user_location_buckets` | Location history (coarse geohash) |
| `referrals` / `referral_events` | Referral |
| `device_tokens`, `mfa_recovery_codes`, `email_*`, `auth_rate_limit` | Platform |

---

## 4. API surface (PostgREST + RPCs)

The client calls these **SECURITY DEFINER RPCs** (all `assert_self` ownership-checked unless noted):

- **Discovery:** `get_nearby_profiles`, `search_profiles` (21-arg + 13-arg wrapper), `get_profiles_by_city`, `get_distance_to_user`, `compute_crossed_paths`, `get_surge_state`
- **Matching:** `record_like`, `record_pass`, `unmatch_match`, `extend_match`, `get_received_likes`, `get_matches_for_user`
- **Messaging:** direct `messages` INSERT (member + sender RLS + `enforce_message_rules` trigger) + Realtime; `translate-message` edge fn
- **Profile:** `get_my_profile_fields`, `get_my_profile_completion`, `set_profile_photo_order`, `set_primary_profile_photo`, `minimum/maximum_profile_photos`
- **Interests:** `get_user_interests` (public read), `set_user_interests`, `ensure_interest`
- **Safety:** `submit_report`, `record_pass`, blocks via direct table (RLS)
- **Privacy:** `set_privacy_mode`, `set_away_status`, `set_travel_location`, `get_conversation_away_note`
- **Engagement:** `activate_spotlight`, `get_my_spotlight`, `record_photo_impressions`, `get_my_photo_insights`, `get_my_entitlements`
- **Referral:** `generate_referral_code`, `lookup_referral_inviter`, `record_referral`, `get_referral_stats`
- **Notifications:** `get_notifications`, `mark_all_notifications_read`, `notification_unread_count`
- **Deletion lifecycle (service_role only):** `create_deletion_request`, `consume_deletion_confirmation`, `get_deletion_status`, `mark_deletion_result`

### 4.1 Edge Functions

| Function | Auth | Notes |
|---|---|---|
| `account-deletion` | JWT + self + **password re-auth** | In-app deletion; fail-closed storage walk; lifecycle (047) |
| `account-deletion-web` | `verify_jwt=false`; password re-auth + single-use token | Public web deletion (UNTRACKED — not to be published without approval) |
| `serve-ad` | JWT + self | HTTPS + host allowlist; RPCs run under caller JWT |
| `send-notification` | caller JWT forwarded; re-derives relationship | FCM v1 push (FCM disabled in client) |
| `get-photo-urls` | JWT | Signs 1h private URLs; re-derives ownership + visibility |
| `photo-verification` | JWT + ownership | Gemini Vision; fallback `pending/50` |
| `translate-message` | JWT + membership re-check | Gemini translation |
| `icebreaker`, `date-ideas` | JWT | Gemini (no rate limit — residual F14-R) |
| `passkey-register/authenticate` | 410 retired | Native `client.auth.passkey.*` used instead |

---

## 5. Authentication flow

1. **Sign-up:** `client.auth.signUp` → GoTrue → `on_auth_user_created` trigger creates `profiles` + `user_settings` + `preferences`; `grant_default_entitlements` seeds the free tier; `assign_referral_code_on_insert` mints a code.
2. **Session:** GoTrue JWT (1h), refresh-token rotation enabled. MFA (TOTP) with **AAL2 step-up on cold start** and login. Passkeys via native WebAuthn.
3. **Authorisation:** PostgREST evaluates RLS under `auth.uid()`; RPCs use `assert_self` + `caller_account_blocked`; admin mutations are service-role only.

---

## 6. Storage

Single **private** bucket `profile-photos` (10 MB, jpeg/png/webp). `storage.objects` RLS policies:
- INSERT/UPDATE/DELETE: own folder (`auth.uid()::text = foldername[1]`), no `..` traversal.
- SELECT: own folder OR approved photo whose `storage_path` matches the object AND owner passes `can_view_profile_media` (active, not deleted/banned, not blocked).

Photo uploads are compressed/resized client-side (`image_optimizer.dart`), magic-byte validated, and moderated (`photo-verification` edge fn → `moderation_status`).

---

## 7. Realtime & notifications

- `supabase_realtime` publication: `messages`, `conversations`, `notifications`.
- Producers are DB triggers: `check_mutual_like` (match), `notify_on_like` (new_like / new_match — restored in 048), `notify_on_message` (new_message).
- FCM push is implemented in `send-notification` but **disabled at runtime** (no Firebase project); the client falls back to local notifications + Realtime.

---

## 8. Background processing

There is **no queue/worker** (no Kafka/Redis/cron beyond Supabase primitives). Idempotent patterns substitute:
- Surge state is derived lazily (no cron).
- Ban expiry is time-based in the `auth_user_state` view (041).
- Spotlight/mode expiry is time-based in queries.
- Deletion is a synchronous edge-function flow (DB cleanup → storage → auth delete).

---

## 9. Admin

Next.js 16 App Router release-control center (not a user-moderation panel). scrypt password + TOTP (replay-safe), role model `viewer < admin < owner`, session revalidation against the live roster, audited denials. Read-only Supabase/GitHub health monitoring. **It does not yet surface the 047 deletion queue** (owner decision).

---

## 10. Verification status (as found, not assumed)

| Layer | State |
|---|---|
| Migrations 001–046 replay | Verified twice locally (PostgreSQL 17 + PostGIS) |
| Migration 047 (deletion lifecycle) | Present; local replay added in this audit |
| Migration 048 (this audit's remediation) | Added in this audit; harness-extended |
| Edge functions | `deno check` clean (10 tracked) |
| Flutter | 552 pass / 36 skip / 0 fail (code-level) |
| Live staging / production / physical devices / backup | **BLOCKED** (no credentials/approval) |

*Prior architecture reports:* `docs/architecture.md`, `docs/ADMIN_DASHBOARD_ARCHITECTURE.md`, `docs/frontend/BACKEND_INTEGRATION_CONTRACT.md`.
