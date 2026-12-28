# Backend Integration Contract

**Project**: Weekend Complete Frontend Replacement
**Date**: 2026-12-08
**Version**: 1.0

---

## 1. Contract Overview

This document defines the exact backend contract for every frontend feature. Each entry maps a UI action to its repository method, RPC/Edge Function, input/output models, and error handling.

**Principle**: The backend is the authoritative source of truth. The frontend never fabricates data, never bypasses validation, and never assumes success without server confirmation.

---

## 2. Authentication & Onboarding

### 2.1 Sign Up with Email

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `SignupWizardScreen` (5 steps) |
| **State Provider** | `authStateProvider` → `AuthNotifier.signUpWithEmail()` |
| **Repository** | `AuthRepository.signUpWithEmail()` |
| **Backend Endpoint** | Supabase Auth `signUp()` + `handle_new_user` trigger (migration 015) |
| **Input Model** | `email`, `password`, `fullName`, `dateOfBirth`, `gender`, `relationshipIntent` |
| **Output Model** | `WeekendAuthState` with `awaitingEmailConfirmation=true`, `pendingEmail`, `pendingPassword` |
| **Auth Required** | No (creates session) |
| **RLS Requirement** | `profiles` INSERT via trigger (service role) |
| **Error Mapping** | `email_exists` → "Account exists. Try signing in.", `signup_disabled` → "Signups disabled", `over_email_send_rate_limit` → "Too many emails. Wait a few minutes." |
| **Retry Policy** | None (user must re-enter) |
| **Success State** | `awaitingEmailConfirmation=true`, shows ConfirmEmailScreen |
| **Analytics** | `signup_started(method: 'email')`, `signup_completed` |

### 2.2 Email Confirmation

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ConfirmEmailScreen` |
| **State Provider** | `authStateProvider` → `AuthNotifier.completeSignupAndSignIn()` |
| **Repository** | `AuthRepository` (via `signInWithEmail`) |
| **Backend Endpoint** | Supabase Auth `signInWithPassword()` (after email link clicked) |
| **Input Model** | `pendingEmail`, `pendingPassword` (from state) |
| **Output Model** | `WeekendAuthState` with `isAuthenticated=true`, `needsProfileSetup=true` |
| **Auth Required** | Creates session |
| **RLS Requirement** | Session established |
| **Error Mapping** | `email_not_confirmed` → Stay on confirmation screen with resend option |
| **Retry Policy** | Resend email (rate limited by Supabase) |
| **Success State** | Navigate to `/edit-profile` (profile setup) |
| **Analytics** | `signup_completed` |

### 2.3 Sign In with Email

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `AuthScreen` |
| **State Provider** | `authStateProvider` → `AuthNotifier.signInWithEmail()` |
| **Repository** | `AuthRepository.signInWithEmail()` |
| **Backend Endpoint** | Supabase Auth `signInWithPassword()` |
| **Input Model** | `email`, `password` |
| **Output Model** | `WeekendAuthState` with `isAuthenticated=true`, `needsMfaChallenge` if AAL1→AAL2 |
| **Auth Required** | Creates session |
| **RLS Requirement** | Session established |
| **Error Mapping** | `invalid_credentials` → "Incorrect email or password.", `email_not_confirmed` → Route to confirmation |
| **Retry Policy** | 5 attempts per 5 min (MfaAttemptLimiter) |
| **Success State** | `/edit-profile` if `needsProfileSetup`, else `/home` |
| **Analytics** | `signin_completed(method: 'email')` |

### 2.4 Passkey Registration

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `SecuritySetupScreen` → Passkey section |
| **State Provider** | `authStateProvider` → `AuthNotifier.registerPasskey()` |
| **Repository** | `AuthRepository.registerPasskey()` |
| **Backend Endpoint** | Supabase Auth `passkey.startRegistration()` → Android Credential Manager → `passkey.verifyRegistration()` |
| **Input Model** | `friendlyName` (optional) |
| **Output Model** | `PasskeyOperationResult.success(passkeyId)` |
| **Auth Required** | Yes (confirmed, non-anonymous session) |
| **RLS Requirement** | Service role for credential storage |
| **Error Mapping** | `passkey_disabled` → "Passkeys not enabled yet", `webauthn_verification_failed` → "Could not verify. Try again." |
| **Retry Policy** | User can retry immediately |
| **Success State** | Passkey listed in security settings |
| **Analytics** | `passkey_registered` |

### 2.5 Passkey Sign In

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `AuthScreen` → "Sign in with Passkey" |
| **State Provider** | `authStateProvider` → `AuthNotifier.signInWithPasskey()` |
| **Repository** | `AuthRepository.signInWithPasskey()` |
| **Backend Endpoint** | Supabase Auth `passkey.startAuthentication()` → Android Credential Manager → `passkey.verifyAuthentication()` |
| **Input Model** | None (discoverable credential) |
| **Output Model** | `PasskeyOperationResult.success(session)` |
| **Auth Required** | No (creates session) |
| **RLS Requirement** | Session established |
| **Error Mapping** | `webauthn_credential_not_found` → "Passkey not registered", `passkey_disabled` → Fallback to email |
| **Retry Policy** | User can retry |
| **Success State** | `/edit-profile` if `needsProfileSetup`, else `/home` |
| **Analytics** | `signin_completed(method: 'passkey')` |

### 2.6 MFA (TOTP) Enrollment

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `MfaEnrollmentScreen` |
| **State Provider** | `authStateProvider` → `AuthNotifier` (via `AuthRepository.enrollTotp()`) |
| **Repository** | `AuthRepository.enrollTotp()` + `verifyEnrollment()` |
| **Backend Endpoint** | Supabase Auth `mfa.enroll()` → `mfa.challenge()` → `mfa.verify()` |
| **Input Model** | `issuer`, `friendlyName` |
| **Output Model** | `MfaEnrollment(factorId, totpUri, secret, qrCode)` → then `bool` verified |
| **Auth Required** | Yes (AAL2 session after verify) |
| **RLS Requirement** | Service role for factor storage |
| **Error Mapping** | Invalid code → "Incorrect code. X attempts left." |
| **Retry Policy** | 5 attempts per 5 min lockout |
| **Success State** | MFA enabled, backup codes shown once |
| **Analytics** | `mfa_enrolled` |

### 2.7 MFA Challenge (Step-Up)

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `MfaChallengeScreen` |
| **State Provider** | `authStateProvider` → `AuthNotifier.verifyMfaChallenge()` |
| **Repository** | `AuthRepository.verifyLoginCode()` |
| **Backend Endpoint** | Supabase Auth `mfa.challengeAndVerify()` |
| **Input Model** | `factorId`, `code` |
| **Output Model** | `WeekendAuthState` with `isAuthenticated=true`, `needsMfaChallenge=false` |
| **Auth Required** | Yes (AAL1 session exists) |
| **RLS Requirement** | Session promoted to AAL2 |
| **Error Mapping** | Invalid/expired → "Incorrect code. X attempts left." Lockout → "Try again in 5 min." |
| **Retry Policy** | 5 attempts per 5 min per factor |
| **Success State** | Navigate to intended protected screen |
| **Analytics** | `mfa_challenge_verified` |

### 2.8 Account Deletion

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | Settings → Delete Account |
| **State Provider** | `authStateProvider` → `AuthNotifier.deleteAccount()` |
| **Repository** | `AuthRepository.deleteAccount()` |
| **Backend Endpoint** | Edge Function `account-deletion` (service role) |
| **Input Model** | `password` (required), `reason` |
| **Output Model** | `bool` success |
| **Auth Required** | Yes (password verified server-side) |
| **RLS Requirement** | Service role bypasses RLS for cleanup |
| **Error Mapping** | Wrong password → "Incorrect password", Function error → "Deletion failed. Try again." |
| **Retry Policy** | User must re-enter password |
| **Success State** | Signed out, back to onboarding |
| **Analytics** | `account_deleted(reason: String)` |

---

## 3. Profile Management

### 3.1 Load Current User Profile

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ProfileScreen`, `HomeScreen` init |
| **State Provider** | `profileProvider` → `ProfileNotifier.loadCurrentUser()` |
| **Repository** | `ProfileRepository.fetchUserProfile()` + `DiscoveryRepository.fetchProfilePhotos()` + `fetchUserInterests()` |
| **Backend Endpoint** | `profiles` SELECT + `profile_photos` SELECT + `get_user_interests` RPC |
| **Input Model** | `userId` (from auth session) |
| **Output Model** | `UserProfile` with photos, interests, prompts, lifestyle, availability |
| **Auth Required** | Yes |
| **RLS Requirement** | `profiles` SELECT own row, `profile_photos` SELECT own approved |
| **Error Mapping** | Network → Keep placeholder, show "Could not load profile" toast |
| **Retry Policy** | Auto-retry on pull-to-refresh |
| **Success State** | Profile displayed with completion % |
| **Analytics** | `profile_loaded` |

### 3.2 Update Profile

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `EditProfileScreen` → Save |
| **State Provider** | `profileProvider` → `ProfileNotifier.updateProfile()` |
| **Repository** | `ProfileRepository.updateProfile()` (with `saveProfileWithRecovery`) |
| **Backend Endpoint** | `profiles` UPDATE/INSERT (own row) + `user_interests` DELETE/INSERT + `user_settings` UPSERT + `preferences` INSERT |
| **Input Model** | Full `UserProfile` (name, bio, city, occupation, education, prompts, interests, languages, lifestyle, availability) |
| **Output Model** | `List<String>` warnings (non-blocking) |
| **Auth Required** | Yes |
| **RLS Requirement** | `profiles` UPDATE own row, `user_interests` DELETE/INSERT own, `user_settings` UPSERT own |
| **Error Mapping** | `ProfileSaveException` classified: `noRow` → "Profile not ready. Save details first.", `validation` → User message, `rls` → "Sign out and back in", `auth` → "Session expired" |
| **Retry Policy** | User taps Save again |
| **Success State** | Profile refreshed, warnings toasted, completion % updated |
| **Analytics** | `profile_edit_completed(sectionsChanged: [...])` |

### 3.3 Upload Profile Photo

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `EditProfileScreen` → Photo gallery → Camera/Gallery picker |
| **State Provider** | `profileProvider` → `ProfileNotifier.uploadPhoto()` |
| **Repository** | `ProfileRepository.uploadProfilePhoto()` |
| **Backend Endpoint** | Storage `profile-photos` bucket (private) → `profile_photos` INSERT |
| **Input Model** | `Uint8List` (compressed JPEG), `isPrimary` |
| **Output Model** | `String` storagePath |
| **Auth Required** | Yes |
| **RLS Requirement** | Storage folder `userId/`, `profile_photos` INSERT own row |
| **Error Mapping** | `StorageException` → Bucket/RLS/Size/Mime mapped to user messages, `profile_photos` INSERT FK → "Save details first" |
| **Retry Policy** | User retries upload |
| **Success State** | Photo appears in grid, primary badge if first, moderation status pending |
| **Analytics** | `photo_uploaded(count: Int)` |

### 3.4 Reorder Photos

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `EditProfileScreen` → Drag handles |
| **State Provider** | `profileProvider` → `ProfileNotifier.reorderPhotos()` |
| **Repository** | `ProfileRepository.reorderPhotos()` |
| **Backend Endpoint** | RPC `set_profile_photo_order` |
| **Input Model** | `List<String> photoIds` (complete ordered list) |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC validates ownership of all photoIds |
| **Error Mapping** | Ownership violation → "Could not reorder. Try again." |
| **Retry Policy** | User drags again |
| **Success State** | Grid order updated, primary moves to first |
| **Analytics** | `photos_reordered` |

### 3.5 Set Primary Photo

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `EditProfileScreen` → Star icon on photo |
| **State Provider** | `profileProvider` → `ProfileNotifier.setPrimaryPhoto()` |
| **Repository** | `ProfileRepository.setPrimaryPhoto()` |
| **Backend Endpoint** | RPC `set_primary_profile_photo` |
| **Input Model** | `photoId` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC validates ownership |
| **Error Mapping** | Not owner → "Could not set primary. Try again." |
| **Success State** | Primary badge moves, photo first in grid |
| **Analytics** | `primary_photo_changed` |

### 3.6 Delete Photo

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `EditProfileScreen` → Delete icon → Confirm dialog |
| **State Provider** | `profileProvider` → `ProfileNotifier.deletePhoto()` |
| **Repository** | `ProfileRepository.deletePhoto()` |
| **Backend Endpoint** | Storage DELETE → `profile_photos` DELETE |
| **Input Model** | `ProfilePhotoRecord` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | Storage folder own, `profile_photos` DELETE own |
| **Error Mapping** | Below minimum → "You need at least 3 photos." Storage/DB error → "Could not delete. Try again." |
| **Success State** | Photo removed from grid, remaining reorder |
| **Analytics** | `photo_deleted` |

---

## 4. Discovery

### 4.1 Load Discovery Profiles (Swipe Deck)

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `DiscoverScreen` → `SwipeDeck` |
| **State Provider** | `discoveryProvider` → `DiscoveryNotifier.loadProfiles()` |
| **Repository** | `DiscoveryRepository.loadDiscoveryProfiles()` |
| **Backend Endpoint** | RPC `get_nearby_profiles` |
| **Input Model** | `userId`, `maxDistanceKm`, `limit=20`, `offset`, `mode`, `preferredGenders`, `ageMin=18`, `ageMax=100` |
| **Output Model** | `List<UserProfile>` (with primary photo URL resolved via `get-photo-urls`) |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC executes with SECURITY DEFINER, returns only eligible profiles |
| **Error Mapping** | Empty list → "No profiles right now", RPC error → "Could not load. Check connection." |
| **Retry Policy** | Pull-to-refresh, auto-retry on tab focus |
| **Success State** | Deck populated, `swipedInSession` cleared |
| **Analytics** | `discovery_session_started(mode)`, `profile_viewed(profileId, source: 'deck')` |

### 4.2 Advanced Search

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `SearchScreen` → `FilterSheet` → Results |
| **State Provider** | `discoveryProvider` → `DiscoveryNotifier.search()` |
| **Repository** | `DiscoveryRepository.searchProfiles()` |
| **Backend Endpoint** | RPC `search_profiles` |
| **Input Model** | `SearchFilters` (all fields) → `toRpcParams(userId, limit, offset)` |
| **Output Model** | `SearchResults(profiles, reachedEnd)` |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC enforces all filters server-side |
| **Error Mapping** | `reachedEnd=false` with empty → "Search failed. Try again." |
| **Retry Policy** | Pull-to-refresh, "Search again" button |
| **Success State** | Results grid/deck, filter badge shows active count |
| **Analytics** | `search_executed(filters: Map)` |

### 4.3 Fetch Full Profile (Profile Viewer)

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ProfileViewerSheet` (from deck tap, likes, matches) |
| **State Provider** | `discoveryProvider` → `DiscoveryNotifier.fetchFullProfile()` |
| **Repository** | `DiscoveryRepository.fetchFullProfile()` |
| **Backend Endpoint** | `profiles` SELECT + `profile_photos` SELECT + `get_user_interests` RPC + `get_common_interests` RPC |
| **Input Model** | `userId` (target), `currentUserId` (viewer) |
| **Output Model** | `UserProfile` (full: all photos, prompts, interests, lifestyle, distance, common interests) |
| **Auth Required** | Yes |
| **RLS Requirement** | All queries respect visibility/blocking |
| **Error Mapping** | Null → "Could not load profile." |
| **Success State** | Sheet opens with full profile |
| **Analytics** | `profile_viewed(profileId, source: 'deck'|'likes'|'matches')` |

### 4.4 Record Photo Impression

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `DiscoverScreen` → `_recordSeenImpression()` |
| **State Provider** | `discoveryProvider` (internal) |
| **Repository** | `DiscoveryRepository.recordPhotoImpressions()` |
| **Backend Endpoint** | RPC `record_photo_impressions` |
| **Input Model** | `List<String> photoIds` (max 50, UUID format) |
| **Output Model** | `int` recorded count |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC deduplicates per viewer per day, validates UUIDs |
| **Error Mapping** | Silent fail (logged only) |
| **Trigger** | When top card renders (IntersectionObserver equivalent) |
| **Analytics** | `photo_impression_recorded(photoId)` |

### 4.5 Update Location

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `HomeScreen` init, `LocationPermissionScreen`, `LocationSettingsScreen` |
| **State Provider** | `discoveryProvider` → `DiscoveryNotifier.updateLocationIfNeeded()` |
| **Repository** | `DiscoveryRepository.updateLocation()` |
| **Backend Endpoint** | `profiles` UPDATE (approximate coords + city) + `user_location_buckets` UPSERT + RPC `compute_crossed_paths` |
| **Input Model** | `userId`, `lat`, `lon`, `city`, `locality`, `country` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | `profiles` UPDATE own, `user_location_buckets` UPSERT own |
| **Error Mapping** | Rethrown → "Could not update location. Check permissions." |
| **Trigger** | App foreground + permission granted, manual refresh |
| **Analytics** | `location_updated(city: String)` |

### 4.6 Fetch Crossed Paths

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `CrossedPathsScreen` (Explore tab) |
| **State Provider** | `discoveryProvider` → `DiscoveryNotifier.loadCrossedPaths()` |
| **Repository** | `DiscoveryRepository.fetchCrossedPaths()` |
| **Backend Endpoint** | `crossed_paths` SELECT |
| **Input Model** | `userId` |
| **Output Model** | `List<CrossedPath>` (with `userProfile` populated via separate fetch) |
| **Auth Required** | Yes |
| **RLS Requirement** | `crossed_paths` SELECT own rows |
| **Success State** | List displayed in Explore → Crossed Paths mode |
| **Analytics** | `crossed_paths_viewed` |

### 4.7 Save Discovery Preferences

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `FilterSheet` → Apply |
| **State Provider** | `discoveryProvider` → `DiscoveryNotifier.saveLocationPreferences()` |
| **Repository** | Direct `user_settings` UPSERT (in `WeekendNotifier`) |
| **Backend Endpoint** | `user_settings` UPSERT ON CONFLICT `user_id` |
| **Input Model** | `LocationPreferences` (radius, enabled flags, travel mode, preferred genders) |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | `user_settings` UPSERT own row |
| **Error Mapping** | "Filters could not be saved. Check connection." |
| **Success State** | Sheet closes, preferences applied to next deck load |
| **Analytics** | `discovery_filters_changed(filters: Map)` |

---

## 5. Likes & Matches

### 5.1 Record Like (Swipe Right)

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `SwipeDeck` → `onAction(SwipeDirection.right)` |
| **State Provider** | `matchesProvider` → `MatchesNotifier.swipeRight()` |
| **Repository** | `MatchRepository.recordLike()` |
| **Backend Endpoint** | RPC `record_like` |
| **Input Model** | `targetId`, `isStandOut`, `note` (optional, max 140 chars) |
| **Output Model** | `LikeOutcome` (matched | recorded | failed) |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC checks blocks, mutual like trigger creates match |
| **Error Mapping** | `failed` → Card restored to deck, "Could not send like. Try again." |
| **Optimistic** | Card removed immediately, restored on `failed` |
| **Success State** | If `matched` → `MatchCelebration` shown, `loadMatches()` triggered |
| **Analytics** | `swipe_action(direction: 'right', profileId)`, `match_created(matchId, initiation: 'me')` |

### 5.2 Record Super Like

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `SwipeDeck` → `onAction(SwipeDirection.superLike)` (long press) |
| **State Provider** | `matchesProvider` → `MatchesNotifier.swipeRight(isStandOut: true)` |
| **Repository** | `MatchRepository.recordLike(isStandOut: true)` |
| **Backend Endpoint** | RPC `record_like` with `p_is_stand_out=true` |
| **Input Model** | `targetId`, `isStandOut=true`, `note` |
| **Output Model** | `LikeOutcome` |
| **Auth Required** | Yes |
| **RLS Requirement** | Same as like, `is_stand_out` column set |
| **Success State** | Same as like, priority weight = 2 or 3 |
| **Analytics** | `swipe_action(direction: 'super', profileId)` |

### 5.3 Record Pass (Swipe Left)

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `SwipeDeck` → `onAction(SwipeDirection.left)` |
| **State Provider** | `matchesProvider` → `MatchesNotifier.swipeLeft()` |
| **Repository** | `MatchRepository.recordPass()` |
| **Backend Endpoint** | RPC `record_pass` |
| **Input Model** | `targetId` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC withdraws any existing like, inserts pass |
| **Error Mapping** | Failed → Card restored, "Could not pass. Try again." |
| **Optimistic** | Card removed immediately, restored on error |
| **Success State** | Card gone, next card shown |
| **Analytics** | `swipe_action(direction: 'left', profileId)` |

### 5.4 Load Matches

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ChatsScreen` (Matches tab), `HomeScreen` init |
| **State Provider** | `matchesProvider` → `MatchesNotifier.loadMatches()` |
| **Repository** | `MatchRepository.fetchMatches()` |
| **Backend Endpoint** | RPC `get_matches_for_user` |
| **Input Model** | `userId`, `limit=50`, `offset=0` |
| **Output Model** | `List<MatchItem>` (with profile, last message, unread count, initiation status, conversationId) |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC joins conversations, messages, profiles securely |
| **Error Mapping** | Empty → "No matches yet" (not error) |
| **Retry Policy** | Pull-to-refresh, auto on match creation |
| **Success State** | List displayed with initiation chips |
| **Analytics** | `matches_loaded(count: Int)` |

### 5.5 Load Received Likes

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `LikesScreen` |
| **State Provider** | `matchesProvider` → `MatchesNotifier.loadReceivedLikes()` |
| **Repository** | `MatchRepository.fetchReceivedLikes()` |
| **Backend Endpoint** | RPC `get_received_likes` |
| **Input Model** | `limit=50`, `offset=0` |
| **Output Model** | `List<ReceivedLike>` (profile, isStandOut, note, priorityWeight, likedAt) |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC excludes mutual likes (those are matches) |
| **Error Mapping** | Empty → "No likes yet" |
| **Realtime** | New likes appear on tab focus (polling) |
| **Success State** | List with priority badges, tap → ProfileViewer with Match/Pass |
| **Analytics** | `likes_loaded(count: Int)` |

### 5.6 Unmatch

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `MatchCard` long press → Unmatch, `ChatScreen` menu → Unmatch |
| **State Provider** | `matchesProvider` → `MatchesNotifier.unmatch()` |
| **Repository** | `MatchRepository.unmatchMatch()` |
| **Backend Endpoint** | RPC `unmatch_match` |
| **Input Model** | `matchId` |
| **Output Model** | `bool` success |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC validates ownership, cascades delete (conversation, messages, likes, passes) |
| **Error Mapping** | False → "Could not unmatch. Try again." |
| **Success State** | Match removed from list, chat removed, deck eligible for re-match |
| **Analytics** | `match_unmatched(matchId)` |

### 5.7 Extend Match Initiation Window

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ChatScreen` → "Extend +24h" button (when `awaiting_you` or `awaiting_them`) |
| **State Provider** | `matchesProvider` → `MatchesNotifier.extendMatch()` |
| **Repository** | `MatchRepository.extendMatch()` |
| **Backend Endpoint** | RPC `extend_match` |
| **Input Model** | `matchId` |
| **Output Model** | `int` new deadline (epoch ms) or 0 |
| **Auth Required** | Yes |
| **RLS Requirement** | RPC enforces: membership, no block, no started conversation, live window, one extension per participant |
| **Error Mapping** | 0 → "Could not extend. Already extended or window expired." |
| **Success State** | Deadline updated, "Window extended" toast |
| **Analytics** | `match_extended(matchId)` |

### 5.8 Rematch (Expired Window)

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ChatScreen` → "Rematch" button (when `expired`) |
| **State Provider** | `matchesProvider` → `MatchesNotifier.rematch()` |
| **Repository** | `MatchRepository.recordLike()` (re-like) |
| **Backend Endpoint** | RPC `record_like` (triggers `check_mutual_like` for rematch) |
| **Input Model** | `targetId` |
| **Output Model** | `LikeOutcome` |
| **Auth Required** | Yes |
| **RLS Requirement** | Server enforces 7-day cooldown per pair |
| **Success State** | If `matched` → "Rematched! Fresh 24h window." celebration |
| **Analytics** | `match_rematched(matchId)` |

---

## 6. Messaging

### 6.1 Load Messages

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ChatScreen` → `StreamBuilder` |
| **State Provider** | `chatProvider` → `ChatNotifier.loadMessages()` |
| **Repository** | `MessageRepository.loadMessages()` |
| **Backend Endpoint** | `conversations` SELECT by `match_id` → `messages` SELECT |
| **Input Model** | `matchId` |
| **Output Model** | `List<ChatMessage>` (with `translatedText`, `isTranslated`, `isRead`, `riskFlags`) |
| **Auth Required** | Yes |
| **RLS Requirement** | `conversations` SELECT via membership, `messages` SELECT via conversation |
| **Error Mapping** | Empty → "No messages yet" |
| **Success State** | List rendered, scroll to bottom |
| **Analytics** | `conversation_opened(matchId, messageCount: Int)` |

### 6.2 Send Message

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ChatScreen` → `ChatComposer` → Send |
| **State Provider** | `chatProvider` → `ChatNotifier.sendMessage()` |
| **Repository** | `MessageRepository.sendMessage()` |
| **Backend Endpoint** | `conversations` INSERT/SELECT → `messages` INSERT |
| **Input Model** | `matchId`, `text` |
| **Output Model** | `ChatMessage` (server-generated ID, timestamp) |
| **Auth Required** | Yes |
| **RLS Requirement** | `conversations` INSERT own membership, `messages` INSERT own sender_id |
| **Error Mapping** | Failed → Inline retry on bubble, "Message failed. Tap to retry." |
| **Optimistic** | None (waits for Realtime delivery) |
| **Realtime** | Message appears via subscription for both users |
| **Success State** | Message in list, scroll to bottom |
| **Analytics** | `message_sent(type: 'text', length: Int)` |

### 6.3 Realtime Message Subscription

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ChatScreen` → `StreamBuilder` |
| **State Provider** | `chatProvider` (internal stream) |
| **Repository** | `MessageRepository.subscribeToMessages()` |
| **Backend Endpoint** | Supabase Realtime: `conversations` stream → `messages` stream |
| **Input Model** | `matchId` |
| **Output Model** | `Stream<List<ChatMessage>>` |
| **Auth Required** | Yes |
| **RLS Requirement** | Realtime policies match SELECT policies |
| **Connection** | One per active chat, cleaned up on dispose |
| **Reconnect** | Auto with exponential backoff |
| **Success State** | New messages appear instantly, scroll if at bottom |
| **Analytics** | `realtime_message_received(matchId)` |

### 6.4 Translate Message

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ChatMessageBubble` → "Translate" (received, not translated) |
| **State Provider** | `chatProvider` → `ChatNotifier.translateMessage()` |
| **Repository** | `MessageRepository.translateMessage()` |
| **Backend Endpoint** | Edge Function `translate-message` |
| **Input Model** | `messageId` |
| **Output Model** | `void` (updates `messages` row with `translated_text`, `is_translated`) |
| **Auth Required** | Yes |
| **RLS Requirement** | Function verifies conversation membership |
| **Error Mapping** | Silent fail, "Translate" remains available |
| **Success State** | Bubble shows translated text, "Original" toggle |
| **Analytics** | `message_translated(messageId, fromLang, toLang)` |

### 6.5 Mark Messages as Read

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ChatScreen` → on message visible (scroll) |
| **State Provider** | `chatProvider` → `ChatNotifier.markAsRead()` |
| **Repository** | `MessageRepository.markMessagesAsRead()` |
| **Backend Endpoint** | `conversation_members` UPDATE `last_read_at` |
| **Input Model** | `matchId` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | UPDATE own membership row |
| **Success State** | Unread count clears, badge updates |
| **Analytics** | `messages_read(matchId, count: Int)` |

### 6.6 Send Voice Message

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ChatComposer` → Hold mic → Record → Release to send |
| **State Provider** | `chatProvider` → `ChatNotifier.sendVoiceMessage()` |
| **Repository** | `MessageRepository.sendVoiceMessage()` (new method) |
| **Backend Endpoint** | Storage `chat-media` bucket → `messages` INSERT with `voice_url`, `duration` |
| **Input Model** | `matchId`, `Uint8List audio`, `durationMs` |
| **Output Model** | `ChatMessage` with `voiceUrl`, `duration` |
| **Auth Required** | Yes |
| **RLS Requirement** | Storage folder own, `messages` INSERT own |
| **Error Mapping** | Failed → "Voice message failed. Try again." |
| **Success State** | Voice bubble with waveform, play/pause, transcription |
| **Analytics** | `message_sent(type: 'voice', duration: Int)` |

### 6.7 Send Photo Message

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ChatComposer` → Attach → Gallery/Camera |
| **State Provider** | `chatProvider` → `ChatNotifier.sendPhotoMessage()` |
| **Repository** | `MessageRepository.sendPhotoMessage()` (new method) |
| **Backend Endpoint** | Storage `chat-media` bucket → `messages` INSERT with `photo_url` |
| **Input Model** | `matchId`, `Uint8List image`, `caption?` |
| **Output Model** | `ChatMessage` with `photoUrl` |
| **Auth Required** | Yes |
| **RLS Requirement** | Storage folder own, `messages` INSERT own |
| **Success State** | Photo bubble with preview, tap → full screen |
| **Analytics** | `message_sent(type: 'photo')` |

---

## 7. Notifications

### 7.1 Load Notifications

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `NotificationsScreen` |
| **State Provider** | `notificationsProvider` → `NotificationsNotifier.loadNotifications()` |
| **Repository** | `NotificationRepository.fetchNotifications()` |
| **Backend Endpoint** | `notifications` SELECT |
| **Input Model** | `limit=50`, `offset=0` |
| **Output Model** | `List<AppNotification>` |
| **Auth Required** | Yes |
| **RLS Requirement** | `notifications` SELECT own |
| **Success State** | List with unread badges, tap → deep link |
| **Analytics** | `notifications_loaded(count: Int)` |

### 7.2 Mark Notification Read

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `NotificationTile` → tap |
| **State Provider** | `notificationsProvider` → `NotificationsNotifier.markAsRead()` |
| **Repository** | `NotificationRepository.markAsRead()` |
| **Backend Endpoint** | `notifications` UPDATE `is_read=true` |
| **Input Model** | `notificationId` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | UPDATE own |
| **Success State** | Badge clears, tile style updates |
| **Analytics** | `notification_read(notificationId, type: String)` |

### 7.3 Realtime Notification Subscription

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `main.dart` → `NotificationService.subscribeToNotifications()` |
| **State Provider** | `notificationsProvider` (internal stream) |
| **Repository** | `NotificationService` (Supabase Realtime) |
| **Backend Endpoint** | Supabase Realtime: `notifications` INSERT |
| **Input Model** | `userId` (from auth) |
| **Output Model** | `Stream<AppNotification>` |
| **Auth Required** | Yes |
| **RLS Requirement** | Realtime policy matches SELECT |
| **Deep Link** | Tap → `router.go(payload.route)` |
| **Success State** | Badge updates, notification appears in centre |
| **Analytics** | `notification_received(type: String)` |

---

## 8. Weekend Plans

### 8.1 Load Plans

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `PlansScreen`, `HomeScreen` init |
| **State Provider** | `plansProvider` → `PlansNotifier.loadPlans()` |
| **Repository** | `PlanRepository.fetchPlans()` |
| **Backend Endpoint** | `plans` SELECT with `plan_participants` join |
| **Input Model** | `userId` |
| **Output Model** | `List<WeekendPlan>` |
| **Auth Required** | Yes |
| **RLS Requirement** | Plans visible based on privacy settings |
| **Success State** | Grid/list displayed |
| **Analytics** | `plans_loaded(count: Int)` |

### 8.2 Create Plan

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `PlansScreen` → FAB → Create Plan |
| **State Provider** | `plansProvider` → `PlansNotifier.createPlan()` |
| **Repository** | `PlanRepository.createPlan()` |
| **Backend Endpoint** | `plans` INSERT + `plan_participants` INSERT |
| **Input Model** | `title`, `category`, `venue`, `time`, `description` |
| **Output Model** | `WeekendPlan` (server-generated ID) |
| **Auth Required** | Yes |
| **RLS Requirement** | INSERT own creator, participant |
| **Optimistic** | Temp plan shown immediately, replaced on success |
| **Error Mapping** | Failed → Temp removed, "Could not create plan." |
| **Success State** | Plan in list, creator auto-joined |
| **Analytics** | `plan_created(category: String)` |

### 8.3 Toggle Plan Join

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `PlanCard` → Join/Leave button |
| **State Provider** | `plansProvider` → `PlansNotifier.toggleJoin()` |
| **Repository** | `PlanRepository.togglePlanJoin()` |
| **Backend Endpoint** | `plan_participants` INSERT/DELETE |
| **Input Model** | `planId` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | INSERT/DELETE own participation |
| **Optimistic** | Button toggles immediately, sync on success |
| **Error Mapping** | Failed → Revert, "Could not update. Try again." |
| **Success State** | Participant count updated, button state synced |
| **Analytics** | `plan_joined(planId)` / `plan_left(planId)` |

---

## 9. Safety & Privacy

### 9.1 Block User

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ProfileViewerSheet` → Block, `ChatScreen` menu → Block, `SafetyCenterScreen` |
| **State Provider** | `profileProvider` / `matchesProvider` → `blockUser()` |
| **Repository** | `SafetyRepository.blockUser()` |
| **Backend Endpoint** | `blocks` INSERT |
| **Input Model** | `blockedUserId` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | `blocks` INSERT own blocker_id |
| **Immediate Effect** | Blocked user removed from deck, matches, likes, cannot message |
| **Error Mapping** | Failed → "Could not block. Try again." |
| **Success State** | User gone from all surfaces, added to blocked list |
| **Analytics** | `user_blocked(targetId: String)` |

### 9.2 Unblock User

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `BlockedUsersScreen` → Unblock |
| **State Provider** | `profileProvider` → `unblockUser()` |
| **Repository** | `SafetyRepository.unblockUser()` |
| **Backend Endpoint** | `blocks` DELETE |
| **Input Model** | `blockedUserId` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | DELETE own block |
| **Success State** | User removed from block list, eligible for discovery again |
| **Analytics** | `user_unblocked(targetId: String)` |

### 9.3 Report User

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `ProfileViewerSheet` → Report, `ChatScreen` menu → Report |
| **State Provider** | `matchesProvider` / `profileProvider` → `reportUser()` |
| **Repository** | `SafetyRepository.reportUser()` |
| **Backend Endpoint** | `reports` INSERT + `blocks` INSERT (auto-block) |
| **Input Model** | `reportedUserId`, `reason` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | `reports` INSERT own, `blocks` INSERT own |
| **Error Mapping** | Failed → "Could not submit report. Try again." |
| **Success State** | Report submitted, user blocked, "Report submitted" toast |
| **Analytics** | `user_reported(targetId: String, reason: String)` |

### 9.4 Load Blocked Users

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `BlockedUsersScreen` (Settings → Privacy) |
| **State Provider** | `profileProvider` → `loadBlockedUsers()` |
| **Repository** | `SafetyRepository.fetchBlockedUserIds()` |
| **Backend Endpoint** | `blocks` SELECT |
| **Input Model** | `userId` |
| **Output Model** | `List<String>` (blocked user IDs) |
| **Auth Required** | Yes |
| **RLS Requirement** | SELECT own blocks |
| **Success State** | List displayed with unblock action |
| **Analytics** | `blocked_users_loaded(count: Int)` |

---

## 10. Settings & Preferences

### 10.1 Notification Preferences

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `NotificationSettingsScreen` |
| **State Provider** | `notificationsProvider` → `NotificationsNotifier.updatePreferences()` |
| **Repository** | Direct `user_settings` UPSERT (notification columns) |
| **Backend Endpoint** | `user_settings` UPSERT ON CONFLICT `user_id` |
| **Input Model** | Push types (likes, matches, messages, plans), email digest, sound, vibration |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | UPSERT own row |
| **Success State** | Toggles persist, immediate effect |
| **Analytics** | `notification_preferences_changed` |

### 10.2 Discovery Preferences (see 4.7)

### 10.3 Privacy Settings

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `PrivacyModesSheet` (Settings → Privacy) |
| **State Provider** | `profileProvider` → `ProfileNotifier.updatePrivacy()` |
| **Repository** | Direct `user_settings` UPSERT (privacy columns) |
| **Backend Endpoint** | `user_settings` UPSERT ON CONFLICT `user_id` |
| **Input Model** | `show_distance`, `show_online_now`, `profile_visibility`, `show_me_in_search` |
| **Output Model** | `void` |
| **Auth Required** | Yes |
| **RLS Requirement** | UPSERT own row |
| **Success State** | Toggles persist, affects discovery visibility immediately |
| **Analytics** | `privacy_settings_changed` |

### 10.4 Theme Preference

| Aspect | Specification |
|--------|---------------|
| **Frontend Component** | `SettingsScreen` → Appearance |
| **State Provider** | `themeModeProvider` → `ThemeModeNotifier.setThemeMode()` |
| **Repository** | `SharedPreferences` (local only) |
| **Backend Endpoint** | None (client-side only) |
| **Input Model** | `ThemeMode` (light/dark/system) |
| **Output Model** | `ThemeMode` |
| **Auth Required** | No |
| **Success State** | App theme updates instantly |
| **Analytics** | `theme_changed(mode: String)` |

---

## 11. Admin Dashboard Integration (Monitoring)

### 11.1 Frontend Metrics Collection

| Metric | Collection Method | Backend Destination |
|--------|-------------------|---------------------|
| App launch time | `Performance.timing` → Analytics event | Admin evidence collector |
| Frame timing (jank) | `flutter_driver` / `PerformanceOverlay` | Admin dashboard |
| Image load latency | `ImageProvider.resolve` timing | Admin dashboard |
| Swipe latency | GestureDetector timing | Admin dashboard |
| Message send latency | Send → Realtime receipt timing | Admin dashboard |
| Crash reports | Firebase Crashlytics | Admin dashboard |
| ANR reports | Firebase Performance | Admin dashboard |
| Network errors | Dio/HTTP client interceptors | Admin dashboard |
| Auth failures | AuthProvider error states | Admin dashboard |
| RLS violations | Supabase logs (server-side) | Admin dashboard |
| API latency (p50/p95/p99) | Supabase client timing | Admin dashboard |

### 11.2 Evidence Collector Integration

The admin dashboard's `collect-evidence.mjs` script should be extended to collect:

```javascript
// Frontend evidence to collect:
- Flutter test results (unit, widget, integration)
- flutter analyze output
- Android build artifacts (AAB, APK, signing cert SHA-256)
- Device test results (Firebase Test Lab)
- Performance benchmarks (launch, swipe, message, image)
- Accessibility audit results
- Bundle size analysis
- Dependency audit (flutter pub outdated, OWASP)
```

---

## 12. Error Code Reference

### 12.1 Client-Side Error Codes

| Code | Meaning | User Message |
|------|---------|--------------|
| `AUTH_UNAUTHENTICATED` | No valid session | "Please sign in to continue." |
| `AUTH_SESSION_EXPIRED` | Token expired | "Session expired. Please sign in again." |
| `AUTH_MFA_REQUIRED` | Step-up needed | "Two-factor verification required." |
| `AUTH_MFA_LOCKED` | Too many attempts | "Too many attempts. Try again in 5 minutes." |
| `NETWORK_OFFLINE` | No connectivity | "You're offline. Changes will sync when reconnected." |
| `NETWORK_TIMEOUT` | Request timeout | "Request timed out. Check your connection." |
| `SERVER_ERROR` | 5xx from backend | "Something went wrong. Please try again." |
| `VALIDATION_ERROR` | Input invalid | Field-specific message |
| `PERMISSION_DENIED` | RLS/Storage denied | "Permission denied. Sign out and back in." |
| `NOT_FOUND` | Resource missing | "Could not find that item." |
| `CONFLICT` | Duplicate/race | "That action conflicts. Please try again." |
| `RATE_LIMITED` | Too many requests | "Too many requests. Please wait." |
| `PHOTO_MODERATION_PENDING` | Photo not approved | "Photo is being reviewed." |
| `PHOTO_REJECTED` | Photo failed moderation | "Photo doesn't meet guidelines." |
| `BELOW_MINIMUM_PHOTOS` | Delete would violate min | "You need at least 3 photos." |
| `UNDERAGE` | DOB < 18 | "Weekend is for adults 18 and over." |
| `SOCIAL_MEDIA_DETECTED` | Bio contains handles | "Please remove social media handles from your bio." |

### 12.2 Server-Side Error Codes (Supabase/Postgres)

| Code | Table/Function | Meaning |
|------|----------------|---------|
| `23505` | `user_settings` | Unique violation (user_id) - handle with ON CONFLICT |
| `23503` | `profile_photos` | FK violation (profiles) - profile not ready |
| `23514` | `profiles` | CHECK constraint (gender, intent, lifestyle) |
| `42501` | Any | RLS policy violation |
| `P0001` | RPC | Custom `RAISE EXCEPTION` from functions |

---

## 13. Contract Testing

### 13.1 Repository Contract Tests

Each repository must have contract tests verifying:

```dart
// Example: DiscoveryRepository contract
test('loadDiscoveryProfiles returns UserProfile with required fields', () async {
  final result = await repo.loadDiscoveryProfiles(userId: 'test-user');
  
  expect(result, isNotEmpty);
  for (final profile in result) {
    expect(profile.id, isNotEmpty);
    expect(profile.name, isNotEmpty);
    expect(profile.age, greaterThanOrEqualTo(18));
    expect(profile.photos, isNotEmpty); // At least primary
    expect(profile.distanceDisplay, isNotEmpty);
    expect(profile.primaryPhotoId, isNotEmpty); // For impressions
  }
});

test('searchProfiles respects all filters', () async {
  final filters = SearchFilters(
    ageMin: 25, ageMax: 35,
    genders: ['Woman'],
    interests: ['Hiking'],
  );
  final results = await repo.searchProfiles(filters, userId: 'test-user');
  
  for (final profile in results.profiles) {
    expect(profile.age, greaterThanOrEqualTo(25));
    expect(profile.age, lessThanOrEqualTo(35));
    expect(profile.gender, 'Woman');
    expect(profile.interests, contains('Hiking'));
  }
});
```

### 13.2 Integration Test Scenarios

| Scenario | Test File | Backend Dependency |
|----------|-----------|-------------------|
| Full signup → profile → discovery → match → chat | `staging_auth_integration_test.dart` | Staging Supabase |
| Photo upload → moderation → display | `staging_profile_integration_test.dart` | Staging Supabase |
| Like → match → message → realtime | `staging_likes_matches_integration_test.dart` | Staging Supabase |
| Message → translate → risk flags | `staging_messaging_realtime_integration_test.dart` | Staging Supabase |
| Block → sync across features | `staging_safety_integration_test.dart` | Staging Supabase |
| RLS negative (access other user data) | `staging_rls_negative_integration_test.dart` | Staging Supabase |
| Account deletion → data cleanup | `staging_account_deletion_integration_test.dart` | Staging Supabase |

---

**Document Version**: 1.0
**Status**: Contract Complete - Ready for Implementation
**Next**: Begin Phase 3 - Foundation Build