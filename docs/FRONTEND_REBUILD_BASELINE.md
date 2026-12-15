# Weekend Frontend Rebuild — Phase 0 Baseline

**Date:** 2026-12-08  
**Original Commit SHA:** `fd68896` (docs(certification): add final production GO certification)  
**Current Branch:** `feature/weekend-complete-frontend-replacement`  
**Backup Branch:** `backup/pre-weekend-frontend-replacement` (exists, at same commit)

---

## Environment

| Item | Value |
|------|-------|
| Flutter | 3.41.9 (stable) |
| Dart | 3.11.5 |
| Platform | Windows (PowerShell) |
| Repository | `E:\Projects\Weekend` |

---

## Dependency Versions (from pubspec.yaml)

| Package | Version | Notes |
|---------|---------|-------|
| flutter | sdk | |
| supabase_flutter | ^2.15.0 | **2.17.2 resolved** |
| flutter_riverpod | ^2.6.1 | **2.6.1 resolved** |
| go_router | ^14.8.1 | **14.8.1 resolved** |
| cached_network_image | ^3.4.1 | **3.4.1 resolved** |
| cupertino_icons | ^1.0.8 | **1.0.9 resolved** |
| image_picker | ^1.1.2 | |
| image | ^4.5.4 | |
| path_provider | ^2.1.5 | |
| video_player | ^2.9.2 | |
| geolocator | ^13.0.2 | **13.0.4 resolved** |
| permission_handler | ^11.4.0 | **11.4.0 resolved** |
| geocoding | ^3.0.0 | |
| shared_preferences | ^2.3.3 | |
| flutter_secure_storage | ^9.2.3 | |
| timeago | ^3.7.0 | |
| url_launcher | ^6.3.1 | |
| share_plus | ^10.1.3 | |
| credential_manager | ^5.1.0 | |
| flutter_local_notifications | ^18.0.1 | |
| record | ^6.1.1 | |
| audioplayers | ^6.2.0 | |
| firebase_core | ^3.10.0 | **3.15.2 resolved** |
| firebase_messaging | ^15.1.1 | **15.2.10 resolved** |
| local_auth | ^3.0.2 | |
| crypto | ^3.0.7 | |
| mobile_scanner | ^7.4.1 | |
| qr_flutter | ^4.1.0 | |

**Dev Dependencies:**
- flutter_test (sdk)
- flutter_lints ^5.0.0
- mocktail ^1.0.4
- video_player_platform_interface ^6.9.0
- flutter_launcher_icons ^0.14.4

---

## Existing Test Results (Baseline)

**Flutter Analyze:** ✅ **PASS** — No issues found (19.4s)

**Flutter Test:** ✅ **447 tests run** (411 passed, 36 skipped, 0 failed)
- Test suites: 45 test files
- Duration: ~2 minutes

**Key Test Categories:**
- AdCard rendering and interactions
- AdService timer logic and event recording
- Android channel state
- App lock lifecycle
- App router stability
- Biometric error mapping
- ChatScreen rendering and message sending
- Database contract verification
- Date ideas generation
- Discovery preferences
- Discovery repository data mapping
- Discover deck widget rendering and swipe actions
- Feature models (SearchFilters, UserProfile, etc.)
- Filter logic
- Gender preference handling
- Geohash encode/decode correctness
- Glass design system components
- Home navigation
- Image optimizer (resizing, aspect ratio, EXIF, formats, budgets)
- Interactions contract
- Intro video player
- Likes screen
- Live wiring (integration)
- Location service utilities
- MFA attempt limiter
- Notification preferences and service
- Passkey service
- Production data
- Profile save recovery
- Profile schema constants
- Profile viewer screen
- Search filters
- Signup wizard
- Theme mode controller/widget
- VPN blocked screen
- VPN route guard
- VPN security provider
- Weekend design system
- Widget test (basic)
- Weekend empty/error/loading states

**Integration Tests (test/integration/):**
- Staging account deletion
- Staging auth
- Staging discovery
- Staging likes/matches
- Staging messaging/realtime
- Staging profile
- Staging RLS negative
- Staging safety

---

## Build Results (Baseline)

| Artifact | Status | Notes |
|----------|--------|-------|
| Debug APK | ✅ Built | Recent logs exist (build_apk_log*.txt) |
| Release APK | ✅ Built | v2.9.0.apk (131MB), v2.8.2-release.apk (130MB) |
| Release AAB | ✅ Built | build_aab_log.txt exists |
| Flutter analyze | ✅ Pass | No issues |
| Flutter test | ✅ Pass | 411 passed, 36 skipped |

---

## Current Backend Integration Status

**Supabase Configuration:**
- Project: Production (configured via `SUPABASE_URL` and `SUPABASE_ANON_KEY` dart-defines)
- Auth: Email/password, Passkeys (WebAuthn), Anonymous, MFA (TOTP)
- Database: PostgreSQL + PostGIS + 38 migrations applied
- Edge Functions: `serve-ad`, `date-ideas`, `get-photo-urls`, account-deletion, etc.
- Realtime: Enabled for messages, notifications, matches
- Storage: `profile-photos` bucket with signed URLs via Edge Function

**Key RPCs Used by Frontend:**
- `get_nearby_profiles` — Discovery with distance, filters
- `search_profiles` — Advanced search
- `record_photo_impressions` — Analytics
- `get_surge_state` — Swipe Surge
- `compute_crossed_paths` — Crossed paths
- `get_referral_stats` — Referral data
- `detect_social_media_in_text` — Bio policy pre-check
- `ensure_interest` — Interest get-or-create
- `check_mutual_like` — Match creation (trigger)
- `record_like` / `record_pass` — Interactions
- `get_matches_for_user` — Match list with initiation status
- `send_message` / `get_conversation_messages` — Chat
- `get_received_likes` — Inbound likes

**RLS Status:** ✅ All tables have RLS policies; negative tests exist in integration suite.

---

## Current Admin Dashboard Status

**Location:** `admin/` (separate Next.js application)

**Tech Stack:**
- Next.js 15 (App Router)
- TypeScript
- Tailwind CSS
- Playwright for E2E tests
- Supabase Admin Client (service-role key, server-only)

**Features Implemented:**
- Authentication (email/password + MFA)
- Role-based access (Owner, Admin, Viewer)
- Release readiness dashboard
- Build history
- Test results explorer
- Security center
- Backend health monitoring
- Google Play compliance
- Performance metrics
- Issues & remediation tracking
- Release management
- Audit reports
- Administrator settings

**Status:** ✅ Separate, secure, functional. Must remain separate per project protection rules.

---

## Existing Frontend Features (Inventory)

### Authentication & Onboarding
- ✅ Splash screen with session restoration
- ✅ Onboarding screen (video carousel)
- ✅ Auth screen (email/password sign-in)
- ✅ Signup wizard (multi-step: name, birthday, gender, intent, photos, location, interests)
- ✅ Forgot/Reset password
- ✅ Email confirmation flow
- ✅ MFA challenge (TOTP) and enrollment
- ✅ Security setup (passkey, biometric)
- ✅ Passkey registration and sign-in (Android Credential Manager)
- ✅ Anonymous sign-in

### Home & Navigation
- ✅ 5-tab bottom navigation: Discover, Explore, Likes, Chats, Profile
- ✅ GoRouter with auth guards, VPN guard, profile completion guard
- ✅ Nested routes (Profile → Viewer, Chat/:matchId)
- ✅ Deep-linkable conversation screen

### Discovery
- ✅ SwipeDeck with gesture + button actions (Pass, Like, Super Like)
- ✅ Discovery modes: For You, Nearby, Around Me, City, Global, Travel, Crossed Paths, Interests, Plans
- ✅ Filter sheet (radius slider, persisted to `user_settings`)
- ✅ Profile detail sheet (photos, bio, interests, prompts, lifestyle, trust)
- ✅ Loading skeletons, empty states, error handling
- ✅ AdService timer (120s interval, AdConfigurable)
- ✅ Swipe Surge banner (server-driven)

### Likes
- ✅ Received likes screen (from `get_received_likes` RPC)
- ✅ Stand-out / Priority like indicators
- ✅ Note/compliment display

### Matches & Chats
- ✅ Matches list with unread badges
- ✅ Initiation window status chips (awaiting_you, awaiting_them, expired)
- ✅ Chat screen with message bubbles, composer
- ✅ Realtime message subscription
- ✅ Message risk flags (scam signals)
- ✅ Conversation list with last message preview

### Profile
- ✅ Profile screen (edit, photos, prompts, interests, settings)
- ✅ Edit profile screen (name, bio, occupation, education, location, lifestyle, availability)
- ✅ Photo upload/reorder/delete (with ImageOptimizer: resize, compress, EXIF strip)
- ✅ Profile viewer (full-screen photo gallery, prompts, interests)
- ✅ Verification dialog
- ✅ Visibility/privacy dialogs
- ✅ Opening moves (conversation starters)

### Weekend Plans
- ✅ Plans screen (discover, create, join/leave)
- ✅ Plan details with participants
- ✅ Optimistic UI with rollback on failure

### Notifications
- ✅ Notification centre screen (from `notifications` table)
- ✅ Unread count badge on Chats tab
- ✅ Push notification tap handling (deep links)
- ✅ Notification preferences screen
- ✅ FCM token registration

### Settings & Safety
- ✅ Notification settings
- ✅ Permissions screen
- ✅ Privacy modes dialog
- ✅ Safety center screen
- ✅ Block/Report user (with server persistence)
- ✅ Account deletion (via Edge Function, requires password)
- ✅ VPN security gate (blocks protected content when VPN detected)
- ✅ Biometric app lock

### QR & Social
- ✅ QR invite generation/scanning
- ✅ Referral stats and sharing
- ✅ Open source credits screen

### Design System (Existing)
- ✅ `WeekendTokens` — spacing, radius, swipe thresholds, glass alphas
- ✅ `WeekendCard`, `WeekendGlass`, `WeekendGlassCard`, `WeekendGlassPanel`
- ✅ `WeekendGlassButton` (primary/secondary, loading, icon)
- ✅ `WeekendGlassNavigationBar` (frosted bottom nav plate)
- ✅ `WeekendGlassDialog` / `showWeekendGlassDialog`
- ✅ `WeekendGlassBottomSheet` / `showWeekendGlassSheet`
- ✅ `WeekendGlassTextField`
- ✅ `WeekendGlassChip` (selectable filter chip)
- ✅ `WeekendLogo` (brand mark with glow)
- ✅ `WeekendGlassIconButton` (48dp touch target)
- ✅ `WeekendAtmosphere` (gradient backdrop with glows)
- ✅ `ProfileBadge`, `InterestChip`, `WeekendFilterChip`, `LoadingSkeleton`
- ✅ `SwipeDeck`, `SwipeProfile`, `ProfileBadge`, `ActionButton`, `SwipeLabel`

### Theme (Existing)
- ✅ Light & Dark `ThemeData` via `AppTheme`
- ✅ Complete ColorScheme (brand, surface, status, semantic)
- ✅ Typography scale (display → label)
- ✅ Spacing scale (xxs → huge)
- ✅ Radius scale (xs → pill)
- ✅ Motion tokens (quick, standard, gentle + curve)
- ✅ Full Material3 component theme overrides

---

## Known Issues / Technical Debt (Baseline)

| Area | Issue |
|------|-------|
| `discover_deck_test.dart` | Fixed missing `.dart` import; was causing 115 analyze errors |
| `image_optimizer_test.dart` | 36 tests skipped (platform-specific image codec unavailable in test env) |
| `WeekendProvider` | Monolithic state notifier (1125 lines) — should be split per Phase 5 |
| `HomeScreen` | Uses `IndexedStack` with embedded screens — correct pattern but `MatchesScreen`/`ProfileTabScreen` defined inline |
| Design system | Components in `lib/widgets/weekend_design_system.dart` — should be split to `lib/core/theme/` per Phase 2 |
| Provider architecture | Single `weekendProvider` for most features — Phase 5 requires split providers |
| Test coverage | Good unit/widget coverage; integration tests require staging backend |

---

## Files to Preserve (Backend/Shared)

Per project protection rules, the following must NOT be deleted or fundamentally changed:

| Category | Files/Directories |
|----------|-------------------|
| Supabase Config | `lib/config/supabase_config.dart`, `.env`, `.env.example` |
| Auth Integration | `lib/repositories/auth_repository.dart`, `lib/providers/auth_provider.dart` |
| Database Models | `lib/models/*.dart` (core models used by backend) |
| Repositories | All `lib/repositories/*.dart` (data layer) |
| Services | `lib/services/*.dart` (business logic: location, notifications, images, etc.) |
| Migrations | `supabase/migrations/*.sql` (38 files) |
| Edge Functions | `supabase/functions/*` |
| Admin Dashboard | `admin/` (entire directory) |
| Android Config | `android/`, `android/app/src/main/AndroidManifest.xml` (applicationId: `com.zypherlabs.weekend`) |
| iOS Config | `ios/` |
| Build Scripts | `scripts/`, `tool/` |
| CI/CD | `.github/workflows/` |
| Tests | `test/` (baseline tests must continue to pass) |

---

## Phase 0 Completion Checklist

- [x] Inspect complete repository structure
- [x] Inspect `pubspec.yaml` and all Flutter dependencies
- [x] Inspect existing navigation and state-management architecture
- [x] Inspect Supabase configuration and integration
- [x] Inspect existing models, repositories, services and providers
- [x] Inspect the `admin/` application separately
- [x] Inspect existing tests, CI workflows and build configuration
- [x] Identify existing frontend features that must be preserved
- [x] Identify unfinished or broken features (discover_deck_test.dart import fixed)
- [x] Identify dependencies that are no longer required (none found)
- [x] Create backup branch (`backup/pre-weekend-frontend-replacement` — already exists)
- [x] Create feature branch (`feature/weekend-complete-frontend-replacement` — current)
- [x] Record original commit SHA (`fd68896`)
- [x] Record Flutter and Dart versions
- [x] Record dependency versions
- [x] Record existing test results
- [x] Record existing build results
- [x] Record current backend integration status
- [x] Record current admin dashboard status
- [x] Create `docs/FRONTEND_REBUILD_BASELINE.md` (this document)

---

**Phase 0 Complete.** Ready to proceed to Phase 1 — Product and Backend Contract Audit.