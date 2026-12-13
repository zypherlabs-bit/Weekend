# Product & Design Architecture

**Project**: Weekend Complete Frontend Replacement
**Date**: 2026-12-08
**Version**: 1.0

---

## 1. Information Architecture

### 1.1 Primary Navigation (5 Tabs)

```
┌─────────────────────────────────────────────────────────────┐
│                    WEEKEND APP SHELL                        │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐        │
│  │ DISCOVER│  │ EXPLORE │  │  LIKES  │  │ CHATS   │ PROFILE│
│  │         │  │         │  │         │  │         │        │
│  │ Swipe   │  │ Global  │  │ Inbound │  │ Matches │  My    │
│  │ Deck    │  │ Travel  │  │ Likes   │  │ + Msgs  │ Profile│
│  │ Modes   │  │ Crossed │  │ Priority│  │ Initiation│ Settings│
│  └─────────┘  └─────────┘  └─────────┘  └─────────┘        │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

### 1.2 Secondary Navigation (Drawer/Sheet)

```
Secondary Entry Points (accessible from Profile tab + contextual):
├── Weekend Plans          → PlansScreen (social events)
├── Safety Center          → SafetyCenterScreen
├── Settings               → SettingsScreen (7 sections)
├── QR Invite              → QRInviteScreen
├── Crossed Paths          → CrossedPathsScreen (subset of Explore)
├── Verification           → VerificationFlow
├── Help & Support         → SupportScreen
└── Legal                  → Privacy Policy, Terms, Licenses
```

### 1.3 Screen Inventory (Complete)

| # | Screen | Route | Primary Tab | Auth Required | Description |
|---|--------|-------|-------------|---------------|-------------|
| 1 | Splash | `/` | - | No | Brand + session restore |
| 2 | Onboarding Welcome | `/onboarding` | - | No | Value prop + Get Started |
| 3 | Age Gate | `/onboarding/age` | - | No | 18+ validation |
| 4 | Gender Selection | `/onboarding/gender` | - | No | 4 options |
| 5 | Intent Selection | `/onboarding/intent` | - | No | 4 relationship goals |
| 6 | Photo Upload | `/onboarding/photos` | - | No | 3 min, camera/gallery |
| 7 | Location Permission | `/onboarding/location` | - | No | Permission + city search |
| 8 | Verification Nudge | `/onboarding/verify` | - | No | Optional verification prompt |
| 9 | Sign In | `/auth` | - | No | Email/password + passkey |
| 10 | Sign Up Wizard | `/signup` | - | No | 5-step progressive |
| 11 | Email Confirmation | `/confirm-email` | - | No | Resend + manual check |
| 12 | Forgot Password | `/forgot-password` | - | No | Reset email |
| 13 | Reset Password | `/reset-password` | - | Yes (recovery) | New password |
| 14 | MFA Challenge | `/mfa-challenge` | - | Yes | TOTP code |
| 15 | MFA Enrollment | `/mfa-enrollment` | - | Yes | QR + backup codes |
| 16 | Security Setup | `/security-setup` | - | Yes | Passkey + biometric |
| 17 | VPN Blocked | `/vpn-blocked` | - | Yes | VPN detected gate |
| 18 | **Discover** | `/home` (tab 0) | Discover | Yes | Swipe deck + modes |
| 19 | **Explore** | `/explore` (tab 1) | Explore | Yes | Global/Travel/Crossed |
| 20 | **Likes** | `/likes` (tab 2) | Likes | Yes | Inbound likes + priority |
| 21 | **Chats** | `/chats` (tab 3) | Chats | Yes | Matches + messages |
| 22 | **Profile** | `/profile` (tab 4) | Profile | Yes | Own profile + settings |
| 23 | Profile Viewer | `/profile/viewer` | - | Yes | Other user full profile |
| 24 | Edit Profile | `/edit-profile` | - | Yes | 9-section editor |
| 25 | Chat | `/chat/:matchId` | - | Yes | Realtime messaging |
| 26 | Search | `/search` | - | Yes | Advanced filters |
| 27 | Travel Cities | `/travel-cities` | - | Yes | Saved destinations |
| 28 | Crossed Paths | `/crossed-paths` | - | Yes | Geohash encounters |
| 29 | Weekend Plans | `/plans` | Secondary | Yes | Social events |
| 30 | Plan Detail | `/plans/:id` | - | Yes | Event + participants |
| 31 | Create Plan | `/plans/create` | - | Yes | Event creator |
| 32 | Safety Center | `/safety-center` | Secondary | Yes | Safety tools + resources |
| 33 | Settings | `/settings` | Secondary | Yes | 7 sections |
| 34 | Notification Settings | `/notification-settings` | - | Yes | Push/email preferences |
| 35 | Permissions | `/permissions` | - | Yes | System permissions |
| 36 | Privacy Modes | `/privacy-modes` | - | Yes | Visibility controls |
| 37 | Blocked Users | `/blocked-users` | - | Yes | Block list + unblock |
| 38 | QR Invite | `/qr-invite` | Secondary | Yes | Generate QR |
| 39 | QR Scanner | `/qr-scanner` | Secondary | Yes | Scan invite |
| 40 | Open Source | `/open-source` | Secondary | No | Licenses |
| 41 | Verification Flow | `/verification` | Secondary | Yes | Photo/Video verify |
| 42 | Support | `/support` | Secondary | Yes | Help + contact |
| 43 | Legal Docs | `/legal/*` | Secondary | No | Policy, Terms, Licenses |

**Total: 43 screens** (18 new/replaced, 25 preserved/refactored)

### 1.4 Deep Link Map

| Deep Link | Target Screen | Parameters | Auth Required |
|-----------|---------------|------------|---------------|
| `weekend://match/:matchId` | Chat | matchId | Yes |
| `weekend://profile/:userId` | ProfileViewer | userId | Yes |
| `weekend://like/:userId` | ProfileViewer + Like | userId | Yes |
| `weekend://plan/:planId` | PlanDetail | planId | Yes |
| `weekend://verify` | VerificationFlow | - | Yes |
| `weekend://settings` | Settings | - | Yes |
| `weekend://safety` | SafetyCenter | - | Yes |
| `weekend://invite/:code` | QRInvite (prefilled) | referralCode | No |

---

## 2. User Journeys

### 2.1 Journey 1: New User → First Match (Happy Path)

```mermaid
journey
    title New User to First Match
    section Onboarding
      Download & Open: 5: User
      Splash (1.5s): 5: System
      Welcome Screen: 4: User
      Age Gate (18+): 5: User
      Gender Selection: 4: User
      Intent Selection: 4: User
      Photo Upload (3+): 4: User
      Location Permission: 3: User
      Verification Nudge: 3: User
    section Authentication
      Sign Up Wizard: 4: User
      Email Confirmation: 3: User
      Security Setup (Passkey): 4: User
    section Discovery
      Home - Discover Tab: 5: User
      Swipe Right (Like): 5: User
      Match Celebration: 5: System
      Start Chatting: 5: User
    section Messaging
      Chat Screen: 5: User
      Send First Message: 5: User
      Receive Reply: 5: System
```

**Key Metrics**: Time to first match < 10 min, Completion rate > 60%

### 2.2 Journey 2: Existing User → Daily Discovery Session

```mermaid
journey
    title Daily Discovery Session
    section App Launch
      Cold Start (<2s): 5: System
      Session Restore: 5: System
      Home - Discover: 5: User
    section Discovery
      Check Surge Banner: 3: User
      Switch Mode (Nearby→Global): 4: User
      Adjust Filters: 4: User
      Swipe Session (20 cards): 5: User
      3 Likes, 1 Super Like: 5: User
      1 Match: 5: System
    section Social
      Check Likes Tab: 4: User
      Match with Priority Like: 5: User
      Open Chat: 5: User
      Send Message + Voice: 5: User
    section Wrap Up
      Profile Completion Check: 3: User
      Background Location Update: 5: System
```

**Key Metrics**: Session length 8-12 min, 15-25 swipes, 2-3 likes, 1 match avg

### 2.3 Journey 3: International Discovery (Travel Mode)

```mermaid
journey
    title Travel Mode Discovery
    section Planning
      Open Explore Tab: 4: User
      Tap Travel Bar: 4: User
      Add Destination City: 5: User
      Save Multiple Cities: 4: User
    section Discovery
      Switch to Travel Mode: 5: User
      Browse Profiles in Tokyo: 5: User
      See Language Badges: 4: User
      Like with Translation: 5: User
    section Connection
      Match with Local: 5: System
      Chat with Auto-Translate: 5: User
      Voice Message + Transcription: 4: User
      Plan Meetup via Plans: 4: User
```

**Key Metrics**: Travel mode activation > 30% of users with saved cities

### 2.4 Journey 4: Safety Incident → Resolution

```mermaid
journey
    title Safety Incident Handling
    section Incident
      Receive Inappropriate Message: 2: User
      Tap Message Menu: 3: User
      Select Report: 4: User
      Choose Reason: 4: User
      Submit Report: 4: User
    section Response
      Auto-Block Triggered: 5: System
      Safety Center Notification: 4: User
      Review Block List: 4: User
      Access Resources: 3: User
    section Resolution
      Moderation Review: 5: Admin
      Account Action Taken: 5: System
      User Notified: 4: User
```

**Key Metrics**: Report-to-action < 24h, Block sync immediate, Zero false positives

### 2.5 Journey 5: Profile Completion → Better Matches

```mermaid
journey
    title Profile Completion Gamification
    section Assessment
      Open Profile Tab: 4: User
      See Completion Card (65%): 4: User
      Tap "Add Prompts": 5: User
    section Completion
      Select 2 Prompts: 5: User
      Write Answers: 5: User
      Add 3 Interests: 5: User
      Set Availability: 4: User
      Verify Photos: 4: User
    section Result
      Completion 95%: 5: User
      Unlock Global Mode: 5: System
      Better Match Quality: 5: System
      More Likes Received: 5: System
```

**Key Metrics**: Completion rate > 70% at 90%, Correlation with match rate +40%

---

## 3. Wireframes (Textual Representation)

### 3.1 Discover Screen (Primary)

```
┌─────────────────────────────────────────────────────────────┐
│  Weekend                    🔍 Filters        [Surge Banner] │
│  ─────────────────────────────────────────────────────────  │
│  [For You] [Nearby] [Global] [Travel] [Crossed Paths]       │
│  ─────────────────────────────────────────────────────────  │
│                                                             │
│   ┌─────────────────────────────────────────────────────┐   │
│   │ ██████████████████████████████████████████████████ │   │
│   │ █  Sarah, 28  ✓  ●  2km away                    █ │   │
│   │ █  "Weekend hiker, coffee lover..."             █ │   │
│   │ █  🏔️ Hiking  ☕ Coffee  📚 Reading  +3          █ │   │
│   │ █  💕 Dating & Weekend Plans                    █ │   │
│   │ █  Q: Ideal Sunday? A: Trail + brunch           █ │   │
│   │ ██████████████████████████████████████████████████ │   │
│   └─────────────────────────────────────────────────────┘   │
│                                                             │
│   ┌─────────────────────────────────────────────────────┐   │
│   │ ██████████████████████████████████████████████████ │   │
│   │ █  Miguel, 31  ✓  ●  8km away                   █ │   │
│   │ █  "Software dev, weekend chef..."              █ │   │
│   │ █  💻 Coding  🍳 Cooking  🎮 Gaming  +2         █ │   │
│   │ █  💕 Long-term relationship                    █ │   │
│   │ █  Q: Perfect date? A: Cooking class + wine     █ │   │
│   │ ██████████████████████████████████████████████████ │   │
│   └─────────────────────────────────────────────────────┘   │
│                                                             │
│  ─────────────────────────────────────────────────────────  │
│  [✕ PASS]     [★ SUPER LIKE]     [♥ LIKE]                  │
│  ─────────────────────────────────────────────────────────  │
└─────────────────────────────────────────────────────────────┘
```

### 3.2 Explore Screen (International)

```
┌─────────────────────────────────────────────────────────────┐
│  🌍 Explore                                        [Globe]  │
│  ─────────────────────────────────────────────────────────  │
│  Travel: [+Add City]  📍Tokyo  📍Barcelona  📍São Paulo    │
│  [Global] [Travel] [Crossed Paths]                         │
│  ─────────────────────────────────────────────────────────  │
│                                                             │
│  ┌─────────┐ ┌─────────┐ ┌─────────┐  (Grid 2-col compact)│
│  │ ████████│ │ ████████│ │ ████████│                       │
│  │ Aiko, 26│ │ Kenji, 29│ │ Yuki, 24│                       │
│  │ 🇯🇵 JP   │ │ 🇯🇵 JP   │ │ 🇯🇵 JP   │                       │
│  │ 🗣️ EN/JP │ │ 🗣️ EN/JP │ │ 🗣️ EN/JP │                       │
│  │ ✓ Verif  │ │ ✓ Verif  │ │ Pending │                       │
│  └─────────┘ └─────────┘ └─────────┘                       │
│                                                             │
│  ┌─────────┐ ┌─────────┐ ┌─────────┐                       │
│  │ ████████│ │ ████████│ │ ████████│                       │
│  │ Maria, 27│ │ Carlos, 30│ │ Ana, 25 │                       │
│  │ 🇪🇸 ES   │ │ 🇪🇸 ES   │ │ 🇪🇸 ES   │                       │
│  │ 🗣️ EN/ES │ │ 🗣️ EN/ES │ │ 🗣️ EN/ES │                       │
│  │ ✓ Verif  │ │ ✓ Verif  │ │ ✓ Verif │                       │
│  └─────────┘ └─────────┘ └─────────┘                       │
└─────────────────────────────────────────────────────────────┘
```

### 3.3 Chat Screen

```
┌─────────────────────────────────────────────────────────────┐
│  ←  Sarah, 28  ✓                          [💡] [🧊] [⋮]    │
│       Last message: 2h ago                                    │
│  ─────────────────────────────────────────────────────────  │
│                                                             │
│                           ┌─────────────────────────────┐   │
│                           │ Hey! Great profile 😊       │   │
│                           │        2:34 PM  ✓✓          │   │
│                           └─────────────────────────────┘   │
│                                                             │
│  ┌─────────────────────────────┐                            │
│  │ Thanks! Love your photos    │                            │
│  │ 2:35 PM          ✓✓         │                            │
│  └─────────────────────────────┘                            │
│                                                             │
│                           ┌─────────────────────────────┐   │
│                           │ [Voice message 0:12]        │   │
│                           │ ▶ ████████░░░░░░░░░░░░      │   │
│                           │ "Hey, let's grab coffee..." │   │
│                           │        2:36 PM  ✓✓          │   │
│                           └─────────────────────────────┘   │
│                                                             │
│  ┌─────────────────────────────┐                            │
│  │ [Translated from Spanish]   │                            │
│  │ "Hey, let's grab coffee     │                            │
│  │  this weekend!"             │                            │
│  └─────────────────────────────┘                            │
│                                                             │
│  ─────────────────────────────────────────────────────────  │
│  [📎] [Type a message...              ] [🎤] [▶]           │
└─────────────────────────────────────────────────────────────┘
```

### 3.4 Profile Viewer Sheet

```
┌─────────────────────────────────────────────────────────────┐
│  ═══════════════════════════════════════════════════════   │
│  ████████████████████████████████████████████████████████   │
│  █  ◀ 1/5 ▶  (Swipeable gallery)                        █   │
│  ████████████████████████████████████████████████████████   │
│  ─────────────────────────────────────────────────────────  │
│  Sarah, 28  ✓  🛡️ 92%                          2km away  │
│  ─────────────────────────────────────────────────────────  │
│  ABOUT                                              [Edit] │
│  Weekend hiker, coffee lover, software engineer.           │
│  Looking for someone to explore trails with.               │
│  ─────────────────────────────────────────────────────────  │
│  PROMPTS                                                     │
│  Q: Ideal Sunday?  A: Trail + brunch                       │
│  Q: Favorite travel memory?  A: Kyoto in autumn            │
│  ─────────────────────────────────────────────────────────  │
│  INTERESTS                                                  │
│  🏔️ Hiking  ☕ Coffee  📚 Reading  🎵 Indie  🍳 Cooking     │
│  ─────────────────────────────────────────────────────────  │
│  LIFESTYLE                                                   │
│  🚭 Never  🍷 Socially  🏃 Regular  🐕 Dog  👶 Maybe        │
│  ─────────────────────────────────────────────────────────  │
│  TRUST                                                       │
│  ✓ Photo Verified  🛡️ Trust Score: 92%                     │
│  ─────────────────────────────────────────────────────────  │
│  [✕ PASS] [★ SUPER LIKE] [♥ LIKE] [📤 SHARE] [⚠️ REPORT]  │
└─────────────────────────────────────────────────────────────┘
```

### 3.5 Edit Profile Screen

```
┌─────────────────────────────────────────────────────────────┐
│  ← Edit Profile                              [Cancel] [Save]│
│  ─────────────────────────────────────────────────────────  │
│  Completion: ████████████░░░░░░░░  75%  [Add Prompts +10%]  │
│  ─────────────────────────────────────────────────────────  │
│  ▼ PHOTOS (3/10)  ✓ 3 minimum                              │
│  [████] [████] [████] [+] [+] [+] [+] [+] [+] [+]          │
│  ★ 1st photo is primary  (drag to reorder)                 │
│  ─────────────────────────────────────────────────────────  │
│  ▼ BASICS                                                    │
│  Name: [Sarah Chen                    ]                     │
│  Gender: [Woman ▼]  DOB: [03/15/1996]  City: [San Francisco]│
│  ─────────────────────────────────────────────────────────  │
│  ▼ BIO (240/500)                                             │
│  [Weekend hiker, coffee lover...                    ]       │
│  ─────────────────────────────────────────────────────────  │
│  ▼ DETAILS                                                   │
│  Occupation: [Software Engineer          ]                  │
│  Education:  [Stanford University        ]                  │
│  Music:      [Indie, Jazz, Electronic    ]                  │
│  Weekend:    [Trail + brunch             ]                  │
│  ─────────────────────────────────────────────────────────  │
│  ▼ PROMPTS (2/3)  [+ Add Prompt]                             │
│  Q: Ideal Sunday?  A: [Trail + brunch         ]             │
│  Q: Travel memory? A: [Kyoto in autumn      ]               │
│  ─────────────────────────────────────────────────────────  │
│  ▼ INTERESTS (7/10)  [+ Add]                                 │
│  🏔️ Hiking  ☕ Coffee  📚 Reading  🎵 Indie  🍳 Cooking     │
│  📷 Photography  🌲 Nature                                      │
│  ─────────────────────────────────────────────────────────  │
│  ▼ LANGUAGES (2/5)  [+ Add]                                  │
│  🇺🇸 English (Native)  🇯🇵 Japanese (Conversational)         │
│  ─────────────────────────────────────────────────────────  │
│  ▼ LIFESTYLE                                                 │
│  Smoking: [Never ▼]  Drinking: [Socially ▼]                │
│  Exercise: [Regular ▼]  Pets: [Dog ▼]  Children: [Maybe ▼] │
│  Height: [168 cm]                                            │
│  ─────────────────────────────────────────────────────────  │
│  ▼ AVAILABILITY                                              │
│  Mon [☀️][🌤️][🌙]  Tue [☀️][🌤️][🌙]  ...  Sun [☀️][🌤️][🌙] │
└─────────────────────────────────────────────────────────────┘
```

### 3.6 Settings Screen

```
┌─────────────────────────────────────────────────────────────┐
│  Settings                                                   │
│  ─────────────────────────────────────────────────────────  │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │ ACCOUNT                                    [chevron]   │ │
│  │ Email, Password, Passkeys, 2FA, Delete Account         │ │
│  └─────────────────────────────────────────────────────────┘ │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │ DISCOVERY                                    [chevron]   │ │
│  │ Distance: 25km  Age: 22-35  Gender: All                │ │
│  │ Travel Cities: Tokyo, Barcelona  Crossed Paths: On     │ │
│  └─────────────────────────────────────────────────────────┘ │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │ NOTIFICATIONS                              [chevron]   │ │
│  │ Push: Likes, Matches, Messages, Plans  Email: Weekly   │ │
│  └─────────────────────────────────────────────────────────┘ │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │ PRIVACY                                      [chevron]   │ │
│  │ Profile: Visible  Distance: Approximate  Online: On    │ │
│  │ Blocked Users: 3                                         │ │
│  └─────────────────────────────────────────────────────────┘ │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │ SAFETY                                       [chevron]   │ │
│  │ Report History, Safety Center, Guidelines              │ │
│  └─────────────────────────────────────────────────────────┘ │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │ APPEARANCE                                   [chevron]   │ │
│  │ Theme: System  Text Size: Normal  Reduced Motion: Off  │ │
│  └─────────────────────────────────────────────────────────┘ │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │ DATA & LEGAL                                 [chevron]   │ │
│  │ Export Data, Download Photos, Cache, Policy, Terms     │ │
│  └─────────────────────────────────────────────────────────┘ │
│  ─────────────────────────────────────────────────────────  │
│  Version 2.9.3+23  •  Build fd68896  •  [Open Source]      │
└─────────────────────────────────────────────────────────────┘
```

---

## 4. State Management Architecture

### 4.1 Provider Split (from monolithic `weekendProvider`)

```dart
// Feature Providers (each manages its own domain)
final discoveryProvider = StateNotifierProvider<DiscoveryNotifier, DiscoveryState>((ref) {
  return DiscoveryNotifier(ref.watch(discoveryRepositoryProvider));
});

final matchesProvider = StateNotifierProvider<MatchesNotifier, MatchesState>((ref) {
  return MatchesNotifier(
    ref.watch(matchRepositoryProvider),
    ref.watch(messageRepositoryProvider),
  );
});

final chatProvider = StateNotifierProvider<ChatNotifier, ChatState>((ref) {
  return ChatNotifier(ref.watch(messageRepositoryProvider));
});

final profileProvider = StateNotifierProvider<ProfileNotifier, ProfileState>((ref) {
  return ProfileNotifier(
    ref.watch(profileRepositoryProvider),
    ref.watch(discoveryRepositoryProvider),
  );
});

final plansProvider = StateNotifierProvider<PlansNotifier, PlansState>((ref) {
  return PlansNotifier(ref.watch(planRepositoryProvider));
});

final notificationsProvider = StateNotifierProvider<NotificationsNotifier, NotificationsState>((ref) {
  return NotificationsNotifier(ref.watch(notificationRepositoryProvider));
});

// Cross-cutting Providers
final authStateProvider = StateNotifierProvider<AuthNotifier, WeekendAuthState>((ref) {
  return AuthNotifier(ref.watch(authRepositoryProvider));
});

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

final surgeProvider = StateNotifierProvider<SurgeNotifier, SurgeState>((ref) {
  return SurgeNotifier();
});

final vpnSecurityProvider = StateNotifierProvider<VpnSecurityNotifier, VpnSecurityState>((ref) {
  return VpnSecurityNotifier();
});
```

### 4.2 State Shapes

```dart
// DiscoveryState
class DiscoveryState {
  final List<UserProfile> deckProfiles;
  final List<UserProfile> nextBatch; // Preloaded
  final DiscoveryMode selectedMode;
  final SearchFilters filters;
  final LocationPreferences locationPrefs;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final bool reachedEnd;
  final Set<String> swipedInSession;
}

// MatchesState
class MatchesState {
  final List<MatchItem> matches;
  final List<ReceivedLike> receivedLikes;
  final bool isLoading;
  final bool isLoadingLikes;
  final String? error;
  final int unreadTotal;
}

// ChatState
class ChatState {
  final Map<String, List<ChatMessage>> conversations;
  final Map<String, bool> loadingStates;
  final Map<String, bool> sendingStates;
  final Map<String, int> unreadCounts;
  final String? activeConversationId;
  final bool isConnected; // Realtime status
}

// ProfileState
class ProfileState {
  final UserProfile? currentUser;
  final List<ProfilePhotoRecord> photos;
  final List<ProfilePrompt> prompts;
  final List<String> interests;
  final Map<String, bool> availability;
  final int completionPercentage;
  final bool isLoading;
  final bool isSaving;
  final String? error;
  final List<String> saveWarnings;
}
```

---

## 5. Realtime Architecture

### 5.1 Subscriptions (Per Session)

```
┌─────────────────────────────────────────────────────────────┐
│                    REALTIME SUBSCRIPTIONS                   │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  1. NOTIFICATIONS (1 per user)                              │
│     Table: notifications                                    │
│     Filter: user_id = current_user                          │
│     Events: INSERT                                          │
│     Handler: NotificationService.subscribeToNotifications() │
│                                                             │
│  2. MATCHES (1 per user)                                    │
│     RPC: get_matches_for_user (polling + trigger)          │
│     Events: MatchesProvider.refresh() on like/match        │
│                                                             │
│  3. CHAT MESSAGES (1 per active conversation)              │
│     Tables: conversations → messages                        │
│     Filter: conversation_id = active_match.conversationId  │
│     Events: INSERT, UPDATE (read receipts)                 │
│     Handler: MessageRepository.subscribeToMessages()       │
│                                                             │
│  4. LIKES (1 per user)                                      │
│     RPC: get_received_likes (polling on focus)             │
│     Events: LikesProvider.refresh() on tab focus           │
│                                                             │
│  5. PRESENCE (optional, per conversation)                  │
│     Channel: presence:conversation_{id}                     │
│     Events: JOIN, LEAVE, TYPING                             │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

### 5.2 Connection Management

```dart
class RealtimeManager {
  // Single RealtimeClient per app
  // Subscriptions tracked by key
  // Auto-reconnect with exponential backoff
  // Subscription cleanup on auth change / tab unmount
  
  // Connection states:
  // - CONNECTING → SUBSCRIBED → ACTIVE
  // - DISCONNECTED → RECONNECTING (max 5 attempts)
  // - FAILED → User notification + manual retry
}
```

---

## 6. Image Loading Pipeline

### 6.1 Progressive Loading Strategy

```
┌─────────────────────────────────────────────────────────────┐
│                    IMAGE LOADING PIPELINE                   │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  1. BLURHASH (Immediate - 24x16 encoded string)            │
│     • Stored in profile_photos.blurhash                    │
│     • ~50 bytes, renders instantly as placeholder          │
│     • CSS: blur(20px) + scale(1.1) → smooth transition     │
│                                                             │
│  2. THUMBNAIL (IntersectionObserver - 400px WebP, 60KB)    │
│     • Preloaded for next 3 cards in deck                   │
│     • Cached in MemoryImage + Disk (flutter_cache_manager) │
│     • Priority: visible card > next 2 cards                │
│                                                             │
│  3. FULL IMAGE (On demand - 1920px JPEG, 400KB)            │
│     • Loaded when: ProfileViewerSheet opens, Photo tap     │
│     • Progressive JPEG rendering                           │
│     • Cached separately from thumbnail                     │
│                                                             │
│  CACHE STRATEGY:                                            │
│  • Memory: 50MB limit (LRU)                                 │
│  • Disk: 200MB limit, 7-day TTL                            │
│  • Invalidation: On photo upload/delete/reorder            │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

### 6.2 Discovery Deck Optimization

```dart
class OptimizedSwipeDeck {
  // Preload strategy:
  // - Current card: Full image (if opened)
  // - Next 3 cards: Thumbnail + blurhash
  // - Next 10 cards: Blurhash only (metadata)
  
  // Widget recycling:
  // - 3 DiscoveryCard widgets max (current, next, next+1)
  // - Keyed by profile.id for state preservation
  // - Dispose images when recycled beyond preload window
  
  // Memory budget: ~30MB for deck images
}
```

---

## 7. Offline & Sync Architecture

### 7.1 Optimistic Actions Queue

```dart
class OfflineQueue {
  // Actions queued when offline:
  // - Like/Pass (swipeRight/swipeLeft)
  // - Message send
  // - Profile edits
  // - Plan join/leave
  // - Block/Report
  
  // Queue persisted to secure storage
  // Processed FIFO on reconnect
  // Conflicts resolved by server timestamp
  // User notified of failures via toast
}
```

### 7.2 Deck Caching

```dart
class DeckCache {
  // Cache last 20 profiles per mode
  // Key: "deck:{mode}:{userId}"
  // Value: List<UserProfile> + timestamp
  // TTL: 24 hours
  // Used for: Instant deck display, offline browsing
  // Refreshed on: Pull-to-refresh, mode change, filter change
}
```

---

## 8. Analytics Events

### 8.1 Core Events (Privacy-Safe)

```dart
enum AnalyticsEvent {
  // Onboarding
  onboarding_started,
  onboarding_step_completed(step: String),
  onboarding_completed(timeSeconds: int),
  
  // Authentication
  signup_started(method: 'email' | 'passkey'),
  signup_completed,
  signin_completed(method: 'email' | 'passkey' | 'magic_link'),
  
  // Discovery
  discovery_session_started(mode: DiscoveryMode),
  profile_viewed(profileId: String, source: 'deck' | 'likes' | 'search'),
  swipe_action(direction: 'left' | 'right' | 'super', profileId: String),
  match_created(matchId: String, initiation: 'me' | 'them'),
  
  // Messaging
  conversation_started(matchId: String),
  message_sent(type: 'text' | 'voice' | 'photo', length: int),
  message_translated(messageId: String, fromLang: String, toLang: String),
  voice_message_played(messageId: String, duration: int),
  
  // Profile
  profile_edit_started,
  profile_edit_completed(sectionsChanged: List<String>),
  photo_uploaded(count: Int),
  verification_started(type: 'photo' | 'video'),
  verification_completed(type: 'photo' | 'video'),
  
  // Social
  plan_created(category: String),
  plan_joined(planId: String),
  crossed_path_viewed(userId: String),
  
  // Safety
  user_blocked(targetId: String),
  user_reported(targetId: String, reason: String),
  safety_center_opened,
  
  // Settings
  discovery_filters_changed(filters: Map<String, dynamic>),
  theme_changed(mode: 'light' | 'dark' | 'system'),
  notification_preferences_changed,
  
  // Performance
  app_launch_time(ms: int),
  image_load_time(type: 'blurhash' | 'thumbnail' | 'full', ms: int),
  swipe_latency_ms(ms: int),
  message_send_latency_ms(ms: int),
}
```

---

## 9. Accessibility Checklist per Screen

| Screen | Labels | Contrast | Scaling | Motion | RTL | Focus | Live Region |
|--------|--------|----------|---------|--------|-----|-------|-------------|
| Splash | ✓ | ✓ | ✓ | ✓ | ✓ | - | - |
| Onboarding (all) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Auth screens | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Discover | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Explore | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Likes | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Chats | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Chat | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Profile Viewer | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Edit Profile | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Settings | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Safety Center | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Plans | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Match Celebration | ✓ | ✓ | ✓ | ✓ | ✓ | - | ✓ |

---

## 10. Device Compatibility Matrix

| Device Class | Width (dp) | Columns (Explore) | Deck Card Width | Font Scale Test |
|--------------|------------|-------------------|-----------------|-----------------|
| Compact | <360 | 1 (deck) / 2 (grid) | 320 | 1.0, 1.3, 1.5, 2.0 |
| Standard | 360-410 | 2 (deck) / 2 (grid) | 340 | 1.0, 1.3, 1.5, 2.0 |
| Large | >410 | 2 (deck) / 3 (grid) | 380 | 1.0, 1.3, 1.5, 2.0 |
| Tablet | >600 | 2 (deck) / 4 (grid) | 420 | 1.0, 1.3, 1.5, 2.0 |
| Foldable (open) | >840 | 3 (deck) / 5 (grid) | 480 | 1.0, 1.3, 1.5, 2.0 |

---

## 11. Launch Checklist

### 11.1 Pre-Launch (Code Complete)

- [ ] All 43 screens implemented and tested
- [ ] Design system components 100% covered
- [ ] Provider split complete, no monolithic state
- [ ] Realtime subscriptions managed correctly
- [ ] Image pipeline: blurhash → thumb → full
- [ ] Offline queue + deck caching working
- [ ] Analytics events firing correctly
- [ ] Accessibility audit passed (all screens)
- [ ] Device matrix tested (5 device classes × 2 themes)
- [ ] RTL tested (Arabic locale)
- [ ] Performance budgets met
- [ ] Security review passed
- [ ] Admin dashboard monitoring integrated

### 11.2 Staging Validation

- [ ] Staging environment deployed
- [ ] Integration tests passing (all 7 suites)
- [ ] RLS negative tests passing
- [ ] Load test: 2000 concurrent connections
- [ ] Real user testing (10 users, 1 week)
- [ ] Crash-free rate > 99.5%
- [ ] ANR rate < 0.1%

### 11.3 Production Release

- [ ] AAB built, signed, 16KB page-size verified
- [ ] Play Store listing updated (screenshots, privacy policy)
- [ ] Release notes published
- [ ] Admin dashboard: Release readiness = PASS
- [ ] Owner approval obtained
- [ ] Gradual rollout: 10% → 50% → 100%
- [ ] Monitoring active (crashes, ANR, latency)
- [ ] Rollback plan documented

---

**Document Version**: 1.0
**Status**: Architecture Complete - Ready for Implementation
**Next**: Begin Phase 3 - Foundation Build (Theme, Widgets, Routing, Providers)