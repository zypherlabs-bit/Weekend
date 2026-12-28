# Weekend Route Map

**Date:** 2026-12-08  
**Router:** GoRouter with StatefulShellRoute (5-tab layout)  
**Status:** Phase 4 — Complete

---

## Route Architecture

The app uses a **StatefulShellRoute** for the 5-tab authenticated layout, with public routes outside the shell for authentication and onboarding flows.

```
appRouterProvider (GoRouter)
├── Public Routes (no auth)
│   ├── '/' → SplashScreen
│   ├── '/onboarding' → OnboardingScreen
│   ├── '/auth' → AuthScreen
│   ├── '/forgot-password' → ForgotPasswordScreen
│   ├── '/reset-password' → ResetPasswordScreen
│   ├── '/signup' → SignupWizardScreen
│   ├── '/confirm-email' → ConfirmEmailScreen
│   ├── '/security-setup' → SecuritySetupScreen
│   ├── '/mfa-challenge' → MfaChallengeScreen
│   ├── '/mfa-enrollment' → MfaEnrollmentScreen
│   └── '/vpn-blocked' → VpnBlockedScreen
│
├── Protected Shell (StatefulShellRoute.indexedStack)
│   ├── Branch 0: /home → DiscoverScreen
│   │   └── /home/viewer → ProfileViewerScreen
│   ├── Branch 1: /explore → ExploreScreen
│   ├── Branch 2: /likes → LikesScreen
│   ├── Branch 3: /matches → MatchesScreen
│   │   └── /matches/chat/:matchId → MatchConversationScreen
│   └── Branch 4: /profile → ProfileScreen
│       └── /profile/viewer → ProfileViewerScreen
│
├── Authenticated Feature Routes (modal/outside shell)
│   ├── /edit-profile → EditProfileScreen
│   ├── /preferred-match → PreferredMatchScreen
│   ├── /location-permission → LocationPermissionScreen
│   ├── /location-settings → LocationSettingsScreen
│   ├── /qr-invite → QRInviteScreen
│   ├── /qr-scanner → QRScannerScreen
│   ├── /open-source → AboutOpenSourceScreen
│   ├── /search → SearchScreen
│   ├── /safety-center → SafetyCenterScreen
│   ├── /notifications → NotificationCentreScreen
│   ├── /notification-settings → NotificationSettingsScreen
│   ├── /permissions → PermissionsScreen
│   ├── /plans → PlansScreen
│   └── /chat/:matchId → MatchConversationScreen (deep link target)
```

---

## Route Details

### Public Routes

| Route | Screen | Auth | Purpose |
|-------|--------|------|---------|
| `/` | SplashScreen | None | Session restoration, brand intro |
| `/onboarding` | OnboardingScreen | None | Video carousel, app intro |
| `/auth` | AuthScreen | None | Email/password sign-in, passkey |
| `/forgot-password` | ForgotPasswordScreen | None | Password reset request |
| `/reset-password` | ResetPasswordScreen | None | Password reset form |
| `/signup` | SignupWizardScreen | None | Multi-step account creation |
| `/confirm-email` | ConfirmEmailScreen | None | Email verification landing |
| `/security-setup` | SecuritySetupScreen | Session | Passkey/biometric enrollment |
| `/mfa-challenge` | MfaChallengeScreen | Session | TOTP verification |
| `/mfa-enrollment` | MfaEnrollmentScreen | Session | TOTP setup |
| `/vpn-blocked` | VpnBlockedScreen | None | VPN detection blocker |

### Protected Shell Routes (5 Tabs)

| Tab | Route | Screen | Nested |
|-----|-------|--------|--------|
| 0 | `/home` | DiscoverScreen | `/home/viewer` → ProfileViewerScreen |
| 1 | `/explore` | ExploreScreen | — |
| 2 | `/likes` | LikesScreen | — |
| 3 | `/matches` | MatchesScreen | `/matches/chat/:matchId` → MatchConversationScreen |
| 4 | `/profile` | ProfileScreen | `/profile/viewer` → ProfileViewerScreen |

**Navigation Behavior:**
- `StatefulShellRoute.indexedStack` preserves scroll position and state per tab
- Bottom navigation bar switches tabs via `StatefulNavigationShell.goBranch()`
- Re-selecting active tab returns to branch's initial route
- Deep links to nested routes (e.g., `/matches/chat/abc123`) activate correct tab

### Feature Routes (Modal/Full-Screen)

| Route | Screen | Access | Notes |
|-------|--------|--------|-------|
| `/edit-profile` | EditProfileScreen | Authenticated | Profile editing |
| `/preferred-match` | PreferredMatchScreen | Authenticated | Preferred matches |
| `/location-permission` | LocationPermissionScreen | Authenticated | Location permission request |
| `/location-settings` | LocationSettingsScreen | Authenticated | Distance, travel, privacy |
| `/qr-invite` | QRInviteScreen | Authenticated | QR code generation |
| `/qr-scanner` | QRScannerScreen | Authenticated | QR code scanning |
| `/open-source` | AboutOpenSourceScreen | Any | Licenses, credits |
| `/search` | SearchScreen | Authenticated | Advanced search |
| `/safety-center` | SafetyCenterScreen | Authenticated | Safety resources |
| `/notifications` | NotificationCentreScreen | Authenticated | Notification center |
| `/notification-settings` | NotificationSettingsScreen | Authenticated | Push/email preferences |
| `/permissions` | PermissionsScreen | Authenticated | System permissions |
| `/plans` | PlansScreen | Authenticated | Weekend Plans |
| `/chat/:matchId` | MatchConversationScreen | Authenticated | Deep link target |

---

## Redirect Logic

The router's `redirect` function handles:

1. **MFA Challenge Guard** — Forces `/mfa-challenge` when `needsMfaChallenge=true`
2. **Guest Screens** — Allows `/onboarding`, `/auth`, `/signup`, `/confirm-email` without auth
3. **Loading State** — Keeps user on splash/guest screens during session restore
4. **Unauthenticated Redirect** → `/onboarding`
5. **VPN Guard** — Blocks protected content when VPN detected (`/vpn-blocked`)
6. **Password Recovery** → `/reset-password`
7. **Profile Completion** → `/edit-profile` when `needsProfileSetup=true`
8. **Entry Screen Redirect** — Authenticated users sent to `/home`

---

## Deep Linking

| Deep Link | Resolves To | Tab |
|-----------|-------------|-----|
| `weekend://chat/abc123` | `/chat/abc123` → MatchConversationScreen | 3 (Chats) |
| `weekend://profile/viewer?index=2` | `/profile/viewer?index=2` → ProfileViewerScreen | 4 (Profile) |
| `weekend://home/viewer?index=0` | `/home/viewer?index=0` → ProfileViewerScreen | 0 (Discover) |
| `weekend://matches/chat/xyz789` | `/matches/chat/xyz789` → MatchConversationScreen | 3 (Chats) |

---

## Navigation Patterns

### Tab Switching
```dart
// Programmatic tab switch
context.go('/explore');  // Switches to tab 1

// Or via navigation shell (preserves state)
navigationShell.goBranch(1);
```

### Deep Link to Chat
```dart
// From notification tap
context.push('/chat/$matchId');

// Or direct deep link
context.go('/chat/$matchId');
```

### Profile Viewer
```dart
// From Discover tab
context.push('/home/viewer?index=2');

// From Profile tab
context.push('/profile/viewer?index=0');
```

---

## Route Guards

| Guard | Implementation | Protected Routes |
|-------|----------------|------------------|
| Auth | `redirect` function | All shell branches + feature routes |
| VPN | `vpnRedirectTarget()` | All authenticated routes |
| Profile Setup | `needsProfileSetup` check | All authenticated routes |
| MFA | `needsMfaChallenge` check | All authenticated routes |

---

## Testing

### Route Tests
- `test/routing/app_router_test.dart` — Redirect logic, guard behavior
- Integration tests: `test/integration/staging_*_integration_test.dart`

### Manual Verification
1. Cold start → Splash → Onboarding (unauthenticated)
2. Sign up → Email confirm → Security setup → Home (tab 0)
3. Sign in → MFA challenge → Home
3. Tab switching preserves scroll/state
3. Deep link `/chat/:id` opens correct tab and screen
3. VPN blocked screen appears when VPN active
3. Back button behavior correct per tab

---

## Migration Notes

### From v1 Router
- Old: Single `/home` route with `IndexedStack` internal tabs
- New: `StatefulShellRoute` with 5 `StatefulShellBranch` routes
- Each tab now has its own route path for deep linking
- `HomeScreen` replaced by `_HomeShell` with `StatefulNavigationShell`
- `MatchesScreen` now at `/matches` with nested `/chat/:matchId`
- `DiscoverScreen` now at `/home` (branch 0)

### Breaking Changes
- Direct navigation to `/home` now shows Discover tab (was index 0 of IndexedStack)
- `/chat/:matchId` moved from `/chat/:matchId` to `/matches/chat/:matchId` (also kept at `/chat/:matchId` for backward compatibility)
- `HomeScreen` class deprecated; use `DiscoverScreen`, `MatchesScreen`, `ProfileScreen` directly

---

## Future Considerations

- Web support: Browser back/forward buttons work with shell route
- iOS: Swipe-back gesture works per-tab
- Dynamic tabs: Feature flags could enable/disable branches
- Nested shells: Could add sub-shells for complex flows (e.g., onboarding wizard)