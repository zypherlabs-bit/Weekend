# Weekend Backend Wiring Matrix

**Status:** Phase 3–8 reference
**Branch:** `frontend-redesign-weekend`
**Date:** Mon Dec 07 2026

## Principle

The UI never calls Supabase directly. UI → Riverpod provider/notifier → repository → Supabase (RPC, table, Storage, Realtime, or Edge Function). No service-role credentials or secrets in the app. RLS is never weakened. All data is real; no mock/fabricated data in production paths.

---

## 1. Authentication & session

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Session restore | `authStateProvider` (AuthNotifier) | `AuthRepository` | `Supabase.instance.client.auth.currentSession`, `onAuthStateChange` stream | Yes |
| Sign in (email/password) | `authStateProvider` | `AuthRepository` | `client.auth.signInWithPassword` | No |
| Sign in (passkey) | `authStateProvider` | `AuthRepository` + `PasskeyService` | `client.auth.passkey.startAuthentication` / `verifyAuthentication` | No |
| Sign up | `authStateProvider` | `AuthRepository` | `client.auth.signUp` with metadata | No |
| Resend confirmation | `authStateProvider` | `AuthRepository` | `client.auth.resend(type: OtpType.signup)` | No |
| Forgot password | `authStateProvider` | `AuthRepository` | `client.auth.resetPasswordForEmail` | No |
| Reset password | `authStateProvider` | `AuthRepository` | `client.auth.updateUser(UserAttributes(password:))` | Yes (recovery session) |
| MFA challenge (login) | `authStateProvider` | `AuthRepository` | `client.auth.mfa.challengeAndVerify` | Yes |
| MFA enrollment | `authStateProvider` | `AuthRepository` | `client.auth.mfa.enroll`, `verifyEnrollment` | Yes |
| Recovery codes | `authStateProvider` | `AuthRepository` | `generate_mfa_recovery_codes`, `consume_mfa_recovery_code`, `mfa_recovery_code_count` RPCs | Yes |
| Passkey register | `authStateProvider` | `AuthRepository` + `PasskeyService` | `client.auth.passkey.startRegistration` / `verifyRegistration` | Yes (confirmed, non-anonymous) |
| Passkey list/delete | `authStateProvider` | `AuthRepository` | `client.auth.passkey.list()`, `delete(passkeyId:)` | Yes |
| Sign out | `authStateProvider` | `AuthRepository` | `client.auth.signOut()` | Yes |
| Sign out all devices | `authStateProvider` | `AuthRepository` | `client.auth.signOut(scope: SignOutScope.global)` | Yes |
| Delete account | `authStateProvider` | `AuthRepository` | `account-deletion` Edge Function (`userId`, `reason`, `password`) | Yes |
| Profile setup check | `authStateProvider` | (inline Supabase query) | `profiles` SELECT `id, display_name, city` | Yes |

---

## 2. Discovery (Discover tab)

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Load deck profiles | `weekendProvider.loadDiscoveryProfiles` | `DiscoveryRepository.loadDiscoveryProfiles` | `get_nearby_profiles` RPC (PostGIS distance, privacy-safe) | Yes |
| Load photos per profile | `weekendProvider.loadDiscoveryProfiles` (enrich) | `DiscoveryRepository.fetchProfilePhotos` | `profile_photos` SELECT + `get-photo-urls` Edge Function (signed URLs) | Yes |
| Record photo impression | `DiscoverScreen._recordSeenImpression` | `DiscoveryRepository.recordPhotoImpressions` | `record_photo_impressions` RPC (deduplicated/viewer/day) | Yes |
| Swipe right (like) | `weekendProvider.swipeRight` | `MatchRepository.recordLike` | `record_like` RPC (transactional match via `check_mutual_like` trigger) | Yes |
| Swipe left (pass) | `weekendProvider.swipeLeft` | `MatchRepository.recordPass` | `record_pass` RPC (withdraws outstanding like) | Yes |
| Super like (stand-out) | `weekendProvider.swipeRight(isStandOut:)` | `MatchRepository.recordLike` | `record_like` RPC with `p_is_stand_out: true` | Yes |
| Discovery mode switch | `weekendProvider.selectDiscoveryMode` | (state only) | `get_nearby_profiles` with `p_discovery_mode` | Yes |
| Set discovery radius | `weekendProvider.setDiscoveryRadius` | (state only, persisted via `saveLocationPreferences`) | `user_settings` upsert (`max_distance_km`) | Yes |
| Save location preferences | `weekendProvider.saveLocationPreferences` | (inline Supabase query) | `user_settings` upsert `onConflict: 'user_id'` | Yes |
| Update location | `weekendProvider.updateLocationIfNeeded` | `DiscoveryRepository.updateLocation` | `profiles` UPDATE (approximate coords), `user_location_buckets` upsert (geohash), `compute_crossed_paths` RPC | Yes |
| Location permission | `LocationService.requestPermission` | (geolocator + permission_handler) | OS permission (no backend) | No |
| Swipe surge state | `surgeProvider` | `DiscoveryRepository.getSurgeState` | `get_surge_state` RPC (server-derived, aggregated only) | Yes |
| Crossed paths | `weekendProvider.loadCrossedPaths` | `DiscoveryRepository.fetchCrossedPaths` | `crossed_paths` SELECT | Yes |

**Privacy:** Raw coordinates never reach the client. Distance is computed server-side. Photos are private bucket → short-lived signed URLs.

---

## 3. Explore

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Mode-based discovery | `weekendProvider.loadDiscoveryProfiles` | `DiscoveryRepository.loadDiscoveryProfiles` | `get_nearby_profiles` with `p_discovery_mode` | Yes |
| Advanced search / category filter | `searchProvider.applyFilters` | `DiscoveryRepository.searchProfiles` | `search_profiles` RPC (genders, age, intents, cities, interests, languages, lifestyle) | Yes |
| Radius filter | `weekendProvider.setDiscoveryRadius` | (state) | `user_settings` upsert | Yes |

**No category is faked.** Each Explore category maps to a real `search_profiles` parameter. If no equivalent exists, the category is unavailable.

---

## 4. Likes

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Load received likes | `receivedLikesProvider.load` | `MatchRepository.fetchReceivedLikes` | `get_received_likes` RPC (non-mutual only) | Yes |
| Load more likes | `receivedLikesProvider.loadMore` | `MatchRepository.fetchReceivedLikes` | `get_received_likes` RPC with offset | Yes |
| Like back | `LikesScreen._likeBack` → `weekendProvider.swipeRight` | `MatchRepository.recordLike` | `record_like` RPC | Yes |
| Pass on received like | `LikesScreen._pass` → `weekendProvider.swipeLeft` | `MatchRepository.recordPass` | `record_pass` RPC | Yes |
| Remove locally | `ReceivedLikesNotifier.remove` | (state only) | N/A (server write already done via `record_pass`) | Yes |

**Outgoing likes list:** No dedicated backend query exists. Not fabricated — marked unavailable.

---

## 5. Matches & Chats

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Load matches | `weekendProvider.loadMatches` | `MatchRepository.fetchMatches` | `get_matches_for_user` RPC (profiles, photos, interests, last message, unread count) | Yes |
| Open conversation | `/chat/:matchId` → `MatchConversationScreen` → `ChatScreen` | (state lookup) | None (match must be in loaded state) | Yes |
| Send message | `weekendProvider.sendMessage` | `MessageRepository.sendMessage` | `conversations` insert (if missing) + `messages` insert | Yes |
| Realtime messages | `MessageRepository.subscribeToMessages` | `MessageRepository.subscribeToMessages` | `conversations` stream + `messages` stream (Realtime) | Yes |
| Mark read | `MessageRepository.markMessagesAsRead` | `MessageRepository.markMessagesAsRead` | `conversation_members` UPDATE `last_read_at` | Yes |
| Translate message | `ChatScreen` → `MessageRepository.translateMessage` | `MessageRepository.translateMessage` | `translate-message` Edge Function | Yes |
| Extend window | `ChatScreen._extendWindow` | `MatchRepository.extendMatch` | `extend_match` RPC | Yes |
| Rematch | `ChatScreen._rematch` | `MatchRepository.recordLike` | `record_like` RPC (re-matches via trigger) | Yes |
| Unmatch | (from match/chat) | `MatchRepository.unmatchMatch` | `unmatch_match` RPC (cascades to conversations/messages/likes) | Yes |
| Block | `weekendProvider.blockUser` | `SafetyRepository.blockUser` | `blocks` INSERT | Yes |
| Report | `weekendProvider.reportUser` | `SafetyRepository.reportUser` | `submit_report` RPC (rate-limited, de-duplicated) | Yes |

**Message ordering:** `created_at` ascending. **Duplicate prevention:** Realtime stream + persisted row; no local echo when backend present. **RLS:** Enforced server-side. **Blocked-user restrictions:** `record_like` refuses when either party blocked the other.

---

## 6. Profile

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Load own profile | `weekendProvider.loadCurrentUser` / `refreshProfile` | `ProfileRepository.fetchUserProfile` | `profiles` SELECT (explicit columns; raw location cols not grantable) | Yes |
| Load photos | `weekendProvider.loadCurrentUser` | `DiscoveryRepository.fetchProfilePhotos` | `profile_photos` SELECT (approved) + signed URLs | Yes |
| Load interests | `weekendProvider.loadCurrentUser` | `DiscoveryRepository.fetchUserInterests` | `get_user_interests` RPC | Yes |
| Edit/save profile | `weekendProvider.updateProfile` | `ProfileRepository.updateProfile` → `saveProfileWithRecovery` | `profiles` UPDATE (orphan recovery: INSERT if missing) | Yes |
| Update DOB | `EditProfileScreen` → `ProfileRepository.updateDateOfBirth` | `ProfileRepository.updateDateOfBirth` | `profiles` UPDATE `date_of_birth` (age 18–120 enforced) | Yes |
| Upload photo | `ProfileScreen`/`EditProfileScreen` → `ProfileRepository.uploadProfilePhoto` | `ProfileRepository.uploadProfilePhoto` | Storage `profile-photos` uploadBinary + `profile_photos` INSERT | Yes |
| Reorder photos | `EditProfileScreen._movePhoto` | `ProfileRepository.reorderPhotos` | `set_profile_photo_order` RPC | Yes |
| Set primary | `EditProfileScreen._makePrimary` | `ProfileRepository.setPrimaryPhoto` | `set_primary_profile_photo` RPC | Yes |
| Delete photo | `EditProfileScreen._deletePhoto` | `ProfileRepository.deletePhoto` | Storage remove + `profile_photos` DELETE (min-photo check) | Yes |
| Min/max photos | `EditProfileScreen` | `ProfileRepository.minimumPhotos` / `maximumPhotos` | RPCs `minimum_profile_photos`, `maximum_profile_photos` | Yes |
| Photo verification | `VerificationDialog` | `photo-verification` Edge Function | (Edge Function) | Yes |
| Opening moves | `OpeningMovesDialog` | (opening moves data) | (server-authored prompts) | Yes |
| Visibility/Spotlight | `VisibilityDialog` | `PrivacyRepository` | `set_privacy_mode`, photo-insights RPCs | Yes |

---

## 7. Notifications

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Load notifications | `notificationCentreProvider.load` | `NotificationRepository.fetchNotifications` | `get_notifications` RPC | Yes |
| Load more | `notificationCentreProvider.loadMore` | `NotificationRepository.fetchNotifications` | `get_notifications` RPC with offset | Yes |
| Unread count | `unreadCountProvider.refresh` | `NotificationRepository.unreadCount` | `notification_unread_count` RPC (indexed COUNT) | Yes |
| Mark read | `notificationCentreProvider.markRead` | `NotificationRepository.markAsRead` | `notifications` UPDATE `is_read: true` | Yes |
| Mark all read | `notificationCentreProvider.markAllRead` | `NotificationRepository.markAllAsRead` | `mark_all_notifications_read` RPC | Yes |
| Realtime subscribe | `notificationCentreProvider.subscribe` | `NotificationRepository.subscribeToNotifications` | `notifications` stream (inserts only, `user_id` filter) | Yes |
| FCM token save | `NotificationService._saveDeviceToken` | (inline Supabase query) | `device_tokens` upsert | Yes |
| FCM token revoke | `NotificationService.revokeDeviceToken` | (inline Supabase query) | `device_tokens` DELETE | Yes |

---

## 8. Settings & account

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Push notification pref | `SettingsDialog` | (inline Supabase query) | `user_settings` upsert `push_notifications_enabled` | Yes |
| Biometric lock | `SettingsDialog` | `BiometricAuthService` / `AppLockService` | Local secure storage (no backend) | Yes (local) |
| 2FA status | `SettingsDialog` | `AuthRepository.isMfaEnabled` | `client.auth.mfa.listFactors` | Yes |
| Change password | `SettingsDialog` | `AuthRepository.resetPassword` | `client.auth.resetPasswordForEmail` | Yes |
| Language | `SettingsDialog` | — | (no backend; English only) | No |
| Privacy modes | `PrivacyModesDialog` | `PrivacyRepository` | `set_privacy_mode` (incognito/snooze), `set_away_status`, `set_travel_location`, `setShowOnlineNow` | Yes |
| Location settings | `weekendProvider` | `DiscoveryRepository.updateLocation` | `profiles` UPDATE + `user_location_buckets` | Yes |
| Safety center | `weekendProvider` | `SafetyRepository` | `blockUser`, `reportUser`, `fetchBlockedUserIds` | Yes |
| Support | `SupportDialog` | (support ticket RPCs) | (support ticket submission) | Yes |
| Delete account | `SettingsDialog` → `authStateProvider.deleteAccount` | `AuthRepository.deleteAccount` | `account-deletion` Edge Function | Yes |

---

## 9. Weekend Plans

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Load plans | `weekendProvider.loadPlans` | `PlanRepository.fetchPlans` | `plans` SELECT + `profiles` (creator names) + `plan_participants` | Yes |
| Create plan | `weekendProvider.createPlan` | `PlanRepository.createPlan` | `plans` INSERT + `plan_participants` INSERT | Yes |
| Join/leave plan | `weekendProvider.togglePlanJoin` | `PlanRepository.togglePlanJoin` | `plan_participants` INSERT/DELETE | Yes |

---

## 10. Ads

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Ad timer / serve ad | `AdService` | `AdRepository` | `serve-ad` Edge Function | Yes |
| Ad impression/event | `AdService` | `AdRepository` | Event recording (advisory; server-validated) | Yes |

---

## 11. Date ideas

| Feature | Provider | Repository | Backend operation | Auth required |
|---|---|---|---|---|
| Generate date ideas | `weekendProvider.generateDateIdeas` | `DateIdeasRepository.fetchDateIdeas` | `date-ideas` Edge Function (Gemini + fallbacks) | Yes |

---

## 12. Backend files NOT changed by this frontend redesign

Per the non-negotiable constraints:
- No changes to `supabase/migrations/` (001–038 + held 029).
- No changes to `supabase/functions/` (account-deletion, date-ideas, get-photo-urls, icebreaker, passkey-authenticate, passkey-register, photo-verification, send-notification, serve-ad, translate-message).
- No changes to RLS policies, storage buckets, or table structures.
- Android application ID `com.zypherlabs.weekend` unchanged.

The frontend redesign reuses **all existing** backend operations. Any future feature (e.g. typing indicators, message attachments, outgoing-likes list, translation without the Edge Function) would require separate backend work and is documented as unavailable — not faked.
