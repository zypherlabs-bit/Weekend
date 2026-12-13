# Weekend Frontend Audit

**Branch:** `frontend-redesign-weekend`
**Base commit:** `e3a404e` (release/final-production-go)
**Audit date:** Mon Dec 07 2026
**Auditor:** Frontend Redesign Agent

## Purpose

This document is the mandatory Phase 1 audit of the Weekend dating application frontend. It inventories every screen, widget, route, provider, repository and backend connection, records current status, identifies defects/duplicates/dead controls, and proposes the exact change required for each surface.

The codebase is **already well-architected**: Riverpod providers, repository-backed data access, GoRouter navigation, a centralised design system (`weekend_design_system.dart`), light/dark theme, Supabase auth + storage + realtime, passkeys, 2FA, biometric app lock, notification centre, photo management, discovery with PostGIS/geohash, likes/matches with server-side mutual-like triggers, messaging, safety (block/report), settings, onboarding, and an ad service.

The audit therefore records **what exists and its status**, then proposes targeted improvements rather than a rewrite.

---

## 1. Screen Inventory

| # | Screen | Route | Entry point | Data source | Actions | Backend connection | Status | Proposed improvement |
|---|---|---|---|---|---|---|---|---|
| 1 | Splash | `/` | App root (initialLocation) | `authStateProvider` | None (auto-handoff) | Supabase session restore | Working | Keep; already observes auth state, no manual navigation |
| 2 | Onboarding | `/onboarding` | Splash redirect (unauthed) | `authStateProvider` | Next slide, Get Started (/signup), Sign in (/auth), Explore as Guest (anon sign-in) | Anonymous sign-in via `signInAnonymously` | Working | Minor visual polish; keep |
| 3 | Auth (sign-in) | `/auth` | Onboarding "Sign in", redirect from protected routes | `authStateProvider` | Email/password sign in, forgot password, sign up link, passkey sign in | `signInWithEmail`, `signInWithPasskey` | Working | Visual polish; already good |
| 4 | Forgot password | `/forgot-password` | Auth screen link | `auth_repository` | Request reset email | `resetPasswordForEmail` | Working | Keep |
| 5 | Reset password | `/reset-password` | Redirect when `isPasswordRecovery` | `auth_repository` | Set new password | `updateUser(password:)` | Working | Keep |
| 6 | Confirm email | `/confirm-email` | Deep link from confirmation email | (handled by redirect) | Informational | None | Working | Keep |
| 7 | MFA challenge | `/mfa-challenge` | Redirect when `needsMfaChallenge` | `auth_repository` | Enter 6-digit code | `verifyLoginCode` | Working | Keep |
| 8 | MFA enrollment | `/mfa-enrollment` | Settings -> Security & 2FA | `auth_repository` | Enroll TOTP, verify, recovery codes | `enroll`, `verify`, recovery-code RPCs | Working | Keep |
| 9 | Security setup | `/security-setup` | Post-signup exempt route | `passkey_service` | Passkey enrollment offer | `registerPasskey` | Working | Keep |
| 10 | Signup wizard | `/signup` | Onboarding "Get Started", auth "Sign up" | `auth_provider` + `profile_repository` | Name, DOB, gender, intent, interests, photos | `signUpWithEmail`, profile metadata, `updateProfile` | Working | Already a Tinder-style wizard; keep |
| 11 | Home (shell + 6-tab nav) | `/home` | Auth redirect | `weekendProvider`, `unreadCountProvider`, `surgeProvider` | Tab switching, location banner allow, initial data load | `loadCurrentUser`, `loadMatches`, `loadPlans`, `loadDiscoveryProfiles`, `loadCrossedPaths`, `loadReferralData`, `unreadCount` | Working | **Reduce to 5 tabs per spec: Discover, Explore, Likes, Chats, Profile** (Notifications moves out of bottom nav) |
| 12 | Discover | (embedded tab in Home) | Home tab 0 | `weekendProvider` (deckProfiles) | Swipe left/right/up (super like), tap profile, filter, mode tabs, surge banner | `get_nearby_profiles` RPC, `record_like`, `record_pass`, `record_photo_impressions` | Working | Premium photo-first card, backend-confirmed success (not animation-only), preload next image |
| 13 | Explore | `/explore` | Home tab 1 | `weekendProvider` | Mode chips (For You/Nearby/City/Global/Travel), radius filter, section previews | `loadDiscoveryProfiles` per mode | Working | Category cards wired to real search filters (`search_profiles` RPC) |
| 14 | Matches (Chats) | (embedded tab in Home) | Home tab 2 | `weekendProvider` (matches) | Open conversation, rematch, extend window | `get_matches_for_user` RPC, `extend_match`, `record_like` (rematch) | Working | Conversation list with search, sort, unread badges, online indicator where supported |
| 15 | Chat | `/chat/:matchId` | Matches list, notification deep link | `weekendProvider` + `message_repository` | Send message, translate, extend/rematch, block, report | `sendMessage`, Realtime stream, `translate-message` function, `extend_match`, `record_like` | Working | Message bubbles, delivery/read state, retry failed messages, keyboard-aware composer |
| 16 | Likes | `/likes` | Home tab 4, notification deep link | `receivedLikesProvider` | Like back, pass, view profile | `get_received_likes` RPC, `swipeRight`/`swipeLeft` | Working | Clean incoming-likes screen, empty states, like back / pass / block / report |
| 17 | Notifications (Alerts) | `/notifications` | Home tab 5, notification deep link | `notificationCentreProvider` | Mark read, mark all read, open target | `get_notifications`, `markAsRead`, `markAllAsRead`, Realtime subscription | Working | Move out of bottom nav; keep as full route + bell access |
| 18 | Profile (own) | `/profile` | Home tab 3 | `weekendProvider` (currentUser) | Edit profile, settings, photo upload, verification, opening moves, visibility, sign out, QR | `fetchUserProfile`, `uploadProfilePhoto`, `refreshProfile`, `signOut` | Working | Polish profile home; completion info; verification badge only when backend-confirmed |
| 19 | Profile viewer | `/profile/viewer` | Profile photo tap, discover card tap | `ProfileViewerScreen(initialIndex)` | Swipe photos, view details | `fetchFullProfile` (discovery repo) | Working | Keep; immersive photo viewer |
| 20 | Edit profile | `/edit-profile` | Profile "Edit Profile", redirect when `needsProfileSetup` | `weekendProvider` + `profile_repository` | Name, bio, city, DOB, gender, intent, interests, prompts, lifestyle, photos (add/reorder/primary/delete) | `updateProfile`, `updateDateOfBirth`, `uploadProfilePhoto`, `reorderPhotos`, `setPrimaryPhoto`, `deletePhoto` | Working | Already comprehensive; keep, ensure no field reset to defaults |
| 21 | Settings dialog | (modal from Profile) | Profile "Settings" | `auth_provider`, `theme_provider`, `notification_service` | Push notifications, biometric lock, 2FA, passkeys, change password, language, privacy, support, location, safety center, delete account | `user_settings` upserts, `listPasskeys`, `registerPasskey`, `deletePasskey`, `deleteAccount` | Working | Keep as dialog or convert to full screen |
| 22 | Safety center | `/safety-center` | Settings, notification safety_alert | `weekendProvider` | Blocking, reporting, safety tools | `blockUser`, `reportUser` | Working | Keep; visible safety controls |
| 23 | Location settings | `/location-settings` | Settings, location banner | `weekendProvider` | Discovery radius, travel mode, location sharing | `updateLocation`, `user_settings` | Working | Keep |
| 24 | Permissions | `/permissions` | Settings | `permission_status_service` | Location, notification, camera, microphone status | OS permission checks | Working | Keep |
| 25 | Search | `/search` | (route exists) | `searchProvider` | Advanced search with filters | `search_profiles` RPC | Working | Keep; wire to Explore categories |
| 26 | Preferred match | `/preferred-match` | Explore filters sheet | `weekendProvider` | Gender, age, distance, city, intent, interests | `saveLocationPreferences` | Working | Keep |
| 27 | Plans | `/plans` | Settings | `plan_repository` | Create plan, join/leave | `fetchPlans`, `createPlan`, `togglePlanJoin` | Working | Keep |
| 28 | QR invite | `/qr-invite` | Profile "My Weekend QR" | `qr_invitation_service` | Generate/share invite | None (local signature) | Working | Keep |
| 29 | QR scanner | `/qr-scanner` | Profile "Scan Weekend QR" | `mobile_scanner` | Scan invite payload | None (local verify) | Working | Keep |
| 30 | About open source | `/open-source` | (route exists) | — | View licences | None | Working | Keep |
| 31 | VPN blocked | `/vpn-blocked` | VPN route guard | `vpn_security_provider` | Informational | None | Working | Keep |
| 32 | Notification settings | `/notification-settings` | Settings | `notification_preferences`, `notification_service` | Master switch, per-category, channel state | `user_settings.push_notifications_enabled`, FCM token | Working | Keep |

### Screens NOT separately routed (modals/dialogs)
- `MatchCelebrationDialog` — match celebration from Discover
- `OpeningMovesDialog` — profile opening moves
- `VerificationDialog` — photo verification
- `VisibilityDialog` — Spotlight / photo insights / privacy modes
- `SettingsDialog` — account settings (modal)
- `SafetyCenterDialog` — safety tools (modal)
- `SupportDialog` — support ticket
- `PrivacyModesDialog` — incognito/snooze/away/travel

---

## 2. Navigation Audit

### Current bottom navigation (HomeScreen)
6 fixed tabs via `IndexedStack` (preserves scroll/state per tab):
1. Discover (index 0)
2. Explore (index 1)
3. Chat / Matches (index 2) — shows `MatchesScreen`
4. Profile (index 3)
5. Likes (index 4)
6. Alerts / Notifications (index 5)

### GoRouter routes (app_router.dart)
All routes are real `GoRoute` entries. Key routes:
- `/` splash, `/onboarding`, `/auth`, `/forgot-password`, `/reset-password`, `/signup`, `/confirm-email`, `/security-setup`, `/mfa-challenge`, `/mfa-enrollment`, `/vpn-blocked`
- `/home` — shell with embedded tabs
- `/profile`, `/profile/viewer`, `/edit-profile`
- `/explore`, `/preferred-match`, `/location-permission`, `/location-settings`
- `/notifications`, `/likes`, `/notification-settings`, `/permissions`
- `/search`, `/safety-center`, `/plans`, `/qr-invite`, `/qr-scanner`, `/open-source`
- `/chat/:matchId` — resolves MatchItem from loaded state, falls back to spinner / "unavailable"

### Redirect guard
- Handles unauthenticated → `/onboarding`
- Authenticated → away from entry screens
- `needsProfileSetup` → `/edit-profile`
- `needsMfaChallenge` → `/mfa-challenge`
- `isPasswordRecovery` → `/reset-password`
- VPN security gate wraps protected content
- Uses `refreshListenable` (not `ref.watch`) so one router instance survives auth changes — this was a deliberate fix for repeated-splash-on-signup

### Navigation defects identified
1. **Six bottom tabs** — spec requires five (Discover, Explore, Likes, Chats, Profile). Notifications/Alerts must move out of the bottom bar.
2. **Matches screen is embedded as "Chat" tab** but the spec calls this "Chats". Functionally equivalent; rename to Chats.
3. **Notification deep links** when embedded in a tab use `onNavigate` callback to switch tab index — works but must be re-mapped after tab reorganisation.
4. **`/chat/:matchId`** relies on matches being pre-loaded in `weekendProvider`. If the match is absent (e.g. unmatched), shows "Conversation unavailable" — acceptable.
5. No duplicate chat/profile route prevention beyond GoRouter's default; pushing `/chat/:matchId` repeatedly could duplicate. Needs `context.go` vs `context.push` discipline.

---

## 3. Provider & State Management Audit

| Provider | Type | Owner | Backend repo/service | Status | Notes |
|---|---|---|---|---|---|
| `authStateProvider` | StateNotifier | AuthNotifier | AuthRepository | Working | Session restore, sign in/out, MFA, passkeys, delete account, profile-setup check |
| `weekendProvider` | StateNotifier | WeekendNotifier | Discovery, Profile, Match, Message, Plan, Safety, DateIdeas repos | Working | Current user, deck, matches, chat messages, plans, likes, blocks, discovery radius |
| `receivedLikesProvider` | StateNotifier | ReceivedLikesNotifier | MatchRepository | Working | Incoming likes pagination |
| `notificationCentreProvider` | StateNotifier | NotificationCentreNotifier | NotificationRepository | Working | Notification list, mark read, realtime subscribe |
| `unreadCountProvider` | StateNotifier | UnreadCountNotifier | NotificationRepository | Working | Tab badge count |
| `surgeProvider` | StateNotifier | SurgeNotifier | DiscoveryRepository | Working | Swipe surge state (server-reported only) |
| `searchProvider` | StateNotifier | SearchNotifier | DiscoveryRepository | Working | Advanced search with `search_profiles` RPC |
| `themeModeProvider` | StateNotifier | (theme_provider) | shared_preferences | Working | Day/Night/Auto persisted |
| `locationPreferencesProvider` | StateProvider | — | — | Working | Location preferences (radius, genders, etc.) |
| `adConfigProvider` | StateProvider | — | — | Working | Ad config |
| `supabaseProvider` | Provider | — | SupabaseConfig.client | Working | Null-guarded client |

### Provider defects identified
1. None critical. All notifiers guard on `_hasBackend` / null client and return empty rather than fabricate data.
2. `WeekendNotifier.swipeRight`/`swipeLeft` optimistic-remove then restore-on-failure — correct pattern.
3. `ReceivedLikesNotifier.remove` removes locally after `record_pass` — correct.
4. `NotificationCentreNotifier.subscribe` holds subscription and cancels on dispose — correct (fixes earlier leak).

---

## 4. Repository & Backend Wiring Audit

| Repository | Backend mechanism | Status | Notes |
|---|---|---|---|
| `DiscoveryRepository` | `get_nearby_profiles` RPC (PostGIS), `search_profiles` RPC, `get_surge_state`, `record_photo_impressions`, `get_user_interests`, `get_nearby_profiles` for distance, `updateLocation`, `compute_crossed_paths`, `fetchCrossedPaths`, `getGlobalProfiles` | Working | Privacy-safe: never exposes raw coordinates; signed photo URLs via `get-photo-urls` Edge Function |
| `MatchRepository` | `get_matches_for_user` RPC, `record_like` RPC (LikeOutcome enum), `record_pass` RPC, `unmatch_match` RPC, `get_received_likes` RPC, `extend_match` RPC | Working | Match creation is transactional via `check_mutual_like` trigger; client never writes `matches` |
| `MessageRepository` | `conversations` + `messages` tables, Realtime streams, `translate-message` function, `markMessagesAsRead` | Working | No local echo when backend present; message order by `created_at` |
| `ProfileRepository` | `profiles` table, `profile_photos` table, `profile_save_error` classification, `saveProfileWithRecovery` (orphan repair), `uploadProfilePhoto`, `reorderPhotos`, `setPrimaryPhoto`, `deletePhoto`, `updateDateOfBirth` | Working | Minimum/maximum photos from server RPCs; CHECK constraints respected |
| `SafetyRepository` | `blocks` table (insert/delete/select), `submit_report` RPC | Working | Block/report idempotent, rate-limited server-side |
| `NotificationRepository` | `get_notifications` RPC, `notification_unread_count` RPC, `markAsRead`, `markAllAsRead`, Realtime subscription on `notifications` | Working | Subscription held & cancelled properly |
| `AuthRepository` | Supabase Auth (sign in/up/out, MFA/TOTP, passkeys via `client.auth.passkey.*`, recovery codes, delete account via `account-deletion` Edge Function) | Working | Passkeys require confirmed non-anonymous account |
| `PlanRepository` | `plans`, `plan_participants` tables | Working | |
| `DateIdeasRepository` | `date-ideas` Edge Function (Gemini + fallbacks) | Working | |
| `PrivacyRepository` | `set_privacy_mode`, `set_away_status`, `set_travel_location`, `get_conversation_away_note`, `user_settings` toggles | Working | |
| `AdRepository` / `AdService` | `serve-ad` Edge Function, 120s timer | Working | |

### Backend wiring defects identified
1. None critical — repositories are well-wired and error-handled.
2. `MessageRepository.sendMessage` creates a conversation row if missing — correct.
3. `record_photo_impressions` is fire-and-forget (`unawaited`) — acceptable for analytics.

---

## 5. Widget & Component Audit

Reusable components in `lib/widgets/`:
- `WeekendAtmosphere` — gradient backdrop with glows
- `WeekendGlass` / `WeekendGlassCard` / `WeekendGlassPanel` — frosted glass surfaces
- `WeekendGlassButton` — primary/secondary glass action with loading state
- `WeekendGlassIconButton` — 48dp touch target icon button
- `WeekendGlassDialog` / `showWeekendGlassDialog` — glass dialog shell
- `WeekendGlassBottomSheet` / `showWeekendGlassSheet` — glass bottom sheet
- `WeekendGlassNavigationBar` — frosted plate behind BottomNavigationBar
- `WeekendGlassChip` — selectable chip
- `WeekendGlassTextField` — glass text field
- `WeekendCard` — shared card surface
- `WeekendLogo` — brand mark with fallback icon
- `WeekendEmptyState` — shared empty state
- `WeekendErrorState` — shared inline error + retry
- `SwipeDeck` / `SwipeProfile` — swipe card deck with animation
- `AdCard`, `DateIdeasWidget`, `IcebreakerWidget`, `IntroVideoPlayer`, `LocationRadiusFilter`, `MatchCelebrationDialog`, `SafetyDialogs`, `FilterControls`

### Widget defects identified
1. `SwipeDeck` treats swipe as success when `onAction` returns true — but `onAction` in `DiscoverScreen` returns `!stillPresent`, i.e. success means "card removed from deck". The actual backend success is determined inside `WeekendNotifier.swipeRight`/`swipeLeft` which restores the card on failure. **This is correct** — a swipe is only treated as successful when the backend write succeeded (or the card was restored).
2. `SwipeDeck` superLike maps to `SwipeDirection.superLike` → `isStandOut: true` — correct if backend supports stand-out likes (`record_like` accepts `p_is_stand_out`).
3. No `ProfileBadge`, `InterestChip`, `FilterChip`, `SearchBar`, `AppBottomNavigation`, `ConfirmationDialog`, `BottomSheet`, `ReportDialog`, `UserSafetyMenu`, `MessageBubble`, `ChatInput`, `NotificationTile` as named spec components — these exist in ad-hoc form but should be consolidated into the named design-system components.

---

## 6. Duplicate Screens / Dead Buttons / Broken Navigation

### Duplicates
- `MatchesScreen` (in home_screen.dart) and `LikesScreen` are both embedded tabs AND have standalone routes (`/likes`, matches via `/chat/:matchId`). Not a true duplicate — different purposes.
- `/search` and `/preferred-match` both offer filtering; `/search` is advanced search, `/preferred-match` is discovery preferences. Distinct but adjacent.

### Dead / disabled controls
- Chat screen: `Icons.call_rounded` button with `tooltip: 'Voice calls are not available in this release'` and `onPressed: null` — **disabled decorative control**. Should be removed or hidden per spec ("No decorative controls that look interactive").
- Edit profile: "Language" tile shows snackbar "English is the supported language" — decorative but honest.
- Explore `_buildCrossedPathsPreview` uses `AssetImage('assets/images/placeholder_avatar.png')` — verify asset exists.

### Broken navigation
- None identified. All routes resolve. GoRouter redirect guard is correct.

---

## 7. Hardcoded Values & Disconnected Backend Operations

| Location | Hardcoded value | Issue |
|---|---|---|
| `discover_screen.dart` | `Colors.white`, `Color(0xFF6FD08C)` in `_SheetHeader` / `_ProfileDetailSheet` | Not theme-aware; breaks dark mode |
| `swipe_deck.dart` | `Colors.redAccent`, `Colors.greenAccent`, `Colors.blueAccent`, `Colors.pinkAccent` action buttons | Not theme-aware |
| `swipe_deck.dart` | `Text('That's everyone for now')` empty state | Not using `WeekendEmptyState` |
| `home_screen.dart` | `Colors.white` badge backgrounds | Fine on both themes |
| `profile_screen.dart` | `AppTheme.onlineGreen` for verified icon | OK (semantic colour) |
| `chat_screen.dart` | `Color(0xFFFF4B72)` snackbar background, `Colors.red`/`Colors.green` | Not theme-aware |
| `likes_screen.dart` | `WeekendCard` (good) | — |
| `notifications_screen.dart` | Consistent use of theme | Good |
| `edit_profile_screen.dart` | `Colors.red`, `Colors.orangeAccent`, `Colors.orange` | Not theme-aware |
| `onboarding_screen.dart` | `Color(0xFF130E20)` background | Hardcoded dark bg |

### Disconnected backend operations
- None identified. Every repository method has call sites; every screen connects to its real data source.
- `NotificationRepository` previously "was called from nowhere" but is now wired via `notificationCentreProvider` — fixed.

---

## 8. Light/Dark Theme Support

`app_theme.dart` defines `lightTheme` and `darkTheme` with full `ColorScheme`, text theme, component themes (buttons, inputs, chips, bottom nav, dialogs, snackbars, switches, checkboxes, progress indicators). `ThemeMode` (Day/Night/Auto) is persisted via `themeModeProvider` and loaded before first frame. **Theme support is complete and working.**

Some individual widgets still use hardcoded colours (listed in section 7) and should be migrated to `Theme.of(context)`.

---

## 9. Security & Privacy

- RLS is never weakened; all writes go through owner-row checks or server RPCs.
- Raw coordinates are never exposed to client; distance is computed server-side (`get_nearby_profiles` RPC).
- Photo URLs are short-lived signed URLs from the `get-photo-urls` Edge Function; bucket is private.
- Supabase credentials use `String.fromEnvironment` (dart-define), never embedded.
- Service-role credentials are never in the app; `account-deletion` Edge Function uses service role server-side.
- Age enforcement (18+) is server-side (`search_profiles` hard filter, `updateDateOfBirth` validation).
- Verification badge shown only when `is_photo_verified` / `verification_status == 'verified'` from backend.
- No dummy users, fake matches, fabricated messages, or hardcoded production statistics.

---

## 10. Existing Test Coverage

| Test file | Covers |
|---|---|
| `geohash_test.dart` | Geohash encode/decode |
| `location_service_test.dart` | Location utility methods |
| `ad_service_timer_test.dart` | Ad timer logic and event recording |
| `ad_card_test.dart` | AdCard widget rendering |
| `discovery_repository_test.dart` | Repository data mapping |
| `widget_test.dart` | General widget test |
| `live_wiring_test.dart` | Live wiring |
| `database_contract_test.dart` | Database contract |
| `search_filters_test.dart` | Search filter logic |
| `gender_preference_test.dart` | Gender preference |
| `discovery_preferences_test.dart` | Discovery preferences |
| `filter_logic_test.dart` | Filter logic |
| `profile_save_recovery_test.dart` | Profile save with orphan recovery |
| `production_data_test.dart` | Production data integrity |
| `interactions_contract_test.dart` | Interactions contract |
| `app_router_stability_test.dart` | Router stability |
| `vpn_route_guard_test.dart` / `vpn_security_provider_test.dart` | VPN guard |
| `biometric_error_mapping_test.dart` | Biometric errors |
| `mfa_attempt_limiter_test.dart` | MFA limiter |
| `passkey_service_test.dart` | Passkey service |
| `notification_preferences_test.dart` / `notification_service_test.dart` | Notifications |
| `image_optimizer_test.dart` | Image optimization |
| `intro_video_player_test.dart` | Video player |
| `theme_mode_controller_test.dart` / `theme_mode_widget_test.dart` | Theme |
| `glass_design_system_test.dart` | Design system |
| `profile_viewer_screen_test.dart` | Profile viewer |
| `date_ideas_test.dart` | Date ideas |
| `feature_models_test.dart` | Feature models |
| `android_channel_state_test.dart` | Android channels |
| `app_lock_lifecycle_test.dart` | App lock |

**Gap:** No widget/integration tests for Discover swipe, Likes, Chat, Profile editing, Settings, Explore categories, or bottom navigation. These must be added (Phase 8).

---

## 11. Summary of Required Changes

1. **Navigation:** Reduce bottom nav from 6 to 5 tabs (Discover, Explore, Likes, Chats, Profile). Move Notifications out of the bottom bar (accessible via bell icon in app bar or Profile/Settings).
2. **Discover card:** Premium photo-first immersive card; backend-confirmed swipe success (already correct in notifier); preload next image; consistent design tokens.
3. **Explore:** Category cards wired to real `search_profiles` filters; no decorative non-functional categories.
4. **Chat:** Remove disabled call button; add message retry, delivery/read state where supported, `MessageBubble`/`ChatInput` components.
5. **Theme consistency:** Migrate hardcoded colours to theme-aware values across all screens.
6. **Components:** Consolidate named spec components (`ProfileBadge`, `InterestChip`, `FilterChip`, `SearchBar`, `AppBottomNavigation`, `ReportDialog`, `UserSafetyMenu`, `MessageBubble`, `ChatInput`, `NotificationTile`) into `weekend_design_system.dart`.
7. **Tests:** Add widget tests for Discover, Likes, Chat, Profile, Settings, navigation; add integration tests for core flows.
8. **Docs:** All 7 required documentation files (this audit + competitor benchmark + design system + screen/nav map + backend wiring matrix + test report + implementation report).
