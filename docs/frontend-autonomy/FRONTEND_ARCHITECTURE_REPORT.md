# Frontend Architecture Report

**Date:** 2026-12-09  
**Audited revision:** `9658da06b487417feb91583c56cf1cbb160eb1df`

## 1. Executive assessment

The consumer application already has a substantive Flutter architecture: a single app entry point, repository-backed Supabase integration, Riverpod state, guarded GoRouter navigation, a five-tab shell, reusable glass/state components, native Android integrations and a broad unit/widget suite. A wholesale rewrite is neither necessary nor safe.

The correct strategy is targeted remediation: repair broken/incomplete components, remove ambiguity between parallel implementations, strengthen state coverage and verify real device behaviour while preserving all backend contracts.

## 2. Runtime composition

```text
lib/main.dart
  ├─ compile-time Supabase configuration / nullable test client
  ├─ app-lock, notification and persisted-theme initialisation
  ├─ ProviderContainer (Riverpod)
  └─ WeekendApp
       └─ MaterialApp.router
            ├─ AppTheme.lightTheme / darkTheme
            ├─ appRouterProvider (app_router.dart)
            └─ WeekendAtmosphere
                 └─ VpnSecurityGate
                      └─ BiometricLockGate
                           └─ active route / HomeScreen
```

`lib/main.dart` deliberately permits unconfigured debug/test runs with empty repository results, while release mode requires live configuration. This is not a mock-backend substitute; it is existing client behaviour and is preserved.

## 3. Layer responsibilities

| Layer | Principal paths | Responsibility | Boundary rule |
|---|---|---|---|
| Presentation | `lib/features/`, `lib/widgets/`, `lib/core/widgets/` | Screens, dialogs, reusable UI and UI-only validation | No SQL/RPC changes |
| Navigation | `lib/routing/app_router.dart`, `vpn_route_guard.dart` | Auth/profile/MFA/recovery/VPN redirects and deep links | One active router only |
| State | `lib/providers/` | Auth, discovery, search, interactions, notifications, theme and VPN state | No fabricated backend data |
| Domain models | `lib/models/` | API/domain mapping and validation constants | Preserve response shapes |
| Integration | `lib/repositories/` | Supabase table/RPC/function/storage calls | Preserve URLs, methods and contracts |
| Platform services | `lib/services/`, Android Kotlin channels | Permissions, local storage, notifications, media, biometrics and security | No service-role secrets |
| Theme | `lib/core/theme/`, `lib/theme/app_theme.dart` | Tokens and Material theme assembly | Preserve Weekend identity |

## 4. Navigation architecture

### Active implementation

`lib/routing/app_router.dart` is the only production router imported by `main.dart`.

- A single `GoRouter` instance is retained; auth/VPN changes use `refreshListenable` rather than rebuilding the router.
- Redirects cover session restore, guest routes, MFA challenge, password recovery, incomplete profile and VPN blocking.
- `/home` is a stateful widget with an `IndexedStack`, not a `StatefulShellRoute`.
- Five embedded tabs preserve per-tab state: Discover, Explore, Likes, Matches (labelled Chats), Profile.
- `/chat/:matchId` resolves through `MatchConversationScreen` and supports notification/deep-link entry.
- `/profile/viewer` currently displays the signed-in user's own profile; it is not a generic other-user route.

### Parallel implementation

`lib/routing/app_router_v2.dart` is unreferenced by production code. It implements a different `StatefulShellRoute.indexedStack` architecture, duplicates route/provider definitions, repeats `/plans`, and has unused imports. It should not be switched on as part of defect remediation. Removal or consolidation is deferred until an explicit migration decision because unrelated tests or future work may depend on it.

## 5. State management

| Provider area | Files | Role |
|---|---|---|
| Authentication | `providers/auth_provider.dart` | Session, sign-in/up/out, MFA, passkeys and profile-setup state |
| Aggregate app state | `providers/weekend_provider.dart` | Current profile, deck, matches, messages, plans and related repository orchestration |
| Interactions | `providers/interactions_provider.dart` | Received likes, notification centre/unread and paginated interaction state |
| Search | `providers/search_provider.dart` | Filter state, server search, pagination, loading/error/end state |
| Theme | `providers/theme_provider.dart` | Persisted light/dark/system mode |
| VPN | `providers/vpn_security_provider.dart` | Security gate and protected-route restoration |
| Feature-specific | `providers/feature_providers.dart` | Surge and supporting feature state |

`WeekendNotifier` is the largest coordination point and is a future decomposition candidate. Splitting it now would create unnecessary regression risk; new fixes should use existing providers and repository paths.

## 6. API integration architecture

Screens generally call providers, which call repositories. A few screens (chat, discovery impressions) call repositories directly for screen-scoped behaviour. Integration uses:

- Supabase Auth for email/password, anonymous sessions, MFA, recovery and passkeys.
- Existing Postgres tables and RPCs for profiles, discovery, search, likes, matches, plans and safety.
- Supabase Realtime for messages and notifications.
- Private Storage plus signed photo URL flows.
- Existing Edge Function clients for account deletion, translation, date ideas, icebreakers, photo URLs and ads.

No frontend change may rename endpoints/RPCs, add fields to requests, reinterpret responses, bypass authentication or synthesise successful writes. Existing staging tests requiring backend credentials remain `NOT TESTED` unless a dedicated staging environment is supplied by the owner.

## 7. Design system and component ownership

### Canonical runtime theme

- `lib/core/theme/app_colors.dart`: brand, semantic and light/dark colour schemes.
- `app_typography.dart`: complete Material text scale.
- `app_spacing.dart`: 2/4/8/12/16/20/24/32/48 spacing scale.
- `app_radii.dart`: 8/12/16/20/26/pill radii.
- `app_shadows.dart`, `app_motion.dart`: elevation and motion.
- `weekend_theme.dart`: Material component themes.
- `lib/theme/app_theme.dart`: backward-compatible facade used by existing screens.

### Production widgets

`lib/widgets/weekend_design_system.dart` owns atmosphere, glass surfaces, buttons, navigation, dialogs, sheets, chips, fields and logo. `weekend_empty_state.dart` and `weekend_states.dart` provide empty/error presentations. Feature widgets implement discovery, chat, ads and celebrations.

### Atomic widget work-in-progress

`lib/core/widgets/` contains atoms, molecules and organisms, but production adoption is limited and `profile_viewer_sheet.dart` does not parse. It is not yet a coherent replacement for the production component library. Repairs should avoid creating a third design system; either use existing production widgets or fix an atomic component with a real use case and tests.

## 8. Core user flows

1. **New account:** onboarding → six-step sign-up validation → email/session outcome → security setup → edit profile → home.
2. **Returning account:** splash/session restore → auth/MFA if necessary → home; biometric/VPN gates remain active.
3. **Discovery/match:** home initial load → deck/search → like/pass/super-like → repository result → optimistic removal or restore → match celebration → chat.
4. **Messaging:** matches tab or notification → match resolver → realtime message stream → send/read/translate/safety actions.
5. **Plans:** Profile → Settings → Weekend Plans → list/create/join/leave.
6. **Settings/safety:** Profile → settings dialog → account/security/privacy/permissions/notifications/plans/safety.

## 9. Release Control Center architecture

`admin/` is an independent Next.js application with App Router pages, reusable React components, Vitest and Playwright. It also contains server actions, admin authentication, local data stores and evidence collectors. Its UI builds and tests successfully, but shared server/client ownership means this assignment leaves all admin source and shared dependencies untouched rather than guessing which changes are frontend-only.

## 10. Architectural decisions for remediation

1. Keep `app_router.dart` and the five-tab `HomeScreen`; do not activate `app_router_v2.dart`.
2. Keep Riverpod providers and existing repository/API contracts.
3. Use `lib/core/theme/` tokens through `Theme.of(context)` and the existing compatibility facade.
4. Reuse `lib/widgets/` production components; repair the atomic tree only where required by analyzer/tests.
5. Add focused regression tests for each corrected interaction.
6. Do not add mock backend services, fake data or alternative authentication.
7. Prefer small, independently reviewable fixes: parser/animation defects → navigation/state defects → UI consistency → device/visual QA.
