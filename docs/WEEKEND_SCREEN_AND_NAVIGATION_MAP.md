# Weekend Screen & Navigation Map

**Status:** Phase 3 — Navigation
**Branch:** `frontend-redesign-weekend`
**Date:** Mon Dec 07 2026

## 1. Primary navigation (5 tabs)

Per the redesign spec, the bottom navigation contains exactly five destinations:

| Tab | Route | Screen widget | Backend data source | Selection state |
|---|---|---|---|---|
| Discover | `/home` (tab 0) | `DiscoverScreen` | `weekendProvider.deckProfiles` | Filled icon + primary colour |
| Explore | `/home` (tab 1) | `ExploreScreen` | `weekendProvider.deckProfiles` / `searchProvider` | Filled icon + primary colour |
| Likes | `/likes` | `LikesScreen` | `receivedLikesProvider` | Filled icon + primary colour |
| Chats | `/home` (tab 2) | `MatchesScreen` + `/chat/:matchId` | `weekendProvider.matches` | Filled icon + primary colour + unread badge |
| Profile | `/home` (tab 3) | `ProfileScreen` | `weekendProvider.currentUser` | Filled icon + primary colour |

**Notifications / Alerts** (formerly tab 5) is **removed from the bottom bar**. It remains a real route (`/notifications`) reachable via:
- a bell icon in the top app bar of screens that support it,
- Profile → Settings,
- notification tap deep links (`/notifications`).

## 2. Full route map

| Route | Screen | Entry point | Auth required | Backend connection | Notes |
|---|---|---|---|---|---|
| `/` | `SplashScreen` | App root | No (observes session) | `authStateProvider` session restore | Auto-hands off to onboarding or home |
| `/onboarding` | `OnboardingScreen` | Splash redirect (unauthed) | No | Anonymous sign-in | 3 video slides, Get Started → `/signup` |
| `/auth` | `AuthScreen` | Onboarding "Sign in" | No | `signInWithEmail`, `signInWithPasskey` | Email/password or passkey |
| `/forgot-password` | `ForgotPasswordScreen` | Auth link | No | `resetPasswordForEmail` | Password reset email |
| `/reset-password` | `ResetPasswordScreen` | Redirect when `isPasswordRecovery` | Yes (recovery session) | `updateUser(password:)` | Set new password |
| `/confirm-email` | `ConfirmEmailScreen` | Email confirmation deep link | No | None | Informational |
| `/signup` | `SignupWizardScreen` | Onboarding "Get Started" | No | `signUpWithEmail` + profile metadata | Name, DOB, gender, intent, interests, photos |
| `/security-setup` | `SecuritySetupScreen` | Post-signup exempt | Yes | `registerPasskey` | Passkey offer |
| `/mfa-challenge` | `MfaChallengeScreen` | Redirect when `needsMfaChallenge` | Yes | `verifyLoginCode` | 6-digit TOTP |
| `/mfa-enrollment` | `MfaEnrollmentScreen` | Settings → Security & 2FA | Yes | `enrollTotp`, recovery codes | 2FA enrollment |
| `/vpn-blocked` | `VpnBlockedScreen` | VPN route guard | Yes | `vpnSecurityProvider` | Security blocker |
| `/home` | `HomeScreen` | Auth redirect | Yes | `weekendProvider` initial load | 5-tab shell; `IndexedStack` preserves state |
| `/profile` | `ProfileScreen` | Home tab 3 | Yes | `fetchUserProfile`, `refreshProfile` | Own profile: photos, bio, edit, settings, sign out |
| `/profile/viewer` | `ProfileViewerScreen` | Photo tap (index query) | Yes | `fetchFullProfile` | Immersive photo viewer + details |
| `/edit-profile` | `EditProfileScreen` | Profile "Edit"; redirect when `needsProfileSetup` | Yes | `updateProfile`, `uploadProfilePhoto`, `reorderPhotos`, `setPrimaryPhoto`, `deletePhoto`, `updateDateOfBirth` | Full profile editor |
| `/explore` | `ExploreScreen` | Home tab 1 | Yes | `loadDiscoveryProfiles` per mode | Mode chips, radius filter, category cards |
| `/preferred-match` | `PreferredMatchScreen` | Explore filters | Yes | `saveLocationPreferences` | Gender, age, distance, city, intent |
| `/location-permission` | `LocationPermissionScreen` | Location flow | Yes | `LocationService` | Explain why location required |
| `/location-settings` | `LocationSettingsScreen` | Settings / banner | Yes | `updateLocation`, `user_settings` | Discovery radius, travel mode |
| `/search` | `SearchScreen` | Explore categories | Yes | `search_profiles` RPC | Advanced search with filters |
| `/notifications` | `NotificationCentreScreen` | Bell icon, Settings, deep link | Yes | `get_notifications`, `markAsRead`, Realtime | Notification centre |
| `/likes` | `LikesScreen` | Home tab 2 | Yes | `get_received_likes` RPC | Incoming likes; like back / pass |
| `/notification-settings` | `NotificationSettingsScreen` | Settings | Yes | `user_settings.push_notifications_enabled`, FCM | Push preferences |
| `/permissions` | `PermissionsScreen` | Settings | Yes | OS permission checks | Location, camera, microphone status |
| `/search` | `SearchScreen` | (advanced search) | Yes | `search_profiles` RPC | Advanced search |
| `/safety-center` | `SafetyCenterScreen` | Settings | Yes | `blockUser`, `reportUser` | Safety tools |
| `/plans` | `PlansScreen` | Settings | Yes | `fetchPlans`, `createPlan`, `togglePlanJoin` | Weekend Plans |
| `/qr-invite` | `QRInviteScreen` | Profile "My Weekend QR" | Yes | Local signature | Generate invite |
| `/qr-scanner` | `QRScannerScreen` | Profile "Scan Weekend QR" | Yes | Local verify | Scan invite |
| `/open-source` | `AboutOpenSourceScreen` | (route exists) | No | None | Licences |
| `/chat/:matchId` | `MatchConversationScreen` → `ChatScreen` | Matches list, notification deep link | Yes | `sendMessage`, Realtime, `extend_match`, `translate-message` | Conversation |

## 3. Navigation rules

| Rule | Implementation |
|---|---|
| Every destination opens the correct screen | All routes are real `GoRoute` entries in `app_router.dart` |
| Selected navigation item visually identifiable | Filled icon + primary colour; unselected uses `onSurfaceVariant` |
| Preserve navigation stack | `IndexedStack` in `HomeScreen` preserves scroll + loaded state per tab |
| Switching tabs does not reload the app | Tabs are embedded widgets, not pushed routes; `_currentIndex` only changes |
| Preserve scroll positions | `IndexedStack` keeps each tab's subtree alive (`wantKeepAlive: true` on `DiscoverScreen`) |
| Prevent duplicate navigation events | Tab switches use `setState(_currentIndex = index)` (no router call); detail pushes use `context.push`; notification taps use `context.go`/`context.push` via the single router |
| Handle unauthenticated access | Redirect guard sends unauthenticated users to `/onboarding` |
| Handle expired sessions | `authStateProvider` listens to Supabase auth state changes; signed-out → unauthenticated state → redirect |
| Deep links to profiles, matches, chats | `/chat/:matchId` resolves MatchItem from loaded state; `/profile/viewer` takes `index` query |
| Android back navigation | `Navigator.pop` / `context.pop()` on detail screens; GoRouter handles route stack |
| Avoid duplicate chat/profile routes | `context.go` for tab/navigation replacement; `context.push` only for drill-in detail |

## 4. Tab → screen mapping after redesign

| Old index | Old label | New index | New label | Change |
|---|---|---|---|---|
| 0 | Discover | 0 | Discover | Unchanged |
| 1 | Explore | 1 | Explore | Unchanged |
| 2 | Chat | 2 | Chats | Renamed; `MatchesScreen` content |
| 3 | Profile | 3 | Profile | Unchanged |
| 4 | Likes | — | — | Moved to standalone route `/likes` (still reachable) — wait, spec wants Likes as a tab |

**Correction:** The spec wants 5 tabs: Discover, Explore, Likes, Chats, Profile. So:
- index 0: Discover
- index 1: Explore
- index 2: **Likes** (`/likes` embedded)
- index 3: **Chats** (`MatchesScreen` — renamed from "Chat")
- index 4: Profile

Notifications (old index 5) moves out of the bottom bar entirely.

### Navigation stack per tab (IndexedStack)
Each tab preserves its own `Navigator`-free embedded state. When the user taps a match from Chats, `context.push('/chat/$matchId')` opens the conversation overlay; popping returns to the Chats tab at its saved scroll position.

## 5. Interaction points that change navigation

| Control | Current behaviour | New behaviour |
|---|---|---|
| Bottom tab tap (0–5) | `setState(_currentIndex = index)` | Same, but indices remapped to 5 tabs (Notifications removed) |
| Notification bell | (new) | Opens `/notifications` route or switches to a notifications surface |
| Match tap in Chats | `context.push('/chat/$matchId')` | Unchanged |
| Like notification tap | `onNavigate('new_like')` → tab index 4 | Re-mapped to Likes tab (new index 2) |
| Message notification tap | `onNavigate('new_message')` → tab index 2 | Re-mapped to Chats tab (new index 3) |
| Match notification tap | `onNavigate('new_match')` → tab index 0 (home) | Unchanged (home → Chats via match list) |
| Profile → Settings | `SettingsDialog` modal | Unchanged |
| Settings → Notifications | `context.push('/notification-settings')` | Unchanged |

## 6. Screen → provider → repository → backend matrix (summary)

| Screen | Provider | Repository | Backend operation |
|---|---|---|---|
| Discover | `weekendProvider` | `DiscoveryRepository`, `MatchRepository` | `get_nearby_profiles`, `record_like`, `record_pass`, `record_photo_impressions` |
| Explore | `weekendProvider`, `searchProvider` | `DiscoveryRepository` | `loadDiscoveryProfiles`, `search_profiles` |
| Likes | `receivedLikesProvider` | `MatchRepository` | `get_received_likes`, `swipeRight`/`swipeLeft` |
| Chats (Matches) | `weekendProvider` | `MatchRepository` | `get_matches_for_user`, `extend_match`, `unmatch_match` |
| Chat | `weekendProvider`, `MessageRepository` | `MessageRepository` | `sendMessage`, Realtime stream, `markMessagesAsRead`, `translate-message` |
| Profile | `weekendProvider` | `ProfileRepository`, `DiscoveryRepository` | `fetchUserProfile`, `fetchProfilePhotos`, `signOut` |
| Edit profile | `weekendProvider` | `ProfileRepository` | `updateProfile`, `uploadProfilePhoto`, `reorderPhotos`, `setPrimaryPhoto`, `deletePhoto`, `updateDateOfBirth` |
| Notifications | `notificationCentreProvider`, `unreadCountProvider` | `NotificationRepository` | `get_notifications`, `markAsRead`, `markAllAsRead`, Realtime |
| Settings | `authProvider`, `themeProvider` | `AuthRepository` | `listPasskeys`, `registerPasskey`, `deletePasskey`, `deleteAccount`, `user_settings` upserts |
