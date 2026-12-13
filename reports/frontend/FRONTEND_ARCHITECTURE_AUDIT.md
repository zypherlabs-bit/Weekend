# Frontend Architecture Audit

## Project Overview

**Application**: Weekend - Dating & Social Discovery App
**Framework**: Flutter 3.41.9 / Dart 3.11.5
**Platform**: Android (primary), iOS (secondary), Web (potential)
**State Management**: Riverpod 2.6.1
**Navigation**: GoRouter 14.8.1
**Backend**: Supabase (PostgreSQL + PostGIS + Edge Functions)
**Design System**: Custom (WeekendDesignSystem, AppTheme, core/theme)

---

## 1. Existing Architecture

### 1.1 Project Structure

```
lib/
├── config/                 # Configuration (Supabase config only)
├── core/                   # Core system components
│   ├── theme/              # Design tokens (colors, typography, spacing, radii, shadows, motion)
│   ├── widgets/            # Atomic design components (atoms, molecules, organisms)
│   ├── core.dart           # Core exports
│   ├── theme.dart          # Theme exports
│   └── widgets.dart        # Widget exports
├── features/               # Screen-level feature modules (13 features)
│   ├── auth/               # Authentication screens (8 screens)
│   ├── chat/               # Chat/messaging (3 screens)
│   ├── discovery/          # User discovery (6 screens + widgets)
│   ├── home/               # Home screen
│   ├── likes/              # Likes/matches screen
│   ├── notifications/      # Notifications screen
│   ├── onboarding/         # Onboarding flow
│   ├── plans/              # Date plans
│   ├── profile/            # Profile management (6 screens)
│   ├── qr/                 # QR code invite/scanner (3 screens)
│   ├── safety/             # Safety center
│   ├── security/           # VPN/biometric gates (2 screens)
│   └── settings/           # Settings (5 screens)
├── models/                 # Data models (3 files)
├── providers/              # Riverpod providers (7 files)
├── repositories/           # Data layer (14 repositories)
├── routing/                # GoRouter configuration (3 files)
├── services/               # Business logic services (14 services)
├── theme/                  # AppTheme (light/dark themes)
├── widgets/                # Shared widgets (9 files)
├── main.dart               # App entry point
└── firebase_options.dart   # Firebase config
```

### 1.2 Architecture Pattern

**Pattern**: Feature-first modular architecture with clean separation
- **Features**: Self-contained modules with screens, widgets, and feature-specific logic
- **Core**: Shared design system and atomic components
- **Repositories**: Data access abstraction over Supabase
- **Providers**: Riverpod state management
- **Services**: Business logic and platform integrations
- **Routing**: Centralized GoRouter with guards

### 1.3 Key Architectural Decisions

| Decision | Implementation | Assessment |
|----------|----------------|------------|
| State Management | Riverpod 2.6.1 (ProviderContainer, ConsumerStatefulWidget) | ✅ Modern, type-safe |
| Navigation | GoRouter 14.8.1 (declarative, guards) | ✅ Robust, supports deep links |
| Backend | Supabase Flutter SDK 2.15+ | ✅ Native passkey support |
| Design System | Atomic design (atoms/molecules/organisms) | ✅ Consistent, reusable |
| Theme | Custom AppTheme with light/dark + system | ✅ Complete theming |
| Dependency Injection | Riverpod providers + ProviderContainer | ✅ Testable |
| Platform Channels | Geolocator, PermissionHandler, LocalAuth | ✅ Native integrations |

---

## 2. Technology Stack

### 2.1 Core Dependencies (pubspec.yaml)

| Category | Package | Version | Purpose |
|----------|---------|---------|---------|
| **Framework** | flutter | 3.41.9 | UI framework |
| **Language** | dart | 3.11.5 | Programming language |
| **Backend** | supabase_flutter | ^2.15.0 | Backend client (passkeys) |
| **State** | flutter_riverpod | ^2.6.1 | State management |
| **Navigation** | go_router | ^14.8.1 | Routing |
| **Images** | cached_network_image | ^3.4.1 | Image caching |
| **Location** | geolocator | ^13.0.2 | GPS location |
| **Permissions** | permission_handler | ^11.4.0 | Runtime permissions |
| **Storage** | shared_preferences | ^2.3.3 | Key-value storage |
| **Secure Storage** | flutter_secure_storage | ^9.2.3 | Encrypted storage |
| **Passkeys** | credential_manager | ^5.1.0 | WebAuthn/Android |
| **Notifications** | flutter_local_notifications | ^18.0.1 | Local notifications |
| **FCM** | firebase_messaging | ^15.1.1 | Push notifications |
| **Media** | image_picker, video_player, record | Various | Media handling |
| **QR** | mobile_scanner, qr_flutter | Various | QR codes |

### 2.2 Dev Dependencies

| Package | Version | Purpose |
|---------|---------|---------|
| flutter_test | SDK | Unit/widget tests |
| flutter_lints | ^5.0.0 | Linting |
| mocktail | ^1.0.4 | Mocking |
| flutter_launcher_icons | ^0.14.4 | App icons |

---

## 3. Existing Frontend Functionality

### 3.1 Feature Inventory (13 Features, 40+ Screens)

| Feature | Screens | Key Functionality |
|---------|---------|-------------------|
| **Auth** | 8 | Signup wizard, login, MFA, biometric, password reset, email confirmation |
| **Discovery** | 6 | Swipe deck, explore, search, location permissions, preferred match |
| **Chat** | 3 | Match conversation, chat screen, message bubbles |
| **Profile** | 6 | View/edit profile, verification, visibility, opening moves |
| **Plans** | 2 | Date plans creation/viewing |
| **Home** | 1 | Main dashboard |
| **Likes** | 1 | Received likes/matches |
| **Notifications** | 1 | Notification center |
| **Onboarding** | 2 | Intro slides, flow |
| **QR** | 3 | Invite generation, scanner, about open source |
| **Safety** | 1 | Safety center, dialogs |
| **Security** | 2 | VPN gate, biometric lock |
| **Settings** | 5 | Notifications, permissions, privacy, support |

### 3.2 Core User Flows

1. **Onboarding → Auth → Home → Discovery → Match → Chat**
2. **Profile → Edit → Verification → Visibility**
3. **Plans → Create → Match → Date**
4. **Settings → Permissions/Notifications/Privacy**
5. **Security → VPN Check → Biometric → App Access**

---

## 4. Design System Status

### 4.1 Design Tokens (lib/core/theme/)

| Token File | Status | Coverage |
|------------|--------|----------|
| `app_colors.dart` | ✅ Complete | Light/dark, semantic colors |
| `app_typography.dart` | ✅ Complete | Type scale, font weights |
| `app_spacing.dart` | ✅ Complete | Spacing scale (4px base) |
| `app_radii.dart` | ✅ Complete | Border radius scale |
| `app_shadows.dart` | ✅ Complete | Elevation/shadow system |
| `app_motion.dart` | ✅ Complete | Animation durations/curves |
| `weekend_theme.dart` | ✅ Complete | ThemeData composition |

### 4.2 Component Library (Atomic Design)

#### Atoms (6 components)
| Component | File | Status |
|-----------|------|--------|
| WeekendAvatar | `atoms/weekend_avatar.dart` | ✅ |
| WeekendBadge | `atoms/weekend_badge.dart` | ✅ |
| WeekendButton | `atoms/weekend_button.dart` | ✅ |
| WeekendChip | `atoms/weekend_chip.dart` | ✅ |
| WeekendTextField | `atoms/weekend_text_field.dart` | ✅ |

#### Molecules (7 components)
| Component | File | Status |
|-----------|------|--------|
| ChatComposer | `molecules/chat_composer.dart` | ✅ |
| ChatMessageBubble | `molecules/chat_message_bubble.dart` | ✅ |
| DiscoveryCard | `molecules/discovery_card.dart` | ✅ |
| FilterSheet | `molecules/filter_sheet.dart` | ✅ |
| MatchCelebration | `molecules/match_celebration.dart` | ✅ |
| ProfileViewerSheet | `molecules/profile_viewer_sheet.dart` | ✅ |
| SwipeActionBar | `molecules/swipe_action_bar.dart` | ✅ |

#### Organisms (3 components)
| Component | File | Status |
|-----------|------|--------|
| WeekendAppShell | `organisms/weekend_app_shell.dart` | ✅ |
| WeekendDialog | `organisms/weekend_dialog.dart` | ✅ |
| WeekendGlassSheet | `organisms/weekend_glass_sheet.dart` | ✅ |

### 4.3 Shared Widgets (lib/widgets/)
| Widget | Purpose | Status |
|--------|---------|--------|
| AdCard | Ad display | ✅ |
| DateIdeasWidget | Date suggestions | ✅ |
| DiscoveryCard | User card (duplicate?) | ⚠️ Duplicate |
| FilterControls | Discovery filters | ✅ |
| IcebreakerWidget | Conversation starters | ✅ |
| IntroVideoPlayer | Onboarding videos | ✅ |
| LocationRadiusFilter | Distance filter | ✅ |
| MatchCelebrationDialog | Match animation | ✅ |
| SafetyDialogs | Safety modals | ✅ |
| WeekendDesignSystem | Token access helper | ✅ |
| WeekendEmptyState | Empty state component | ✅ |
| WeekendStates | Loading/error states | ✅ |

### 4.4 Design System Assessment

**Strengths**:
- Comprehensive token system (colors, typography, spacing, radii, shadows, motion)
- Atomic design methodology properly implemented
- Light/dark theme support with system mode
- Glass morphism aesthetic consistent
- Good component organization

**Issues Identified**:
1. **Duplicate Components**: `DiscoveryCard` exists in both `lib/core/widgets/molecules/` and `lib/widgets/`
2. **Inconsistent Naming**: Some widgets in `lib/widgets/`, others in `lib/core/widgets/`
3. **Missing Components**: No standard dropdown, radio, checkbox, tooltip, bottom sheet
4. **Token Access**: `WeekendDesignSystem` helper exists but not universally used
5. **Responsive Tokens**: No breakpoint tokens defined

---

## 5. Code Quality Findings

### 5.1 Static Analysis (flutter analyze)

**Current Status**: Need to run analysis

### 5.2 Code Patterns

| Pattern | Usage | Assessment |
|---------|-------|------------|
| Riverpod Providers | Extensive | ✅ Consistent |
| Consumer Widgets | Extensive | ✅ Correct |
| Repository Pattern | All data access | ✅ Good abstraction |
| Service Layer | Business logic | ✅ Separated |
| Error Handling | Try/catch + null guards | ⚠️ Inconsistent |
| Loading States | WeekendStates widget | ✅ Available |
| Empty States | WeekendEmptyState widget | ✅ Available |
| Null Safety | Strict | ✅ Enforced |

### 5.3 Code Duplication

**High Priority**:
1. `DiscoveryCard` - Two implementations (core/widgets/molecules + widgets/)
2. Filter logic - Multiple filter implementations
3. Loading/error state patterns - Repeated across screens

### 5.4 Technical Debt

| File | Issue | Severity |
|------|-------|----------|
| `lib/widgets/discovery_card.dart` | Duplicate of core component | P2 |
| `lib/features/discovery/widgets/swipe_deck.dart` | Complex, needs refactoring | P2 |
| Multiple screens | Inconsistent error handling | P3 |
| `lib/routing/app_router.dart` + `app_router_v2.dart` | Two router versions | P2 |

---

## 6. UI/UX Findings

### 6.1 Visual Consistency

| Aspect | Status | Notes |
|--------|--------|-------|
| Color System | ✅ Consistent | Semantic tokens used |
| Typography | ✅ Consistent | Scale defined |
| Spacing | ✅ Consistent | 4px base scale |
| Border Radius | ✅ Consistent | Scale defined |
| Shadows/Elevation | ✅ Consistent | Glass morphism |
| Animations | ✅ Consistent | Motion tokens |

### 6.2 Responsive Design

| Breakpoint | Support | Notes |
|------------|---------|-------|
| Mobile (<600dp) | ✅ Primary | Main target |
| Tablet (600-900dp) | ⚠️ Partial | Some layouts break |
| Desktop (>900dp) | ❌ Not tested | Not a target |
| Landscape | ⚠️ Partial | Some overflow issues |

### 6.3 Accessibility

| Criterion | Status | Notes |
|-----------|--------|-------|
| Semantic Labels | ⚠️ Partial | Some missing |
| Contrast Ratios | ✅ Good | Token-defined colors |
| Focus Order | ⚠️ Partial | Needs audit |
| Screen Reader | ⚠️ Partial | Semantics widgets used |
| Touch Targets | ⚠️ Partial | Some < 48dp |
| Dynamic Text | ⚠️ Partial | Typography scale helps |

### 6.4 Interaction Feedback

| Pattern | Status |
|---------|--------|
| Button Press | ✅ Ripple/ink |
| Loading | ✅ WeekendStates |
| Error | ✅ WeekendStates + SnackBar |
| Success | ⚠️ Inconsistent |
| Navigation | ✅ GoRouter transitions |

---

## 7. Test Coverage

### 7.1 Test Inventory (35 test files)

| Category | Count | Coverage |
|----------|-------|----------|
| Unit Tests | 15 | Models, services, logic |
| Widget Tests | 15 | Components, screens |
| Integration Tests | 6 | Auth, discovery, likes, messaging, profile, safety |
| Contract Tests | 3 | Database, interactions |

### 7.2 Test Quality

| Aspect | Status |
|--------|--------|
| Mocking | Mocktail used consistently |
| Test Organization | Feature-based |
| CI Integration | GitHub Actions (release.yml) |
| Coverage Reporting | --coverage flag available |

### 7.3 Gaps

1. **Visual Regression**: No screenshot testing
2. **Accessibility Testing**: No a11y tests
3. **Performance Testing**: No frame rendering tests
4. **Device Testing**: No emulator matrix
5. **E2E Flows**: Limited integration test coverage

---

## 8. Integration Dependencies

### 8.1 Backend Integrations (Supabase)

| Integration | Frontend Component | Backend Dependency |
|-------------|-------------------|-------------------|
| Auth | AuthRepository, AuthProvider | Supabase Auth (GoTrue) |
| Profiles | ProfileRepository | profiles table + RLS |
| Discovery | DiscoveryRepository | search_profiles RPC |
| Matches | MatchRepository | matches table |
| Messages | MessageRepository | messages table + Realtime |
| Ads | AdRepository, AdService | serve-ad Edge Function |
| Notifications | NotificationRepository, Service | notifications table + Realtime |
| Photos | PhotoUrlService | get-photo-urls Edge Function |
| Storage | Direct upload | profile-photos bucket |

### 8.2 Platform Integrations

| Integration | Service | Platform |
|-------------|---------|----------|
| Location | LocationService | Geolocator (GPS) |
| Permissions | PermissionStatusService | PermissionHandler |
| Biometric | BiometricAuthService | LocalAuth |
| Passkeys | PasskeyService | CredentialManager |
| Notifications | NotificationService | FCM + Local |
| Camera | ImagePicker | Platform channels |
| QR Scanner | MobileScanner | Platform channels |
| Voice | VoiceIntroService | Record + AudioPlayers |

---

## 9. Critical Frontend Defects

### 9.1 High Priority (P1)

| ID | Defect | Location | Impact |
|----|--------|----------|--------|
| F-001 | Duplicate DiscoveryCard implementations | `lib/widgets/discovery_card.dart` vs `lib/core/widgets/molecules/discovery_card.dart` | Maintenance burden, inconsistent UI |
| F-002 | Two router versions (app_router.dart + app_router_v2.dart) | `lib/routing/` | Confusion, potential bugs |
| F-003 | Inconsistent error handling across screens | Multiple features | Poor UX, debugging difficulty |

### 9.2 Medium Priority (P2)

| ID | Defect | Location | Impact |
|----|--------|----------|--------|
| F-004 | Missing standard form components (dropdown, radio, checkbox) | Design system | Custom implementations needed |
| F-005 | No responsive breakpoint tokens | Design system | Tablet/desktop layouts inconsistent |
| F-006 | SwipeDeck complexity | `lib/features/discovery/widgets/swipe_deck.dart` | Hard to maintain/test |
| F-007 | Inconsistent loading/error state usage | Multiple screens | Inconsistent UX |

### 9.3 Low Priority (P3)

| ID | Defect | Location | Impact |
|----|--------|----------|--------|
| F-008 | Some missing semantic labels | Multiple widgets | Accessibility gaps |
| F-009 | Touch targets < 48dp in places | Multiple widgets | Usability |
| F-010 | No tooltip component | Design system | Missing pattern |

---

## 10. Recommended Implementation Sequence

### Phase A: Foundation (Week 1)
1. **Resolve Duplicates** - Remove `lib/widgets/discovery_card.dart`, use core version
2. **Unify Router** - Consolidate `app_router.dart` and `app_router_v2.dart`
3. **Run Analysis** - `flutter analyze`, fix all errors/warnings
4. **Run Tests** - `flutter test`, ensure all pass

### Phase B: Core Components (Week 1-2)
5. **Add Missing Atoms** - Dropdown, Radio, Checkbox, Tooltip, BottomSheet
6. **Standardize Loading/Error** - Enforce WeekendStates usage
7. **Add Responsive Tokens** - Breakpoint definitions
8. **Audit Accessibility** - Add semantic labels, fix touch targets

### Phase C: Screen Improvements (Week 2-3)
9. **Discovery Flow** - Refactor SwipeDeck, unify DiscoveryCard
10. **Auth Flow** - Polish signup wizard, MFA screens
11. **Chat** - Improve message bubbles, composer
12. **Profile** - Enhance edit/verification flows
13. **Settings** - Organize into coherent sections

### Phase D: Testing & Quality (Week 3-4)
14. **Visual Regression Setup** - Screenshot testing framework
15. **Automated Testing** - Device matrix, emulator testing
16. **Performance Audit** - Startup, frame rendering, memory
17. **Security Audit** - Secrets, storage, validation
18. **Regression Testing** - Full test suite execution

---

## 11. Risk Assessment

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| Backend API changes | Low | High | Repository abstraction, contract tests |
| Flutter version upgrade | Medium | Medium | Pin versions, test upgrades |
| Supabase SDK breaking changes | Low | High | Version pinning, integration tests |
| Design system inconsistency | High | Medium | Enforce token usage, component audit |
| Performance on low-end devices | Medium | High | Profile, optimize images, lazy load |
| Accessibility compliance | Medium | Medium | Automated a11y testing, manual audit |

---

## 12. Summary

**Overall Architecture Health**: **GOOD** - Well-structured, modern stack, good separation of concerns

**Design System Maturity**: **MATURE** - Comprehensive tokens, atomic components, but missing some standard components

**Code Quality**: **GOOD** - Consistent patterns, but some duplication and inconsistency

**Test Coverage**: **ADEQUATE** - Good unit/widget coverage, needs visual/device/performance testing

**Backend Protection**: **CLEAR BOUNDARIES** - Repository pattern isolates backend, config uses dart-defines

**Primary Focus Areas**:
1. Eliminate component duplication
2. Unify router implementation
3. Complete design system component library
4. Establish visual regression testing
5. Improve accessibility compliance
6. Add responsive breakpoint system

---

*Generated: 2026-12-09*
*Phase 4 Complete - Frontend Architecture Audit*