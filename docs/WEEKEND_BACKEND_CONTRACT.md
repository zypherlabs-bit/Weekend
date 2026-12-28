# Weekend Backend Contract Audit

**Date:** 2026-12-08  
**Source:** Inspected actual Supabase migrations (001-038), Edge Functions, and Flutter repositories  
**Status:** Complete feature inventory with real contracts

---

## 1. Authentication

| Item | Details |
|------|---------|
| **Frontend Screens** | `AuthScreen` (sign-in), `SignupWizardScreen` (multi-step), `ForgotPasswordScreen`, `ResetPasswordScreen`, `ConfirmEmailScreen`, `MfaChallengeScreen`, `MfaEnrollmentScreen`, `SecuritySetupScreen` |
| **Provider** | `AuthNotifier` (`lib/providers/auth_provider.dart`) |
| **Repository** | `AuthRepository` (`lib/repositories/auth_repository.dart`) |
| **Supabase Source** | `auth.users` table, `handle_new_user()` trigger (migration 001), Passkey Edge Functions (`passkey-register`, `passkey-authenticate`) |
| **Authentication** | Email/password, Anonymous, Passkeys (WebAuthn), MFA (TOTP) |
| **RLS** | N/A (auth handled by Supabase Auth) |
| **Loading** | `WeekendAuthState.isLoading` during session restore/sign-in |
| **Empty State** | N/A |
| **Error State** | `WeekendAuthState.error` with user-readable messages (mapped from `AuthException` codes) |
| **Tests** | `signup_wizard_test.dart`, `biometric_error_mapping_test.dart`, `passkey_service_test.dart`, `mfa_attempt_limiter_test.dart`, `staging_auth_integration_test.dart` |

**Key Contracts:**
- `signUpWithEmail(email, password, fullName, dateOfBirth?, gender?, relationshipIntent?)` — writes metadata to trigger profile creation
- `signInWithEmail(email, password)` — returns session or MFA challenge
- `signInWithPasskey()` — Android Credential Manager discoverable credential
- `verifyMfaChallenge(code)` — TOTP verification with rate limiting (5 attempts / 5 min)
- `registerPasskey(friendlyName?)` — requires confirmed session
- `deleteAccount(password, reason?)` — **requires password re-authentication** via `account-deletion` Edge Function
- `completeSignupAndSignIn()` — finishes signup after email confirmation using stored password
- Session restoration on app launch via `SupabaseClient.auth.onAuthStateChange`

---

## 2. User Profiles

| Item | Details |
|------|---------|
| **Frontend Screens** | `ProfileScreen`, `EditProfileScreen`, `ProfileViewerScreen`, `VerificationDialog`, `VisibilityDialog`, `OpeningMovesDialog` |
| **Provider** | `WeekendProvider` (`currentUser` state) |
| **Repository** | `ProfileRepository` (`lib/repositories/profile_repository.dart`) |
| **Supabase Source** | `profiles` table (migration 001, extended by 012, 015, 022, 026, 028, 031), `profile_photos`, `user_interests` → `interests`, `user_settings`, `preferences`, `verification_requests` |
| **Authentication** | Authenticated user (own profile) |
| **RLS** | `users can read profiles`, `users can update own profile`, `users can insert own profile` (migration 002) |
| **Loading** | `WeekendState.isLoading` not used; `loadCurrentUser()` populates `currentUser` |
| **Empty State** | Neutral placeholder `UserProfile(id: 'me', name: '', age: 18, ...)` |
| **Error State** | `ProfileSaveException` with classified failures (auth, validation, RLS, conflict, network, server) |
| **Tests** | `profile_save_recovery_test.dart`, `profile_schema_constants_test.dart`, `profile_viewer_screen_test.dart`, `staging_profile_integration_test.dart` |

**Key Contracts:**
- `fetchUserProfile(userId)` — reads `profiles` + joins photos/interests
- `updateProfile(profile)` — writes to `profiles`, `user_interests` (via `ensure_interest` RPC), `user_settings`, `preferences`; bio pre-checked via `detect_social_media_in_text`
- `refreshProfile()` — reloads from DB including photos, interests, crossed paths, weekend availability
- Photo upload: `ImageOptimizer.optimize()` → Storage `profile-photos` bucket → `profile_photos` row (moderation_status = 'pending')
- Photo URLs: `get-photo-urls` Edge Function (signed URLs, 1hr TTL, approved only or own photos)
- Verification: `verification_requests` table, moderation-only approval (migration 026: `protect_verification_verdict`)
- Opening Moves: `opening_moves` table (migration 033), max 3, with optional photo reference

---

## 3. Profile Photographs

| Item | Details |
|------|---------|
| **Frontend Screens** | `EditProfileScreen` (photo grid, add/reorder/delete), `ProfileViewerScreen` (full-screen gallery) |
| **Provider** | `WeekendProvider` (via `currentUser.photos`) |
| **Repository** | `DiscoveryRepository.fetchProfilePhotos()`, `ProfileRepository` |
| **Supabase Source** | `profile_photos` table (migration 001), Storage bucket `profile-photos` |
| **Authentication** | Authenticated user |
| **RLS** | `users can read approved photos`, `users can upload own photos`, `users can update own photos metadata`, `users can delete own photos` (migration 002) |
| **Loading** | `CachedNetworkImage` with placeholder/error widgets |
| **Empty State** | Person outline icon in `CircleAvatar` |
| **Error State** | Failed upload shows snackbar; failed load shows person outline |
| **Tests** | `image_optimizer_test.dart` (resize, aspect ratio, EXIF, format, budgets) |

**Key Contracts:**
- Upload: Client optimizes (resize max 1280px, compress 85%, strip EXIF) → upload to Storage → insert `profile_photos` row
- Primary photo: `is_primary` flag, only one per user
- Sort order: `sort_order` column (migration 026)
- Signed URLs via `get-photo-urls` Edge Function (batch up to 50, 1hr TTL)
- Moderation: `moderation_status` in ('pending', 'approved', 'rejected'); only approved shown to others

---

## 4. User Preferences / Settings

| Item | Details |
|------|---------|
| **Frontend Screens** | `LocationSettingsScreen`, `NotificationSettingsScreen`, `PermissionsScreen`, `PrivacyModesDialog` |
| **Provider** | `WeekendProvider` (`locationPreferences`), `NotificationPreferencesStore` |
| **Repository** | N/A (direct Supabase calls in provider) |
| **Supabase Source** | `user_settings` (migration 001, extended by 016, 026, 027, 031), `preferences` |
| **Authentication** | Authenticated user |
| **RLS** | `users can manage own settings`, `users can manage own preferences` (migration 002) |
| **Loading** | Local state update, then `saveLocationPreferences()` persists |
| **Empty State** | Defaults: `discoveryRadiusKm=25`, `locationDiscoveryEnabled=true`, etc. |
| **Error State** | Snackbar: "Filters could not be saved. Check your connection." |
| **Tests** | `discovery_preferences_test.dart`, `notification_preferences_test.dart` |

**Key Contracts:**
- `user_settings` columns: `max_distance_km`, `show_me_in_search`, `location_discovery_enabled`, `nearby_discovery_enabled`, `show_distance_enabled`, `travel_mode_enabled`, `crossed_paths_enabled`, `incognito_mode`, `snooze_mode`, `snooze_until`, `show_online_now`, `away_status`, `away_until`, `travel_city`, `travel_lat`, `travel_lon`, `travel_started_at`, `weekend_availability` (jsonb)
- `preferences` columns: `show_me_to`, `discovery_mode`
- `saveLocationPreferences()` upserts to `user_settings` with `onConflict: 'user_id'`
- `set_privacy_mode(mode, enabled, snooze_hours?)` RPC for incognito/snooze
- `set_travel_location(city, lat, lon)` RPC (7-day auto-expiry)
- `set_away_status(message, hours?)` RPC (max 140 chars, social media detection)

---

## 5. Location & Discovery

| Item | Details |
|------|---------|
| **Frontend Screens** | `DiscoverScreen`, `ExploreScreen`, `PreferredMatchScreen`, `SearchScreen`, `LocationPermissionScreen`, `LocationSettingsScreen` |
| **Provider** | `WeekendProvider` (`deckProfiles`, `selectedMode`, `locationPreferences`) |
| **Repository** | `DiscoveryRepository` (`lib/repositories/discovery_repository.dart`) |
| **Supabase Source** | `get_nearby_profiles` RPC (migrations 003, 022, 027, 031), `search_profiles` RPC (migrations 022, 030, 031), `get_surge_state` RPC (migration 031), `compute_crossed_paths` RPC, `user_location_buckets` table |
| **Authentication** | Authenticated user |
| **RLS** | Discovery RPCs are `SECURITY DEFINER`; enforce exclusions internally (blocks, passes, likes, matches, reports, deleted/banned, opted-out, verification_status) |
| **Loading** | `loadDiscoveryProfiles()` sets `deckProfiles`; `SwipeDeck` shows skeletons while loading |
| **Empty State** | `_EmptyDiscovery` with "No profiles right now" + Adjust filters / Rediscover actions |
| **Error State** | Returns empty list; UI shows error banner with retry |
| **Tests** | `discovery_repository_test.dart`, `discover_deck_test.dart`, `filter_logic_test.dart`, `geohash_test.dart`, `location_service_test.dart`, `staging_discovery_integration_test.dart` |

**Key Contracts:**
- `loadDiscoveryProfiles(userId, maxDistanceKm, limit, mode, preferredGenders, ageMin, ageMax)` → calls `get_nearby_profiles`
- Discovery modes: `for_you`, `nearby`, `crossed_paths`, `global`, `city`, `travel`, `interests`, `weekend_plans`, `around_me`
- `search_profiles` — Advanced Search with hard filters (AND semantics): gender, interested_in, age (NULL age excluded), distance, relationship_intent, city, interests, languages, lifestyle (smoking, drinking, exercise, children, pets)
- Distance computed server-side via PostGIS; client never receives raw coordinates
- Privacy-safe `distance_label`: "Nearby", "X km away", or city name
- `record_photo_impressions(photoIds[])` — deduplicated per viewer per UTC day, rate limited (400/day)
- `get_surge_state()` — returns `{active, ends_at, city, threshold}` based on ≥30 active profiles in city in last 45 min
- Crossed paths: `compute_crossed_paths(userId, geohash, city, locality, country)` via geohash-7 buckets

---

## 6. Likes & Passes

| Item | Details |
|------|---------|
| **Frontend Screens** | `DiscoverScreen` (swipe actions), `LikesScreen` (received likes), `SwipeDeck` (action buttons) |
| **Provider** | `WeekendProvider` (`swipeRight`, `swipeLeft`, `likedProfiles`, `swipedProfileIds`) |
| **Repository** | `MatchRepository` (`recordLike`, `recordPass`) |
| **Supabase Source** | `likes` table, `passes` table (migration 001), `record_like` RPC, `record_pass` RPC, `get_received_likes` RPC (migration 026), `enforce_interaction_rate_limit` trigger (migration 026) |
| **Authentication** | Authenticated user |
| **RLS** | `users can read likes sent or received`, `users can create likes for themselves`, `users can delete their own likes`, `users can manage own passes` (migration 002) |
| **Loading** | Optimistic UI: card removed immediately, restored on server failure |
| **Empty State** | `LikesScreen` shows "No likes yet" empty state |
| **Error State** | Card restored to deck; error logged; snackbar if persistent |
| **Tests** | `interactions_contract_test.dart`, `likes_test.dart`, `staging_likes_matches_integration_test.dart` |

**Key Contracts:**
- `record_like(targetId, isStandOut?)` — atomic: deletes pass, inserts/updates like, checks mutual via `check_mutual_like` trigger, returns `{liked, is_stand_out, matched, match_id, conversation_id}`
- `record_pass(targetId)` — atomic: inserts pass, deletes any existing like, returns `{passed, blocked}`
- Rate limits: 200 likes/hour (outbound), 150 likes/hour (inbound per target)
- `get_received_likes(limit, offset)` — returns non-mutual likes with profile data, `is_stand_out`, `priority_weight` (1=normal, 2=priority, 3=priority+standout)
- `notify_on_like` trigger — inserts `new_like` notification (blocked users excluded)
- Blocks in either direction prevent like/pass

---

## 7. Matches

| Item | Details |
|------|---------|
| **Frontend Screens** | `HomeScreen` (Chats tab → `MatchesScreen`), `MatchCelebrationDialog`, `MatchConversationScreen` |
| **Provider** | `WeekendProvider` (`matches` list, `recentMatchCelebration`) |
| **Repository** | `MatchRepository` (`fetchMatches`) |
| **Supabase Source** | `matches` table (migration 001), `get_matches_for_user` RPC (migrations 003, 022, 026), `unmatch_match` RPC (migration 026), `conversations`, `conversation_members` |
| **Authentication** | Authenticated user |
| **RLS** | `users can read matches they are part of` (migration 002); match creation only via `check_mutual_like` trigger |
| **Loading** | `loadMatches()` populates `matches` list |
| **Empty State** | `MatchesScreen` → `WeekendEmptyState` with "No Matches Yet" + Discover action |
| **Error State** | Empty list on failure |
| **Tests** | `staging_likes_matches_integration_test.dart` |

**Key Contracts:**
- Match created automatically by `check_mutual_like` trigger on mutual like (migration 003)
- `get_matches_for_user(userId, limit, offset)` — returns match list with: `match_id`, `other_user_id`, `display_name`, `age` (NULL if unknown), `gender`, `bio`, `city`, `relationship_intent`, `primary_photo_path`, `interests[]`, `shared_interests[]`, `matched_at`, `last_message_text`, `last_message_time`, `unread_count`, `distance_km`, `is_photo_verified`, `trust_score`
- Initiation window status: `initiationStatus` in (`active`, `no_window`, `expired`, `awaiting_you`, `awaiting_them`) — from `MatchRepository` / `get_matches_for_user` extensions
- `unmatch_match(matchId)` — deletes match (cascades to conversations→messages), deletes associated likes/passes
- Blocks unwind matches: `enforce_block_unwind` trigger deletes match, likes, passes, crossed_paths, notifies blocked user

---

## 8. Conversations & Messages

| Item | Details |
|------|---------|
| **Frontend Screens** | `MatchConversationScreen` (chat), `ChatScreen` (legacy) |
| **Provider** | `WeekendProvider` (`chatMessages` map, `sendMessage`) |
| **Repository** | `MessageRepository` (`sendMessage`, `fetchMessages`, `subscribeToMessages`) |
| **Supabase Source** | `messages` table, `conversations`, `conversation_members` (migration 001), `send_message` RPC, `get_conversation_messages` RPC, `enforce_message_rules` trigger (migration 006, updated 026), `notify_on_message` trigger (migration 026) |
| **Authentication** | Authenticated user |
| **RLS** | `users can read messages in their conversations`, `users can send messages to their conversations`, `users can update/delete own messages` (migration 002); `match participants can create conversations` (migration 026) |
| **Loading** | Paginated history; realtime subscription for new messages |
| **Empty State** | "Start chatting!" placeholder |
| **Error State** | Failed send shows retry button; local echo only in unconfigured mode |
| **Tests** | `chat_test.dart`, `staging_messaging_realtime_integration_test.dart` |

**Key Contracts:**
- `sendMessage(matchId, text)` — inserts into `messages` (conversation resolved via match); realtime delivers to both
- `enforce_message_rules` trigger: symmetric block check (either direction blocks), 20 messages/minute rate limit
- `notify_on_message` trigger: inserts `new_message` notification with `match_id` for deep linking
- Realtime: `supabase_realtime` publication includes `messages`, `conversations`, `conversation_members`, `likes`, `matches`, `notifications` (migration 026)
- Risk flags: `messages.risk_flags` array (server-computed: 'url_present', 'money_request', 'off_platform_contact')
- Translation: `translate-message` Edge Function (on-demand)

---

## 9. Message Receipts / Read State

| Item | Details |
|------|---------|
| **Frontend Screens** | `MatchConversationScreen` (read indicators), `HomeScreen` (unread badge on Chats tab) |
| **Provider** | `WeekendProvider` (via `conversation_members.unread_count`), `NotificationService` |
| **Repository** | `MessageRepository` |
| **Supabase Source** | `conversation_members.unread_count`, `conversation_members.last_read_at`, `notifications` table |
| **Authentication** | Authenticated user |
| **RLS** | `users can manage own conversation membership` (migration 002) |
| **Loading** | Realtime updates via `conversation_members` subscription |
| **Empty State** | N/A |
| **Error State** | N/A |
| **Tests** | `staging_messaging_realtime_integration_test.dart` |

**Key Contracts:**
- `conversation_members.unread_count` incremented on new message for recipient
- `last_read_at` updated when user opens conversation
- Unread count aggregated for Chats tab badge
- `notification_unread_count()` RPC for notification centre badge

---

## 10. Notifications

| Item | Details |
|------|---------|
| **Frontend Screens** | `NotificationCentreScreen`, `NotificationSettingsScreen` |
| **Provider** | `NotificationService` (`lib/services/notification_service.dart`), `NotificationPreferencesStore` |
| **Repository** | `NotificationRepository` (`lib/repositories/notification_repository.dart`) |
| **Supabase Source** | `notifications` table (migration 001, extended 026), `get_notifications` RPC, `mark_all_notifications_read` RPC, `notification_unread_count` RPC, `send-notification` Edge Function (FCM) |
| **Authentication** | Authenticated user |
| **RLS** | `users can read own notifications`, `users can mark own notifications as read` (migration 002) |
| **Loading** | Paginated list; realtime subscription for foreground delivery |
| **Empty State** | "No notifications yet" |
| **Error State** | Toast on fetch failure |
| **Tests** | `notification_service_test.dart`, `notification_preferences_test.dart` |

**Key Contracts:**
- Notification types: `new_match`, `new_message`, `new_like` (migration 026), `referral_success`, `plan_invitation`, `safety_alert`, `verification_result`
- Payload includes `match_id` for deep linking to `/chat/:matchId`
- `get_notifications(limit, offset)` — paginated, ordered by `created_at desc`
- `mark_all_notifications_read()` — returns count marked
- `notification_unread_count()` — single COUNT query
- FCM: `send-notification` Edge Function sends push; `NotificationService` handles tap → router navigation
- Preferences: `user_settings.push_notifications_enabled`, `discovery_emails_enabled`

---

## 11. Weekend Plans

| Item | Details |
|------|---------|
| **Frontend Screens** | `PlansScreen` (Discover tab entry), Plan detail sheet |
| **Provider** | `WeekendProvider` (`plans` list, `createPlan`, `togglePlanJoin`) |
| **Repository** | `PlanRepository` (`fetchPlans`, `createPlan`, `togglePlanJoin`) |
| **Supabase Source** | `plans` table, `plan_participants` (migration 001, RLS fixed 013) |
| **Authentication** | Authenticated user |
| **RLS** | `public plans are visible to authenticated users`, `users can manage own plans`, `users can read plans they participate in`, `users can join/leave plans` (migrations 002, 013) |
| **Loading** | Optimistic insert for create; re-fetch after server confirmation |
| **Empty State** | "No plans yet" |
| **Error State** | Rollback optimistic insert on failure; snackbar |
| **Tests** | `staging_profile_integration_test.dart` (plans covered) |

**Key Contracts:**
- `fetchPlans(userId)` — returns public plans + user's own
- `createPlan(title, category, venue, time, description)` — inserts `plans` + `plan_participants` (creator auto-joined)
- `togglePlanJoin(planId, userName)` — inserts/deletes `plan_participants`
- Categories: Coffee, Dinner, Hiking, Concert, Movies, Travel, Sports, Art, Gaming, Events
- Privacy levels: public, friends_only, private

---

## 12. Reports & Blocks

| Item | Details |
|------|---------|
| **Frontend Screens** | `SafetyCenterScreen`, Report/Block dialogs (in `ProfileViewerScreen`, `MatchConversationScreen`), `SafetyDialogs` |
| **Provider** | `WeekendProvider` (`blockUser`, `reportUser`, `unblockUser`, `loadBlockedUserIds`) |
| **Repository** | `SafetyRepository` (`blockUser`, `unblockUser`, `reportUser`, `fetchBlockedUserIds`) |
| **Supabase Source** | `blocks` table, `reports` table (migration 001, extended 026), `submit_report` RPC (migration 026), `enforce_block_unwind` trigger (migration 026) |
| **Authentication** | Authenticated user |
| **RLS** | `users can manage own blocks`, `users can read blocks involving them`, `users can create reports`, `users can read reports they created` (migration 002) |
| **Loading** | Immediate optimistic UI update; server persists |
| **Empty State** | "No blocked users" |
| **Error State** | Rethrows on failure; UI shows error snackbar |
| **Tests** | `staging_safety_integration_test.dart` |

**Key Contracts:**
- `blockUser(blockerId, blockedId)` — inserts `blocks`; trigger `enforce_block_unwind` deletes match, likes, passes, crossed_paths, notifies blocked user
- `reportUser(reporterId, reportedId, reason)` — calls `submit_report` RPC (validates category, rate limits 20/day, deduplicates pending); then calls `blockUser`
- `submit_report` categories: profile, photo, message, scam, harassment, inappropriate_content, impersonation, spam, underage, unsafe_behavior, other
- One open report per reporter/target pair (unique partial index)
- Blocks are symmetric for messaging: `enforce_message_rules` checks both directions

---

## 13. Account Deletion

| Item | Details |
|------|---------|
| **Frontend Screens** | Settings → Account Deletion (password confirmation dialog) |
| **Provider** | `AuthNotifier` (`deleteAccount`) |
| **Repository** | `AuthRepository` (`deleteAccount`) |
| **Supabase Source** | `account-deletion` Edge Function, `delete_user_account` RPC (migration 003) |
| **Authentication** | Authenticated user + **password re-authentication required** |
| **RLS** | N/A (service role in Edge Function) |
| **Loading** | `isLoading` state during deletion |
| **Empty State** | N/A |
| **Error State** | Specific errors: `password_required`, `reauth_failed`, `no_password_credential` (OAuth/phone-only accounts) |
| **Tests** | `staging_account_deletion_integration_test.dart` |

**Key Contracts:**
- **Password mandatory** — session token alone insufficient for irreversible deletion
- Edge Function: verifies password via throwaway `signInWithPassword` → calls `delete_user_account` RPC → `auth.admin.deleteUser()` → deletes Storage files → revokes sessions
- `delete_user_account` RPC: cleans up referrals, verification_requests, moderation_events, plans; cascades delete profiles/photos/matches/messages/blocks/reports via FK
- OAuth/phone-only accounts: must contact support (no password to verify)

---

## 14. Device Tokens (Push)

| Item | Details |
|------|---------|
| **Frontend Screens** | N/A (handled in `NotificationService.initialize()`) |
| **Provider** | `NotificationService` |
| **Repository** | N/A |
| **Supabase Source** | `device_tokens` table (migration 027) |
| **Authentication** | Authenticated user |
| **RLS** | User can manage own tokens |
| **Loading** | Background on app start |
| **Empty State** | N/A |
| **Error State** | Logged, non-blocking |
| **Tests** | N/A |

**Key Contracts:**
- FCM token registered on app start via `NotificationService`
- Token refreshed on rotation
- Used by `send-notification` Edge Function for push delivery

---

## 15. Administrator Functionality

| Item | Details |
|------|---------|
| **Frontend Screens** | Separate Next.js app at `admin/` (not in Flutter) |
| **Provider** | N/A |
| **Repository** | N/A |
| **Supabase Source** | Service-role key only (server-side); `admin/` reads via Supabase Admin Client |
| **Authentication** | Admin dashboard auth (email/password + MFA), roles: Owner, Admin, Viewer |
| **RLS** | N/A (bypasses RLS with service role) |
| **Loading** | Dashboard data fetching |
| **Empty State** | N/A |
| **Error State** | Dashboard error boundaries |
| **Tests** | Playwright E2E in `admin/` |

**Key Contracts:**
- **Must remain separate** from Flutter app (project protection rule)
- Service-role key **never in client code**
- Features: Release readiness, Build history, Test results, Security center, Backend health, Play compliance, Performance, Issues/remediation, Release management, Audit reports, Admin settings
- Metrics sourced from: `profiles`, `matches`, `messages`, `notifications`, `reports`, `blocks`, `plans`, `referrals`, `photo_impressions`, Edge Function logs

---

## Summary Table: All Backend Contracts

| Feature | Tables | RPCs | Edge Functions | Realtime | Key Security |
|---------|--------|------|----------------|----------|--------------|
| Auth | `auth.users`, `profiles` | — | `passkey-register`, `passkey-authenticate`, `account-deletion` | `onAuthStateChange` | Password re-auth for deletion |
| Profiles | `profiles`, `profile_photos`, `user_interests`, `interests`, `user_settings`, `preferences`, `verification_requests` | `ensure_interest`, `detect_social_media_in_text` | `get-photo-urls` | — | RLS on all; moderation-only verification |
| Discovery | `profiles`, `user_location_buckets`, `crossed_paths` | `get_nearby_profiles`, `search_profiles`, `get_surge_state`, `compute_crossed_paths`, `record_photo_impressions` | — | — | `SECURITY DEFINER`; privacy-safe distance; blocks/passes/likes/matches excluded |
| Likes/Passes | `likes`, `passes` | `record_like`, `record_pass`, `get_received_likes` | — | `likes` published | Rate limits (200/hr out, 150/hr in); symmetric blocks |
| Matches | `matches`, `conversations`, `conversation_members` | `get_matches_for_user`, `unmatch_match` | — | `matches`, `conversation_members` published | Trigger-only creation; block unwinds |
| Messages | `messages`, `conversations`, `conversation_members` | `send_message`, `get_conversation_messages` | `translate-message` | `messages`, `conversations`, `conversation_members` published | Symmetric block; 20/min rate limit; risk flags |
| Notifications | `notifications` | `get_notifications`, `mark_all_notifications_read`, `notification_unread_count` | `send-notification` (FCM) | `notifications` published | User-only access |
| Plans | `plans`, `plan_participants` | — | — | — | Public readable; creator manages |
| Reports/Blocks | `blocks`, `reports` | `submit_report` | — | — | Symmetric block; report rate limit; dedup |
| Account Deletion | (cascades) | `delete_user_account` | `account-deletion` | — | Password re-auth; service role only |
| Entitlements | `user_entitlements` | `has_feature_entitlement`, `get_my_entitlements` | — | — | Read-only for user; grant via service role |
| Privacy Modes | `user_settings` (incognito, snooze, travel, away) | `set_privacy_mode`, `set_travel_location`, `set_away_status` | — | — | Entitlement-gated; 7-day travel expiry |
| Spotlight | `spotlight_windows` | `activate_spotlight`, `get_my_spotlight` | — | — | 3/month limit; 4hr window; soft ranking only |
| Photo Insights | `photo_impressions` | `record_photo_impressions`, `get_my_photo_insights` | — | — | Per-viewer dedup; 400/day limit; owner cannot see viewer data |

---

## Notes for Frontend Implementation

1. **Never bypass RLS** — all data access through RPCs or Supabase client with user JWT
2. **Never fabricate data** — unknown age = NULL/0, not 25; empty discovery = genuine empty state
3. **Optimistic UI with rollback** — likes/passes/plans: remove locally, restore on server error
4. **Realtime subscriptions** — cleanup on auth change; single subscription per feature
5. **Deep links** — `/chat/:matchId` resolves match → conversation; notifications carry `match_id`
6. **Privacy-first** — no raw coordinates in client; distance labels only; incognito/snooze respected server-side
7. **Rate limits** — client should not retry aggressively; server enforces
8. **Account deletion** — password mandatory; OAuth/phone-only → support flow
9. **Admin dashboard** — completely separate; service role never in Flutter

---

**Phase 1 Complete.** Ready for Phase 2 — Design System Specification.