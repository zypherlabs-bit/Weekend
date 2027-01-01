# Weekend — Supabase Current-State Audit (Phase 1)

**Date:** 2026-12-31
**Project ref:** `ocypgybqfushqfzisnvs`
**Source:** repository (`supabase/migrations/001–053`, `supabase/functions/`) plus
prior live verification (see `docs/FINAL_RELEASE/`).

## 1. Database

### Extensions (3)
| Extension | Schema | Purpose |
|---|---|---|
| `postgis` | public | geodesic distance, geohash, spatial types |
| `uuid-ossp` | public | UUID generation |
| `pgcrypto` | extensions | hashing, crypto |

### Tables (49 public tables)

**Core identity/profile:** profiles, profile_photos, profile_requirements,
preferences, user_settings, user_interests, favorite_places, interests,
verification_requests, opening_moves.

**Discovery/matching:** likes, passes, matches, blocks, reports,
crossed_paths, crossed_paths_log, user_location_buckets, discovery_surges,
spotlight_windows, user_entitlements, moderation_events.

**Messaging:** conversations, conversation_members, messages.

**Plans/referrals:** plans, plan_participants, referrals, referral_events.

**Security/recovery:** trusted_devices, authenticator_factors,
mfa_recovery_codes, password_recovery_audit, password_recovery_challenges,
password_recovery_rate_limits, auth_rate_limit, email_suppression,
email_validation_log.

**Account deletion:** deletion_requests, deletion_audit, deletion_rate_limits.

**Ads:** ad_campaigns, advertisements, ad_config, ad_clicks, ad_events,
ad_impressions.

**Support/insights:** support_tickets, photo_impressions, notifications.

### Constraints, triggers, functions
- Unique constraints on `likes(liker_id,liked_id)`,
  `matches(user_a_id,user_b_id)`, `conversations(match_id)`.
- AFTER INSERT triggers: `check_mutual_like` (match creation + advisory-lock
  serialization), `enforce_message_rules`, `enforce_block_unwind`,
  `notify_on_like`, `notify_on_message`.
- ~30 SECURITY DEFINER functions (RPCs): `get_nearby_profiles`,
  `search_profiles`, `record_like`, `record_pass`, `check_mutual_like`,
  `get_matches_for_user`, `submit_report`, deletion lifecycle, password
  recovery, `is_adult_user`, `caller_account_blocked`.

### RLS
- RLS enabled on all application tables.
- **317 references to `auth.uid()`** — the core of the authorization model.
- Policies partition rows by owner/member and filter discovery by eligibility.

## 2. Authentication (Supabase Auth / GoTrue)

- Email/password; synthetic probe accounts in gitignored `.env`.
- Passkeys (WebAuthn) via `passkey-register`/`passkey-authenticate` functions.
- TOTP authenticator + `mfa_recovery_codes`.
- Trusted-device recognition (`trusted_devices`).
- Password recovery (start/verify/complete functions + `_shared/recovery_crypto.ts`).
- Account deletion (service-role-only RPC + web endpoint).

## 3. Storage

- Bucket `profile-photos` (private; signed URLs minted by `get-photo-urls`).
- Photo verification via `photo-verification` function.

## 4. Edge Functions (16 + `_shared`)

account-deletion, account-deletion-web, authenticator, date-ideas,
get-photo-urls, icebreaker, passkey-authenticate, passkey-register,
password-recovery-complete, password-recovery-start, password-recovery-verify,
photo-verification, send-notification, serve-ad, translate-message,
trusted-device. Shared: `_shared/recovery_crypto.ts` (TOTP/AES-GCM).

## 5. Integrations

- **Realtime:** chat/message + presence subscriptions (Supabase Realtime).
- **Firebase FCM:** `send-notification` function + `device_tokens` (implicit
  via user_settings/notifications) + `com.google.gms.google-services`.
- **Admin (Next.js):** connects to Supabase (PostgREST + service role).
- **PostGIS:** location + nearby discovery.

## 6. Known security residuals

- **EXT-04** `public.spatial_ref_sys`: vendor-owned, `PUBLIC` SELECT/INSERT/
  UPDATE/DELETE grants un-revocable by the customer role. Read + write access
  confirmed live for `anon` and `authenticated`. Zero user data (EPSG metadata).
  Vendor action drafted (`docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md`).
- Coordinate-integrity/freshness/spatial-index gaps documented under
  `docs/FINAL_RELEASE/LOCATION_MATCHING_CERTIFICATION/UNRESOLVED_ISSUES.md`.

## 7. Dependency map (feature → backend component)

| Feature | Supabase component |
|---|---|
| Registration/login | Auth + `handle_new_user` trigger |
| Profile CRUD | `profiles`, `profile_photos`, storage |
| Nearby discovery | `get_nearby_profiles` + PostGIS + RLS |
| Like/pass/match | `record_like`/`record_pass`/`check_mutual_like` triggers + advisory locks |
| Chat | `messages`, Realtime, `enforce_message_rules` |
| Notifications | `notifications` + FCM `send-notification` |
| Password recovery | 3 Edge Functions + `password_recovery_*` tables |
| Passkeys | 2 Edge Functions + `authenticator_factors` |
| Account deletion | `delete_user_account` RPC + web endpoint + `deletion_*` |
| Admin moderation | PostgREST + service-role + `reports`/`moderation_events` |

This audit is the authoritative inventory for the migration assessment.
