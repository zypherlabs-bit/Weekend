# Frontend Deletion and Migration Map

**Project**: Weekend Complete Frontend Replacement
**Date**: 2026-12-08
**Base Commit**: fd68896c892ede3ebf796168265591035de40af0

---

## Deletion Classification

| Status | Meaning |
|--------|---------|
| **DELETE** | Frontend-only, replace with new implementation |
| **PRESERVE** | Contains backend logic, business logic, or shared functionality |
| **REFACTOR** | Keep core logic, rewrite UI layer |
| **MIGRATE** | Move to new location/structure |

---

## File-by-File Analysis

### lib/main.dart
- **Status**: REFACTOR
- **Responsibility**: App initialization, Supabase, providers, routing
- **Dependencies**: All providers, SupabaseConfig, AppTheme, AppRouter
- **Backend Logic**: Supabase initialization, auth state listening, notification service setup
- **Migration Strategy**: Keep initialization logic, replace ProviderContainer setup, new routing

### lib/routing/app_router.dart
- **Status**: DELETE (replace entirely)
- **Responsibility**: 35+ GoRouter routes, auth/VPN redirects
- **Dependencies**: All feature screens, auth provider, VPN provider
- **Backend Logic**: Auth state redirect logic, VPN gate integration
- **Replacement**: New 5-tab router with secondary navigation
- **Preserve**: VPN route guard logic, auth redirect patterns

### lib/routing/vpn_route_guard.dart
- **Status**: PRESERVE
- **Responsibility**: VPN detection routing logic
- **Dependencies**: VPN security provider
- **Backend Logic**: Security gate for protected content

### lib/config/supabase_config.dart
- **Status**: PRESERVE
- **Responsibility**: Supabase URL/key from dart-defines, client accessor
- **Dependencies**: All repositories, services, providers
- **Backend Logic**: Live credential validation, environment detection

### lib/models/models.dart (1566 lines)
- **Status**: PRESERVE (extend only)
- **Responsibility**: All data models, RPC mappings, JSON serialization
- **Dependencies**: All repositories, providers, screens
- **Backend Logic**: SearchFilters.toRpcParams, UserProfile.fromJson, etc.
- **Migration Strategy**: Add new models for new features, never modify existing RPC contracts

### lib/models/profile_schema.dart
- **Status**: PRESERVE
- **Responsibility**: Profile validation schema, prompt catalogue, lifestyle enums
- **Dependencies**: ProfileRepository, EditProfileScreen
- **Backend Logic**: CHECK constraint alignment, prompt encoding/decoding

### lib/providers/auth_provider.dart (936 lines)
- **Status**: PRESERVE (critical)
- **Responsibility**: Complete auth lifecycle (signup, signin, MFA, passkeys, deletion)
- **Dependencies**: AuthRepository, SupabaseConfig, WeekendAuthState
- **Backend Logic**: Session management, MFA challenge, passkey ceremonies, account deletion
- **Migration Strategy**: Keep entirely, new UI screens call same methods

### lib/providers/feature_providers.dart
- **Status**: PRESERVE
- **Responsibility**: Surge state notifier
- **Dependencies**: DiscoveryRepository

### lib/providers/vpn_security_provider.dart
- **Status**: PRESERVE
- **Responsibility**: VPN detection state, access confirmation

### lib/providers/theme_provider.dart
- **Status**: PRESERVE (extend)
- **Responsibility**: ThemeMode persistence (light/dark/system)

### lib/providers/weekend_provider.dart (1125 lines)
- **Status**: REFACTOR (split by feature)
- **Responsibility**: Monolithic app state (deck, matches, profile, plans, ads, crossed paths)
- **Dependencies**: All repositories, SupabaseConfig
- **Backend Logic**: Optimistic updates, server sync, profile refresh, location updates
- **Migration Strategy**: Split into feature-specific notifiers:
  - `discoveryProvider` - deck, filters, modes
  - `matchesProvider` - matches, likes, received likes
  - `chatProvider` - conversations, messages
  - `profileProvider` - current user profile, editing
  - `plansProvider` - weekend plans
  - `notificationsProvider` - notification centre

### lib/providers/interactions_provider.dart
- **Status**: REFACTOR (merge into discovery/matches providers)
- **Responsibility**: Like/pass optimistic state

### lib/providers/search_provider.dart
- **Status**: REFACTOR (merge into discovery provider)
- **Responsibility**: Advanced search filters state

### Repositories (ALL PRESERVE)

| Repository | Lines | Status | Notes |
|------------|-------|--------|-------|
| auth_repository.dart | 664 | PRESERVE | Critical - auth, MFA, passkeys, deletion |
| discovery_repository.dart | 686 | PRESERVE | Critical - all discovery RPCs |
| match_repository.dart | 290 | PRESERVE | Critical - likes, matches, received likes |
| message_repository.dart | 183 | PRESERVE | Critical - realtime messaging |
| profile_repository.dart | 912 | PRESERVE | Critical - profile CRUD, photos |
| plan_repository.dart | - | PRESERVE | Plans CRUD |
| safety_repository.dart | - | PRESERVE | Block, report |
| ad_repository.dart | - | PRESERVE | Ad fetching |
| notification_repository.dart | - | PRESERVE | Notifications |
| date_ideas_repository.dart | - | PRESERVE | AI date ideas |
| referral_repository.dart | - | PRESERVE | Referral stats |

### Services (ALL PRESERVE)

| Service | Status | Notes |
|---------|--------|-------|
| location_service.dart | PRESERVE | Geohash, privacy-safe coords |
| ad_service.dart | PRESERVE | 120s timer, impressions |
| notification_service.dart | PRESERVE | FCM, realtime, local notifications |
| photo_url_service.dart | PRESERVE | Signed URL resolution |
| passkey_service.dart | PRESERVE | Android Credential Manager |
| biometric_auth_service.dart | PRESERVE | Local auth |
| app_lock_service.dart | PRESERVE | App lock on background |
| image_optimizer.dart | PRESERVE | Photo compression |
| qr_invitation_service.dart | PRESERVE | QR codes |
| voice_intro_service.dart | PRESERVE | Voice recording |
| vpn_security_service.dart | PRESERVE | VPN detection |
| secure_storage_service.dart | PRESERVE | Encrypted storage |
| permission_status_service.dart | PRESERVE | Permission tracking |
| android_settings_intents.dart | PRESERVE | System settings deep links |
| notification_preferences.dart | PRESERVE | Notification settings |

### Widgets - Design System

| File | Status | Notes |
|------|--------|-------|
| weekend_design_system.dart (946 lines) | REFACTOR | Keep tokens (WeekendTokens, Spacing, Radius, Motion), replace components |
| weekend_empty_state.dart | DELETE | Replace with new design system components |
| weekend_states.dart | DELETE | Replace with new loading/error/empty states |
| discovery_card.dart | DELETE | Replace with new DiscoveryCard component |
| ad_card.dart | REFACTOR | Keep ad display logic, new UI |
| date_ideas_widget.dart | DELETE | Replace with new component |
| icebreaker_widget.dart | DELETE | Replace with new component |
| intro_video_player.dart | PRESERVE | Video playback logic |
| location_radius_filter.dart | DELETE | Replace with new filter sheet |
| filter_controls.dart | DELETE | Replace with new filter components |
| match_celebration_dialog.dart | DELETE | Replace with premium celebration |
| safety_dialogs.dart | DELETE | Replace with new safety components |

### Feature Screens (Consumer-Facing - DELETE/REPLACE)

#### Onboarding & Auth
| File | Status | Replacement |
|------|--------|-------------|
| features/onboarding/onboarding_screen.dart | DELETE | New premium onboarding flow |
| features/onboarding/onboarding.dart | DELETE | Barrel file |
| features/auth/auth_screen.dart | DELETE | New sign-in screen |
| features/auth/signup_wizard_screen.dart | DELETE | New Tinder-style signup wizard |
| features/auth/confirm_email_screen.dart | DELETE | New email confirmation |
| features/auth/forgot_password_screen.dart | DELETE | New password reset |
| features/auth/reset_password_screen.dart | DELETE | New password reset |
| features/auth/mfa_challenge_screen.dart | REFACTOR | Keep MFA logic, new UI |
| features/auth/mfa_enrollment_screen.dart | REFACTOR | Keep enrollment logic, new UI |
| features/auth/security_setup_screen.dart | REFACTOR | Keep passkey/biometric setup, new UI |
| features/auth/biometric_lock_gate.dart | PRESERVE | App lock gate (not a screen) |

#### Home & Navigation
| File | Status | Replacement |
|------|--------|-------------|
| features/home/home_screen.dart | DELETE | New WeekendAppShell with 5-tab bottom nav |
| features/home/home.dart | DELETE | Barrel file |

#### Discovery
| File | Status | Replacement |
|------|--------|-------------|
| features/discovery/discover_screen.dart | DELETE | New premium DiscoverScreen |
| features/discovery/explore_screen.dart | DELETE | New ExploreScreen (international) |
| features/discovery/preferred_match_screen.dart | DELETE | New PreferredMatchScreen |
| features/discovery/search_screen.dart | DELETE | New SearchScreen with advanced filters |
| features/discovery/location_permission_screen.dart | DELETE | New permission flow |
| features/discovery/location_settings_screen.dart | DELETE | New location settings |
| features/discovery/discovery.dart | DELETE | Barrel file |
| features/discovery/widgets/swipe_deck.dart | DELETE | New SwipeDeck with fluid animations |

#### Likes & Matches
| File | Status | Replacement |
|------|--------|-------------|
| features/likes/likes_screen.dart | DELETE | New LikesScreen with realtime updates |
| features/likes/likes.dart | DELETE | Barrel file |

#### Chat
| File | Status | Replacement |
|------|--------|-------------|
| features/chat/chat_screen.dart | DELETE | New ChatScreen with modern messaging UI |
| features/chat/match_conversation_screen.dart | DELETE | Merge into ChatScreen |
| features/chat/chat.dart | DELETE | Barrel file |

#### Profile
| File | Status | Replacement |
|------|--------|-------------|
| features/profile/profile_screen.dart | DELETE | New ProfileScreen (overview + settings entry) |
| features/profile/edit_profile_screen.dart | DELETE | New EditProfileScreen (multi-step) |
| features/profile/profile_viewer_screen.dart | DELETE | New ProfileViewerScreen (full-screen gallery) |
| features/profile/verification_dialog.dart | DELETE | New verification flow |
| features/profile/visibility_dialog.dart | DELETE | New visibility settings |
| features/profile/opening_moves_dialog.dart | DELETE | New OpeningMoves component |
| features/profile/profile.dart | DELETE | Barrel file |

#### Notifications
| File | Status | Replacement |
|------|--------|-------------|
| features/notifications/notifications_screen.dart | DELETE | New NotificationCentreScreen |
| features/notifications/notifications.dart | DELETE | Barrel file |

#### Plans (Social Features)
| File | Status | Replacement |
|------|--------|-------------|
| features/plans/plans_screen.dart | REFACTOR | Keep PlansRepository integration, new UI |
| features/plans/plans.dart | DELETE | Barrel file |

#### Safety
| File | Status | Replacement |
|------|--------|-------------|
| features/safety/safety_center_screen.dart | DELETE | New SafetyCenterScreen |
| features/safety/safety_dialogs.dart | DELETE | New safety components |
| features/safety/safety.dart | DELETE | Barrel file |

#### Settings
| File | Status | Replacement |
|------|--------|-------------|
| features/settings/notification_settings_screen.dart | DELETE | New NotificationSettingsScreen |
| features/settings/permissions_screen.dart | DELETE | New PermissionsScreen |
| features/settings/privacy_modes_dialog.dart | DELETE | New PrivacyModesSheet |
| features/settings/settings_dialog.dart | DELETE | New SettingsScreen |
| features/settings/support_dialog.dart | DELETE | New SupportScreen |

#### QR (Referral)
| File | Status | Replacement |
|------|--------|-------------|
| features/qr/qr_invite_screen.dart | DELETE | New QRInviteScreen |
| features/qr/qr_scanner_screen.dart | DELETE | New QRScannerScreen |
| features/qr/about_open_source_screen.dart | PRESERVE | Keep as-is (legal) |
| features/qr/qr.dart | DELETE | Barrel file |

#### Security (VPN)
| File | Status | Replacement |
|------|--------|-------------|
| features/security/vpn_blocked_screen.dart | REFACTOR | Keep VPN gate logic, new UI |
| features/security/vpn_security_gate.dart | PRESERVE | App-wide VPN gate |

### Theme
| File | Status | Notes |
|------|--------|-------|
| theme/app_theme.dart (555 lines) | REFACTOR | Keep ColorScheme structure, new design tokens, new typography scale |

### Firebase & Config
| File | Status | Notes |
|------|--------|-------|
| firebase_options.dart | PRESERVE | Generated, do not modify |
| .env | PRESERVE | Local credentials |
| .env.example | PRESERVE | Template |

---

## Migration Order (Dependency-Aware)

### Stage 1: Foundation (No dependencies on feature screens)
1. `lib/theme/` - New design tokens, ColorScheme, typography
2. `lib/widgets/` - New reusable components (WeekendAppShell, WeekendBottomNavigation, etc.)
3. `lib/routing/` - New AppRouter with 5-tab structure
4. `lib/providers/` - Split weekendProvider into feature providers

### Stage 2: Authentication & Onboarding (Depends on foundation)
5. Onboarding screens (new flow)
6. Auth screens (sign in, signup wizard, MFA, passkeys)
7. Profile creation flow

### Stage 3: Core Discovery (Depends on auth, profile)
8. DiscoverScreen (swipe deck, modes, filters)
9. ExploreScreen (international discovery)
10. SearchScreen (advanced filters)

### Stage 4: Social Features (Depends on discovery, matches)
11. LikesScreen (inbound likes)
12. Matches/Chat (unified messaging)
13. Notifications

### Stage 5: Profile & Settings (Depends on auth, profile repo)
14. ProfileScreen (overview)
15. EditProfileScreen
16. Settings screens
17. Safety center

### Stage 6: Secondary Features
18. Weekend Plans
19. QR/Referral
20. Crossed Paths

### Stage 7: Polish & Integration
21. Admin dashboard monitoring integration
22. Performance optimization
23. Accessibility audit
24. Device testing

---

## Verification Checklist Per File

Before deleting ANY file:
- [ ] All backend logic identified and preserved in repositories/services
- [ ] All Riverpod providers referenced by the file mapped to new providers
- [ ] All navigation routes mapped to new router
- [ ] All design system components replaced with new equivalents
- [ ] Tests updated or new tests written for replacement
- [ ] Integration test coverage verified

---

## Rollback Procedure

If critical issue discovered:
1. `git checkout backup/pre-weekend-frontend-replacement`
2. `flutter clean && flutter pub get`
3. Verify build passes
4. Document issue in migration log
5. Return to implementation branch with fix

---

**Prepared by**: Kilo (Principal Flutter Architect)
**Status**: Ready for Phase 2 - Design System & Architecture