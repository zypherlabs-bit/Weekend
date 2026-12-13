# Weekend Frontend Repository Discovery Report

**Date**: 2026-12-08
**Branch**: feature/weekend-complete-frontend-replacement
**Base Commit**: fd68896c892ede3ebf796168265591035de40af0
**Backup Branch**: backup/pre-weekend-frontend-replacement

---

## 1. Repository Structure Overview

```
E:\Projects\Weekend\
├── android/                 # Android native project (Gradle, signing config)
├── ios/                     # iOS project (not primary target)
├── lib/                     # Flutter application (MAIN FRONTEND)
│   ├── config/              # Supabase configuration
│   ├── core/                # Core utilities
│   ├── features/            # Feature modules (15 features)
│   ├── models/              # Data models (1566 lines)
│   ├── providers/           # Riverpod state management
│   ├── repositories/        # Data layer (11 repositories)
│   ├── routing/             # GoRouter navigation
│   ├── services/            # Business logic services
│   ├── theme/               # AppTheme, design tokens
│   ├── widgets/             # Reusable UI components
│   ├── main.dart            # App entry point
│   └── firebase_options.dart
├── admin/                   # Next.js Admin Dashboard (Weekend Release Control Center)
│   ├── src/app/             # App Router pages
│   ├── src/components/      # React components
│   ├── src/lib/             # Dashboard logic, evidence, readiness
│   └── package.json
├── supabase/                # Backend (PostgreSQL + Edge Functions)
│   ├── migrations/          # 38 migrations (001-038)
│   ├── functions/           # 9 Edge Functions
│   └── test/                # RLS & security tests
├── test/                    # Flutter tests (40+ test files)
│   └── integration/         # Staging integration tests
├── docs/                    # Documentation (20+ markdown files)
├── pubspec.yaml             # Flutter dependencies
├── analysis_options.yaml    # Dart lint rules
└── .env                     # Local Supabase credentials
```

---

## 2. Flutter Frontend Architecture (lib/)

### 2.1 Core Files

| File | Lines | Purpose |
|------|-------|---------|
| `main.dart` | 159 | App initialization, Supabase, providers, routing |
| `routing/app_router.dart` | 419 | GoRouter with 35+ routes, auth/VPN guards |
| `pubspec.yaml` | 112 | Dependencies (Flutter 3.41.9, Riverpod 2.6.1, Supabase 2.15+) |

### 2.2 Feature Modules (lib/features/)

| Feature | Files | Key Screens | Status |
|---------|-------|-------------|--------|
| **auth** | 8 | AuthScreen, SignupWizard, MFA, Biometric | Working |
| **chat** | 3 | ChatScreen, MatchConversationScreen | Working |
| **discovery** | 6 | DiscoverScreen, ExploreScreen, SwipeDeck | Working |
| **home** | 2 | HomeScreen (5-tab bottom nav) | Working |
| **likes** | 1 | LikesScreen (inbound likes) | Working |
| **notifications** | 1 | NotificationsScreen | Working |
| **onboarding** | 2 | OnboardingScreen | Working |
| **plans** | 2 | PlansScreen | Working |
| **profile** | 6 | ProfileScreen, EditProfile, Viewer | Working |
| **qr** | 3 | QRInvite, QRScanner, OpenSource | Working |
| **safety** | 2 | SafetyCenter, SafetyDialogs | Working |
| **security** | 2 | VPNBlocked, VPNGate | Working |
| **settings** | 5 | NotificationSettings, Permissions, Privacy | Working |

### 2.3 Data Layer

#### Models (`lib/models/models.dart` - 1566 lines)
- `UserProfile` - Complete profile with photos, interests, prompts, lifestyle
- `SearchFilters` / `SearchResults` - Advanced discovery filtering
- `MatchItem` - Matches with conversation, initiation window, unread count
- `ReceivedLike` - Inbound likes with priority weight, notes
- `AppNotification` - Notification centre entries
- `ChatMessage` - Messages with translation, risk flags
- `WeekendPlan` - Social plans/events
- `DiscoveryMode` - 9 modes (forYou, nearby, global, travel, crossedPaths, etc.)
- `WeekendAuthState` - Comprehensive auth state
- `Advertisement`, `AdConfig`, `AdState` - Ad system
- `CrossedPath`, `LocationPreferences` - Geospatial features
- `QRInvitation` - Referral QR codes
- `SurgeState`, `SpotlightStatus`, `EntitlementEntry` - Server-backed features
- `SupportTicket`, `OpeningMove`, `PhotoInsights` - New features

#### Repositories (11 repositories)

| Repository | Key Methods | Backend RPCs |
|------------|-------------|--------------|
| `AuthRepository` | signUp, signIn, MFA, passkeys, deleteAccount | account-deletion, passkey-* |
| `DiscoveryRepository` | loadDiscoveryProfiles, searchProfiles, fetchFullProfile, updateLocation | get_nearby_profiles, search_profiles, get_surge_state, record_photo_impressions |
| `MatchRepository` | fetchMatches, recordLike, recordPass, fetchReceivedLikes, unmatchMatch | record_like, record_pass, get_received_likes, unmatch_match, extend_match |
| `MessageRepository` | loadMessages, sendMessage, subscribeToMessages, markMessagesAsRead | translate-message |
| `ProfileRepository` | fetchUserProfile, updateProfile, uploadProfilePhoto, fetchProfilePhotoRecords | set_profile_photo_order, set_primary_profile_photo, minimum_profile_photos |
| `PlanRepository` | fetchPlans, createPlan, togglePlanJoin | plans RPCs |
| `SafetyRepository` | blockUser, reportUser, fetchBlockedUserIds | blocks, reports |
| `AdRepository` | fetchAds, recordAdEvent | serve-ad Edge Function |
| `NotificationRepository` | fetchNotifications, markAsRead | notifications table |
| `DateIdeasRepository` | fetchDateIdeas | date-ideas Edge Function |
| `ReferralRepository` | fetchReferralData | get_referral_stats |

#### Services (15 services)
- `LocationService` - Geolocator, geohash, privacy-safe coordinates
- `AdService` - 120s timer, impression tracking
- `NotificationService` - FCM, local notifications, realtime
- `PhotoUrlService` - Signed URL resolution
- `PasskeyService` - Android Credential Manager
- `BiometricAuthService` - Local auth
- `AppLockService` - App lock on background
- `ImageOptimizer` - Photo compression
- `QRInvitationService` - QR code generation/validation
- `VoiceIntroService` - Voice recording/playback
- `VPNSecurityService` - VPN detection

### 2.4 State Management (Riverpod)

| Provider | Type | Purpose |
|----------|------|---------|
| `authStateProvider` | StateNotifier | Auth lifecycle, MFA, sessions |
| `weekendProvider` | StateNotifier | Main app state (deck, matches, profile, plans) |
| `themeModeProvider` | StateNotifier | Light/Dark/System theme |
| `surgeProvider` | StateNotifier | Swipe Surge state |
| `vpnSecurityProvider` | StateNotifier | VPN detection gate |
| `interactionsProvider` | StateNotifier | Like/pass optimistics |
| `searchProvider` | StateNotifier | Advanced search filters |
| `unreadCountProvider` | StateNotifier | Chat badge count |

### 2.5 Design System (`lib/widgets/weekend_design_system.dart` - 946 lines)

Components:
- `WeekendCard`, `WeekendGlass`, `WeekendGlassCard`, `WeekendGlassPanel`
- `WeekendGlassButton`, `WeekendGlassNavigationBar`
- `WeekendGlassDialog`, `WeekendGlassBottomSheet`
- `WeekendGlassTextField`, `WeekendGlassChip`
- `WeekendLogo`, `WeekendGlassIconButton`
- `WeekendAtmosphere` (gradient backdrop with glows)
- Tokens: `WeekendTokens`, `WeekendSpacing`, `WeekendRadius`, `WeekendMotion`

Theme: `AppTheme` (light/dark ColorScheme, Material3, custom typography)

### 2.6 Navigation (GoRouter - 35 routes)

Key routes:
- `/` → Splash → `/onboarding` or `/home`
- `/auth`, `/signup`, `/confirm-email`, `/security-setup`
- `/home` (IndexedStack: Discover, Explore, Likes, Chats, Profile)
- `/explore`, `/preferred-match`, `/search`
- `/likes`, `/notifications`
- `/chat/:matchId` (deep-linkable)
- `/profile`, `/edit-profile`, `/profile/viewer`
- `/plans`, `/safety-center`, `/settings/*`
- `/vpn-blocked`, `/mfa-challenge`, `/mfa-enrollment`

Guards: VPN security gate, biometric lock, auth state redirect

---

## 3. Backend (Supabase)

### 3.1 Database Migrations (38 applied)

| Migration | Purpose |
|-----------|---------|
| 001-006 | Core schema, RLS, security hardening |
| 007-008 | Advertisements & location |
| 009 | Account deletion service role |
| 010 | Realtime & notifications |
| 011 | Photo visibility |
| 012-015 | Profile fields, signup fields |
| 016 | User settings persisted |
| 017 | Referral integrity |
| 018 | Edit profile live fixes |
| 019-021 | Availability, orphan repair, referral code |
| 022-023 | Advanced search, hard filters |
| 024 | Pin search path |
| 025 | Profile experience, MFA recovery |
| 026 | Dating platform completion (likes, matches, notifications) |
| 027 | Device tokens, mode queries |
| 028 | Adult-only enforcement |
| 030-038 | Search fixes, discovery entitlements, like priority, match lifecycle, message risk, notifications, security |

### 3.2 Edge Functions (9 functions)

| Function | Purpose |
|----------|---------|
| `account-deletion` | Secure account deletion with password verification |
| `date-ideas` | AI-generated date suggestions |
| `get-photo-urls` | Signed URLs for private profile photos |
| `icebreaker` | Conversation starters |
| `passkey-authenticate` / `passkey-register` | WebAuthn ceremonies |
| `photo-verification` | Photo verification workflow |
| `send-notification` | Push notification delivery |
| `serve-ad` | Ad fetching & event recording |
| `translate-message` | Message translation |

### 3.3 Storage
- Bucket: `profile-photos` (private, RLS-protected)
- Signed URLs via `get-photo-urls` Edge Function
- Max 10 photos per profile, moderation pipeline

---

## 4. Admin Dashboard (admin/)

**Framework**: Next.js 14 (App Router), TypeScript, React 18
**Purpose**: Weekend Release Control Center - evidence-driven release management

### 4.1 Dashboard Sections
- `/` - Overview (readiness, evidence, recommendations)
- `/backend-health` - Supabase probes, DB stats
- `/builds` - Build history, AAB verification
- `/issues` - Issue tracking, remediation
- `/performance` - Metrics, release performance
- `/play-compliance` - Play Store assets, privacy policy
- `/readiness` - 26 mandatory checks with evidence
- `/reports` - Evidence reports generation
- `/security` - Secret scan, dependency vulnerabilities
- `/settings` - Admin config, MFA, audit log
- `/tests` - Test results explorer

### 4.2 Key Components
- `loadDashboard()` - Aggregates snapshot, readiness, issues, audit
- `loadSnapshot()` - Collects evidence from repo, CI, Supabase, Play Store
- `buildReadiness()` - 26 checks across 8 categories
- `findingsFromChecks()` - Derives findings from failed checks
- `buildRecommendations()` - Ranked remediation actions

### 4.3 Authentication
- Separate admin auth (not Supabase Auth)
- MFA required for Owner/Admin roles
- Rate-limited login
- Session management with crypto

### 4.4 Evidence Collector (`scripts/collect-evidence.mjs`)
- Git metadata (commit, tag, workflow runs)
- Flutter test results (unit, widget, integration)
- Static analysis (flutter analyze)
- Android build artifacts (AAB, APK, signing cert)
- Supabase health probes
- Play Store compliance (privacy policy, screenshots)
- Security scans (secrets, dependencies)

---

## 5. Testing Infrastructure

### 5.1 Unit/Widget Tests (40+ files in `test/`)
- `geohash_test.dart` - Geohash encode/decode
- `location_service_test.dart` - Location utilities
- `ad_service_timer_test.dart` - Ad timer logic
- `ad_card_test.dart` - AdCard rendering
- `discovery_repository_test.dart` - Repository mapping
- `chat_test.dart`, `likes_test.dart` - Feature tests
- `signup_wizard_test.dart`, `home_navigation_test.dart`
- Design system, theme, VPN, biometric tests

### 5.2 Integration Tests (`test/integration/`)
- `staging_auth_integration_test.dart`
- `staging_discovery_integration_test.dart`
- `staging_likes_matches_integration_test.dart`
- `staging_messaging_realtime_integration_test.dart`
- `staging_profile_integration_test.dart`
- `staging_safety_integration_test.dart`
- `staging_rls_negative_integration_test.dart`
- `staging_account_deletion_integration_test.dart`
- `staging_harness.dart` - Shared test infrastructure

### 5.3 Admin Tests (Playwright)
- Auth flow with MFA
- Dashboard navigation
- Evidence collection

---

## 6. Current Functionality Assessment

### 6.1 Working Features (Verified)
- ✅ Authentication (email/password, passkeys, MFA, anonymous)
- ✅ Onboarding wizard (age, gender, relationship intent)
- ✅ Profile creation & editing (photos, prompts, interests, lifestyle)
- ✅ Discovery (9 modes, filters, geospatial)
- ✅ Swipe interactions (like, pass, super-like)
- ✅ Match creation (server-side mutual like detection)
- ✅ Messaging (realtime, translation, risk flags)
- ✅ Likes screen (inbound likes with priority)
- ✅ Notifications (realtime, deep links)
- ✅ Weekend Plans (create, join, discover)
- ✅ Crossed Paths (geohash-based)
- ✅ Search (advanced filters via RPC)
- ✅ Safety (block, report, safety center)
- ✅ Settings (privacy, notifications, permissions)
- ✅ Admin dashboard (full release control center)

### 6.2 Partially Working / Known Issues
- ⚠️ Discovery filter sheet - radius save was broken (fixed in 018)
- ⚠️ Profile photo reorder - needs server RPC
- ⚠️ VPN detection - can be bypassed on some networks
- ⚠️ Offline support - limited (no local persistence of deck)
- ⚠️ Image loading - no progressive/thumbnail-first loading
- ⚠️ Chat media - not implemented (photos, voice only in model)

### 6.3 Missing Features (Per Requirements)
- ❌ International discovery UX (Travel Mode UI exists but limited)
- ❌ Rich profile prompts display (model exists, UI basic)
- ❌ Voice intro recording/playback UI
- ❌ Match celebration animation (basic dialog exists)
- ❌ Typing indicators in chat
- ❌ Read receipts UI
- ❌ Photo attachments in chat
- ❌ Super Like distinct UX
- ❌ Profile completion gamification
- ❌ Onboarding video clips (assets exist, integration basic)

---

## 7. Files to Preserve (Backend/Shared/Business Logic)

### NEVER DELETE - Backend Integration
```
lib/config/supabase_config.dart
lib/repositories/*.dart (ALL 11 repositories)
lib/services/*.dart (ALL 15 services)
lib/models/*.dart (models.dart, profile_schema.dart)
lib/providers/auth_provider.dart
lib/providers/feature_providers.dart
lib/providers/vpn_security_provider.dart
```

### NEVER DELETE - Security/Configuration
```
lib/routing/vpn_route_guard.dart
lib/features/security/*.dart
lib/features/auth/biometric_lock_gate.dart
lib/features/auth/mfa_*.dart
lib/features/auth/security_setup_screen.dart
supabase/ (ENTIRE DIRECTORY)
android/ (signing config, Gradle)
```

### NEVER DELETE - Admin Dashboard
```
admin/ (ENTIRE DIRECTORY)
```

### NEVER DELETE - Tests
```
test/ (ALL test files)
test/integration/ (ALL integration tests)
```

---

## 8. Frontend-Only Files (Candidates for Replacement)

### Screens to Replace (Consumer-Facing)
```
lib/features/onboarding/onboarding_screen.dart
lib/features/auth/auth_screen.dart
lib/features/auth/signup_wizard_screen.dart
lib/features/auth/confirm_email_screen.dart
lib/features/auth/forgot_password_screen.dart
lib/features/auth/reset_password_screen.dart
lib/features/home/home_screen.dart (bottom nav structure)
lib/features/discovery/discover_screen.dart
lib/features/discovery/explore_screen.dart
lib/features/discovery/preferred_match_screen.dart
lib/features/discovery/search_screen.dart
lib/features/discovery/location_permission_screen.dart
lib/features/discovery/location_settings_screen.dart
lib/features/discovery/widgets/swipe_deck.dart
lib/features/likes/likes_screen.dart
lib/features/notifications/notifications_screen.dart
lib/features/chat/chat_screen.dart
lib/features/chat/match_conversation_screen.dart
lib/features/profile/profile_screen.dart
lib/features/profile/edit_profile_screen.dart
lib/features/profile/profile_viewer_screen.dart
lib/features/profile/verification_dialog.dart
lib/features/profile/visibility_dialog.dart
lib/features/profile/opening_moves_dialog.dart
lib/features/plans/plans_screen.dart
lib/features/safety/safety_center_screen.dart
lib/features/settings/*.dart (5 files)
lib/features/qr/*.dart (3 files)
```

### Widgets to Replace/Redesign
```
lib/widgets/discovery_card.dart
lib/widgets/ad_card.dart
lib/widgets/date_ideas_widget.dart
lib/widgets/icebreaker_widget.dart
lib/widgets/intro_video_player.dart
lib/widgets/location_radius_filter.dart
lib/widgets/filter_controls.dart
lib/widgets/match_celebration_dialog.dart
lib/widgets/safety_dialogs.dart
lib/widgets/weekend_empty_state.dart
lib/widgets/weekend_states.dart
lib/widgets/weekend_design_system.dart (REDESIGN - keep tokens, replace components)
```

### State Management to Refactor
```
lib/providers/weekend_provider.dart (monolithic - split by feature)
lib/providers/interactions_provider.dart
lib/providers/search_provider.dart
lib/providers/theme_provider.dart (keep)
```

### Routing to Redesign
```
lib/routing/app_router.dart (new navigation architecture)
```

---

## 9. Migration Strategy

### Phase 1: Documentation & Backup (COMPLETE)
- ✅ Backup branch created: `backup/pre-weekend-frontend-replacement`
- ✅ Implementation branch: `feature/weekend-complete-frontend-replacement`
- ✅ Base commit recorded: `fd68896c892ede3ebf796168265591035de40af0`
- 📋 This discovery document created

### Phase 2: Design System & Architecture (NEXT)
- Create `WEEKEND_DESIGN_SYSTEM.md` with new tokens
- Create `COMPETITOR_PRODUCT_ANALYSIS.md` (Tinder/Bumpy study)
- Create `PRODUCT_AND_DESIGN_ARCHITECTURE.md` (IA, wireframes, journeys)
- Create `BACKEND_INTEGRATION_CONTRACT.md` (API contracts)

### Phase 3: Foundation Build
- New `lib/theme/` with design tokens
- New `lib/widgets/` reusable components
- New `lib/routing/` with 5-tab architecture
- New `lib/providers/` split by feature
- App shell with `WeekendAppShell`, `WeekendBottomNavigation`

### Phase 4: Feature Implementation (in priority order)
1. Onboarding & Authentication
2. Profile Lifecycle (creation, editing, photos)
3. Discovery (swipe deck, filters, modes)
4. Likes & Matches
5. Messaging (realtime, translation)
6. Notifications
7. Weekend Plans & Social
8. Settings & Safety
9. Admin Dashboard Integration (monitoring)

### Phase 5: Testing & Certification
- Unit/widget/integration tests
- Device compatibility matrix
- Performance benchmarks
- Security review
- Final audit documents

---

## 10. Risk Assessment

| Risk | Impact | Mitigation |
|------|--------|------------|
| Breaking auth flow | HIGH | Preserve auth_provider, test each auth screen |
| Losing realtime messaging | HIGH | Keep MessageRepository, test subscription lifecycle |
| Admin dashboard coupling | MEDIUM | Admin is separate Next.js app, no shared frontend code |
| Database migration conflicts | HIGH | No schema changes planned; use existing RPCs |
| Image loading regression | MEDIUM | PhotoUrlService preserved, test signed URLs |
| VPN/biometric gates | HIGH | Preserve vpn_route_guard, biometric_lock_gate |

---

## 11. Next Steps

1. **Create competitor analysis** - Study Tinder/Bumpy public features
2. **Design new design system** - Tokens, components, responsive specs
3. **Define information architecture** - 5 primary tabs + secondary nav
4. **Create backend wiring matrix** - Every UI action → repository → RPC
5. **Begin controlled removal** - Delete old screens after mapping dependencies
6. **Build foundation** - App shell, routing, theme, core components

---

**Prepared by**: Kilo (Principal Flutter Architect)
**Review Status**: Ready for Phase 2