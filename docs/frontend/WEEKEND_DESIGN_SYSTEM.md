# Weekend Design System

**Project**: Weekend Complete Frontend Replacement
**Date**: 2026-12-08
**Version**: 2.0 (New Design System)

---

## 1. Design Philosophy

### 1.1 Core Principles

| Principle | Description | Implementation |
|-----------|-------------|----------------|
| **Clarity Over Cleverness** | Every element has a clear purpose; no decorative noise | Minimal chrome, generous whitespace, semantic hierarchy |
| **Trust Through Transparency** | Visual honesty - no blurred placeholders, fake indicators | Real photos, real names, real distances, real activity |
| **Fluid & Responsive** | 60fps interactions, instant feedback, predictive loading | Preload next 3 cards, optimistic UI, haptic feedback |
| **Inclusive by Default** | Accessibility not an afterthought | WCAG AA, text scaling, screen readers, haptics, reduced motion |
| **Global First** | Works equally well in Tokyo, São Paulo, Lagos | RTL support, localized prompts, cultural neutrality |
| **Privacy Visible** | Privacy controls prominent, not buried | Verification badges, distance approx, block sync indicator |

### 1.2 Visual Direction

**Inspired by**: Tinder's kinetic energy + Bumpy's international warmth + Weekend's own "brighter weekends" brand

**Mood**: Optimistic, trustworthy, premium but approachable
- Coral→Violet gradient as brand signature (not everywhere)
- Deep midnight violet / warm cream backgrounds
- Glass morphism for depth without heaviness
- Sharp, readable typography (Roboto + display variants)
- Meaningful motion: swipe = physics, tap = spring, load = shimmer

---

## 2. Design Tokens

### 2.1 Color System

#### Brand Colors
```dart
// Primary: Coral to Violet gradient (the "Weekend Ribbon")
static const Color sunsetCoral = Color(0xFFFF4B72);      // Primary action
static const Color sunsetCoralDark = Color(0xFFE0385D);  // Pressed
static const Color coralDeep = Color(0xFFD92F58);        // Dark mode primary
static const Color goldenPeach = Color(0xFFFF9966);      // Tertiary/warmth
static const Color violet = Color(0xFF8B5CF6);           // Secondary
static const Color violetDeep = Color(0xFF6D3FD1);       // Secondary dark

// Semantic Status Colors
static const Color errorRed = Color(0xFFE5484D);         // Destructive
static const Color successGreen = Color(0xFF2E9E6B);     // Success/verified
static const Color warningAmber = Color(0xFFD98324);     // Warning/caution
static const Color onlineGreen = Color(0xFF6FD08C);      // Presence/verified
```

#### Light Theme Surface Scale
```dart
static const Color lightBackground = Color(0xFFF8F4F1);        // App background
static const Color lightBackgroundAlt = Color(0xFFFFF9F5);     // Elevated surfaces
static const Color lightSurface = Color(0xFFFFFFFF);           // Cards, sheets
static const Color lightSurfaceVariant = Color(0xFFF3E9E4);    // Input fills
static const Color lightOnBackground = Color(0xFF211A20);      // Primary text
static const Color lightOnSurface = Color(0xFF211A20);         // On-surface text
static const Color lightOnSurfaceVariant = Color(0xFF6E5E68);  // Secondary text
static const Color lightOutline = Color(0xFFB9A7A0);           // Borders
static const Color lightOutlineVariant = Color(0xFFE4D5CE);    // Subtle borders
```

#### Dark Theme Surface Scale
```dart
static const Color darkBackground = Color(0xFF0B0714);           // App background
static const Color darkBackgroundAlt = Color(0xFF130B20);        // Elevated
static const Color darkSurface = Color(0xFF171024);              // Cards, sheets
static const Color darkSurfaceVariant = Color(0xFF241A34);       // Input fills
static const Color darkOnBackground = Color(0xFFF7F1FB);         // Primary text
static const Color darkOnSurface = Color(0xFFF7F1FB);            // On-surface text
static const Color darkOnSurfaceVariant = Color(0xFFC9BBD5);     // Secondary text
static const Color darkOutline = Color(0xFF7E7088);              // Borders
static const Color darkOutlineVariant = Color(0xFF3A2D48);       // Subtle borders
```

#### Glass Morphism Tokens
```dart
// Dark mode glass
static const double glassAlphaDark = 0.16;
static const double glassBorderAlphaDark = 0.16;

// Light mode glass (more opaque for readability)
static const double glassAlphaLight = 0.62;
static const double glassBorderAlphaLight = 0.07;

static const double blurSigmaStandard = 18;
static const double blurSigmaSubtle = 10;
static const double blurSigmaStrong = 26;
static const double blurSigmaNavBar = 22;
```

### 2.2 Typography Scale

```dart
// Display (Marketing/Headers)
displayLarge:   54px / w700 / -1.4ls / 1.05h  // Splash logo
displayMedium:  42px / w700 / -1.0ls / 1.08h  // Onboarding titles
displaySmall:   34px / w700 / -0.7ls / 1.12h  // Screen titles

// Headline (Section headers)
headlineLarge:  30px / w700 / -0.6ls / 1.16h  // Profile name
headlineMedium: 25px / w700 / -0.4ls / 1.20h  // Section headers
headlineSmall:  21px / w700 / -0.2ls / 1.24h  // Card titles

// Title (UI elements)
titleLarge:     20px / w700 / 1.25h           // Button labels, tabs
titleMedium:    16px / w600 / 1.30h           // List items, chips
titleSmall:     14px / w600 / 1.30h           // Captions, badges

// Body (Reading text)
bodyLarge:      16px / w400 / 1.50h           // Bios, messages
bodyMedium:     14px / w400 / 1.48h           // Standard UI text
bodySmall:      12px / w400 / 1.42h           // Metadata, timestamps

// Label (Interactive)
labelLarge:     15px / w600 / 1.20h           // Primary buttons
labelMedium:    12px / w600 / 1.20h           // Secondary buttons
labelSmall:     11px / w500 / 1.18h           // Chips, tabs
```

**Font Family**: Roboto (system fallback: San Francisco / Roboto)
**Display Variants**: Roboto Flex for headline weights (variable font)

### 2.3 Spacing System

```dart
static const double xxs = 2;   // Micro gaps
static const double xs = 4;    // Icon-text gaps
static const double sm = 8;    // Compact padding
static const double md = 12;   // Standard padding
static const double lg = 16;   // Screen margins
static const double xl = 20;   // Section gaps
static const double xxl = 24;  // Major sections
static const double xxxl = 32; // Page sections
static const double huge = 48; // Hero spacing
```

**Grid**: 4px baseline grid (all values multiples of 4)

### 2.4 Border Radius

```dart
static const double xs = 8;      // Chips, badges
static const double sm = 12;     // Buttons, inputs
static const double md = 16;     // Cards, sheets
static const double lg = 20;     // Large cards, dialogs
static const double xl = 26;     // Hero cards, bottom sheets
static const double pill = 999;  // Pills, avatar, FAB
```

### 2.5 Elevation & Shadows

```dart
// Layer 1: Floating above glass (cards, buttons)
elevation1: BoxShadow(
  color: Colors.black.withValues(alpha: 0.08),
  blurRadius: 12, offset: Offset(0, 4),
)

// Layer 2: Modals, sheets, dropdowns
elevation2: BoxShadow(
  color: Colors.black.withValues(alpha: 0.12),
  blurRadius: 24, offset: Offset(0, 8),
)

// Layer 3: Overlays, dialogs
elevation3: BoxShadow(
  color: Colors.black.withValues(alpha: 0.20),
  blurRadius: 32, offset: Offset(0, 16),
)

// Dark mode variants use higher alpha
```

### 2.6 Motion Tokens

```dart
static const Duration instant = Duration(milliseconds: 0);    // State changes
static const Duration quick = Duration(milliseconds: 140);    // Tap, hover
static const Duration standard = Duration(milliseconds: 240); // Navigation, sheets
static const Duration gentle = Duration(milliseconds: 380);   // Hero, onboarding
static const Duration leisurely = Duration(milliseconds: 500); // Celebrations

static const Curve curve = Curves.easeOutCubic;               // Default
static const Curve curveSpring = Curves.elasticOut;           // Celebrations
static const Curve curveSharp = Curves.easeInOutCubic;        // Modal enter/exit
```

### 2.7 Breakpoints (Responsive)

```dart
static const double bpCompact = 360;   // Small phones (<360dp width)
static const double bpStandard = 410;  // Standard phones (360-410dp)
static const double bpLarge = 480;     // Large phones/Foldables (>410dp)
static const double bpTablet = 600;    // Tablets (landscape phones)
```

**Note**: Use `MediaQuery.sizeOf(context).width` for adaptive layouts, not device classification.

### 2.8 Component Sizing

```dart
// Touch Targets (Material 3 minimum 48x48)
static const double touchTargetMin = 48;
static const double touchTargetComfortable = 52;
static const double touchTargetLarge = 56;

// Input Heights
static const double inputHeight = 56;
static const double inputHeightCompact = 48;

// Button Heights
static const double buttonHeight = 52;
static const double buttonHeightLarge = 56;

// Card Dimensions
static const double discoveryCardWidth = 340;  // Max width
static const double discoveryCardAspectRatio = 0.68;  // ~16:23.5
static const double profilePhotoAspectRatio = 0.75;   // 3:4 portrait

// Avatar Sizes
static const double avatarXS = 24;
static const double avatarSM = 32;
static const double avatarMD = 40;
static const double avatarLG = 56;
static const double avatarXL = 80;
static const double avatarHero = 120;
```

---

## 3. Component Library

### 3.1 Core Components (Atoms)

#### `WeekendButton` - Primary Actions
```dart
// Variants: primary, secondary, outline, ghost, destructive
// Sizes: sm (40h), md (52h), lg (56h)
// States: default, pressed, loading, disabled
// Features: haptic on tap, ripple, gradient primary, icon support
```

#### `WeekendIconButton` - Icon Actions
```dart
// 48x48 touch target minimum
// Variants: tinted, glass, solid
// Semantic label required
```

#### `WeekendChip` - Filters, Tags, Status
```dart
// Variants: filter (selectable), input (removable), status (info)
// Sizes: sm, md
// Leading/trailing icons
```

#### `WeekendTextField` - Input
```dart
// States: default, focused, error, disabled, filled
// Leading/trailing icons, counter, helper text
// Glass fill by default
```

#### `WeekendAvatar` - User Representation
```dart
// Sizes: xs(24) sm(32) md(40) lg(56) xl(80) hero(120)
// States: image, initials, placeholder, verification badge overlay
// Stackable for groups
```

#### `WeekendBadge` - Status Indicators
```dart
// Variants: verified (green), spotlight (amber), new (coral), online (green dot)
// Sizes: dot(8), sm(16), md(24)
// Position: top-right overlay, inline
```

### 3.2 Composite Components (Molecules)

#### `DiscoveryCard` - Profile Discovery
```dart
// Structure:
// - Full-bleed photo (aspect 0.68)
// - Gradient scrim (bottom 40%)
// - Name/Age/Verification badge (left)
// - Distance/Online status (right)
// - Bio snippet (2 lines, expandable)
// - Interest chips (max 3, +N overflow)
// - Relationship intent pill
// - Prompt preview (1, expandable)
// - Swipe action zone (bottom 80px transparent)

// Interactions:
// - Tap photo → ProfileViewerSheet
// - Tap bio/prompts → expand inline
// - Swipe L/R/Pass → haptic + animation
// - Long press → Super Like preview
```

#### `SwipeActionBar` - Discovery Actions
```dart
// Layout: [Pass] [Super Like] [Like] (equal width)
// Variants: standard, compact (tablet)
// Features: haptic on press, icon + label, loading state
// Accessibility: semantic labels, VoiceOver actions
```

#### `ProfileViewerSheet` - Full Profile
```dart
// DraggableScrollableSheet (0.5 - 0.92)
// Sections: Photo Gallery → About → Prompts → Interests → Lifestyle → Trust
// Photo Gallery: Horizontal pager, full-screen tap, zoom
// Actions: Like, Pass, Super Like, Share, Report, Block
```

#### `ChatMessageBubble` - Message Display
```dart
// Variants: sent, received, system, date separator
// Features:
// - Text + translated text (collapsible)
// - Risk flags (received only, amber)
// - Voice message: waveform + play/pause + transcription
// - Photo attachment: preview + full-screen
// - Time + read receipt (sent)
// - Long press: reply, copy, translate, report
```

#### `ChatComposer` - Message Input
```dart
// Layout: [Attach] [TextField] [Voice] [Send]
// States: empty, typing, recording voice, sending
// Features: auto-grow (max 5 lines), char counter, quick replies
// Voice: hold to record, slide to cancel, transcription preview
```

#### `MatchCelebration` - Match Moment
```dart
// Full-screen overlay, not dialog
// Animation: Confetti + scale + glow → "It's a Match!" → Both photos → Actions
// Actions: [Send Message] [Keep Swiping] [View Profile]
// Haptic: Success pattern (double tap)
// Accessibility: Announce "Match with [Name]", reduce motion option
```

#### `NotificationTile` - Notification Centre
```dart
// Variants: like, match, message, system, safety
// Layout: Icon + Title + Body + Time + Action
// States: unread (accent left border), read, dismissed
// Actions: Navigate to target, mark read, dismiss
```

#### `FilterSheet` - Discovery Filters
```dart
// Modal bottom sheet (scrollable)
// Sections: Distance, Age, Gender, Relationship Intent, Interests, Languages, Lifestyle
// Each: Chips (multi-select) or Range slider (distance/age)
// Actions: [Clear All] [Apply] (sticky bottom)
// Persistence: Saved to user_settings RPC
```

#### `ProfileCompletionCard` - Onboarding Progress
```dart
// Progress ring (0-100%)
// Sections: Photos (3 min), Bio, Prompts (2), Interests (3), Verification
// Each: Status icon + label + action button
// Gamified: "Add 2 more interests to unlock Global mode"
```

### 3.3 Screen-Level Components (Organisms)

#### `WeekendAppShell` - Root Layout
```dart
// Structure:
// - WeekendAtmosphere (gradient backdrop)
// - IndexedStack (5 tabs, stateful)
// - WeekendBottomNavigation (glass)
// - Floating: Location banner, Surge banner, Match celebration
// - Overlay: VPN gate, Biometric gate (inside MaterialApp.builder)
```

#### `WeekendBottomNavigation` - Primary Navigation
```dart
// 5 tabs: Discover, Explore, Likes, Chats, Profile
// Glass plate with blur (22 sigma)
// Active: coral icon + label, Inactive: outline icon + muted label
// Badge: Chats (unread count), Likes (new count)
// Haptic on tab change
// Semantics: "Tab 1 of 5, Discover, selected"
```

#### `WeekendTopAppBar` - Screen Headers
```dart
// Variants: transparent (discovery), glass (sheets), solid (settings)
// Leading: Back/Close/Menu
// Title: Screen name or user name (chat)
// Actions: Contextual (filter, more, video call)
// Scroll behavior: Collapse/expand, pinned actions
```

#### `WeekendGlassSheet` - Bottom Sheets
```dart
// Variants: standard, scrollable, full-screen
// Drag handle, safe area, backdrop blur
// Header: Title + optional subtitle + close
// Content: Scrollable, sticky actions at bottom
```

#### `WeekendDialog` - Confirmations
```dart
// Variants: info, confirm, destructive, celebration
// Glass strong (26 sigma), max-width 460
// Icon + Title + Content + Actions (max 2)
// Focus trap, barrier dismissible (except destructive)
```

---

## 4. Screen Specifications

### 4.1 Onboarding Flow

```
1. Splash (1.5s) → WeekendLogo + tagline + shimmer
2. Welcome → "Make every weekend brighter" + [Get Started]
3. Age Gate → Date picker (18+), server-validated
4. Gender → Chips (Man, Woman, Non-binary, Prefer not to say)
5. Interest → Chips (Dating, Long-term, Friends, Dating+Plans)
6. Photos → Camera/Gallery, 3 minimum, drag reorder, primary badge
7. Location → Permission + City search (geocoding)
8. Verification Nudge → "Verify your photos for more matches" [Later] [Verify Now]
9. Home → Discover tab active
```

**State Persistence**: Each step saves to Supabase (signup wizard metadata)

### 4.2 Discover Screen (Primary Tab)

```
AppBar: Transparent, WeekendLogo (left), Filter (right)
Surge Banner: Glass, "Swipe Surge active in [City]" (conditional)
Mode Tabs: Horizontal scroll, 5 modes, instant switch
  [For You] [Nearby] [Global] [Travel] [Crossed Paths]
Swipe Deck: IndexedStack of 3 cards (current, next, next+1)
  Card: DiscoveryCard (full-bleed photo, gradient scrim)
  Actions: Swipe L/R, Tap expand, Long press Super Like
Empty State: "No profiles right now" + [Adjust Filters] [Rediscover]
Bottom: SwipeActionBar (Pass, Super Like, Like)
```

**Performance**: Preload next 3 profile photos (thumbnails), recycle card widgets

### 4.3 Explore Screen (International Tab)

```
AppBar: Transparent, "Explore" title, Globe icon
Header: Current mode badge (Global/Travel/Crossed Paths)
Travel Bar: [Add City] + saved city chips (horizontal scroll)
Mode Selector: Segmented control [Global] [Travel] [Crossed Paths]
Content: DiscoveryCard grid (2 col compact, 3 col large) OR swipe deck
Filters: Same FilterSheet as Discover
Empty: "No one in [City] yet" + [Browse Global] [Save City]
```

### 4.4 Likes Screen

```
AppBar: "Likes" + count badge
Tabs: [For You] [Priority] (priority = standout + priority weight)
List: ReceivedLikeCard (profile preview + note + priority badge)
  Tap → ProfileViewerSheet with [Match] [Pass] actions
Empty: "No likes yet" + illustration
Pull-to-refresh: Real-time sync
Realtime: New likes appear at top with animation
```

### 4.5 Chats Screen (Matches + Messages)

```
AppBar: "Chats" + unread badge
List: MatchCard (avatar, name, last message, time, unread badge, initiation chip)
  Initiation chips: "Your turn" (tertiary), "Waiting for..." (muted), "Expired" (error)
  Tap → ChatScreen
  Long press → [Unmatch] [Block] [Report] [Mute]
Empty: "No matches yet" + [Start Discovering]
Floating: [New Message] (FAB - future: message requests)
```

### 4.6 Chat Screen

```
AppBar: Glass, Avatar + Name + "Last message: [time]", Actions: [Date Ideas] [Icebreaker] [More]
Messages: ListView.builder (reverse), ChatMessageBubble
  Date separators: "Today", "Yesterday", "Jan 15"
  Auto-scroll to bottom on new message
  Pull up: Load older messages (pagination 50)
Composer: ChatComposer (attach, text, voice, send)
  Voice: Hold mic → waveform → release to send / slide left to cancel
  Translate: Tap "Translate" on received → inline translation cached
  Risk flags: "Flagged: url_present · money_request" (amber, received only)
Keyboard: Adjusts bottom inset, composer stays above
```

### 4.7 Profile Screen (Own Profile)

```
AppBar: Transparent, "Profile", Actions: [Edit] [Settings]
Header: Hero photo (full-width, 300h) + Gradient scrim
  Overlay: Avatar (80) + Name + Age + Verification badge + Trust score
  Primary photo indicator (1/5)
Tabs: [Photos] [About] [Prompts] [Interests] [Lifestyle] [Availability]
  Photos: Grid (3 col), drag reorder, primary badge, delete
  About: Bio, Occupation, Education, Music, Ideal Weekend
  Prompts: Q&A cards (expandable)
  Interests: Chip wall (categorized)
  Lifestyle: Smoking, Drinking, Exercise, Pets, Children, Height
  Availability: Weekend calendar (Mon-Sun, morning/afternoon/evening)
Completion: ProfileCompletionCard (sticky bottom on scroll)
Actions: [Share Profile] [QR Invite] [Safety Center]
```

### 4.8 Edit Profile Screen

```
AppBar: "Edit Profile", [Cancel] [Save] (enabled when dirty)
Sections (collapsible):
  1. Photos: Gallery + Camera, drag reorder, primary star, min 3
  2. Basics: Name, Gender, Date of Birth (server-validated 18+), City
  3. Bio: TextArea (500 chars, social media detection)
  4. Details: Occupation, Education, Music, Ideal Weekend
  5. Prompts: Add/Edit/Delete (max 3, from catalogue)
  6. Interests: Search + Chips (categorized, max 10)
  7. Languages: Search + Chips (max 5)
  8. Lifestyle: Selectors (Smoking, Drinking, Exercise, Pets, Children, Height)
  9. Availability: Weekend grid (7 days × 3 slots)
Save: Validates all → ProfileRepository.updateProfile() → Warnings toast → Refresh
```

### 4.9 Settings Screen

```
AppBar: "Settings"
Sections:
  Account: Email, Password, Passkeys, 2FA, Delete Account
  Discovery: Distance, Age, Gender, Travel Cities, Crossed Paths
  Notifications: Push types, Email digest, Sound/Vibration
  Privacy: Profile visibility, Show distance, Online status, Blocked users
  Safety: Report history, Block list, Safety Center, Guidelines
  Appearance: Theme (Light/Dark/System), Text size, Reduced motion
  Data: Export data, Download photos, Cache management
  Legal: Privacy Policy, Terms, Licenses, Open Source
  About: Version, Build, Acknowledgements
Each: Navigation to sub-screen, toggle switches persist to user_settings
```

### 4.10 Safety Center Screen

```
AppBar: "Safety Center"
Sections:
  1. Quick Actions: [Block User] [Report User] [Emergency Help]
  2. Your Safety: Blocked users list, Report history, Verification status
  3. Tools: Photo verification, Video verification, Location privacy
  4. Guidelines: Community guidelines, Dating safety tips, Scam awareness
  5. Resources: Country-aware emergency numbers, Embassy contacts, Help lines
  6. Support: Contact us, FAQ, Data request, Account deletion
Style: Cards with icons, clear hierarchy, high contrast
```

---

## 5. Interaction Patterns

### 5.1 Swipe Gestures

| Gesture | Action | Feedback | Physics |
|---------|--------|----------|---------|
| Drag horizontal | Preview action (Pass/Like/Super Like) | Card rotates ±15°, opacity trail | Spring (stiffness 200, damping 20) |
| Release > threshold | Commit action | Card flies off, haptic success | Fling velocity > 700px/s |
| Release < threshold | Return to center | Card springs back | Spring (stiffness 300, damping 25) |
| Long press (500ms) | Super Like preview | Card lifts, glow, haptic heavy | Scale 1.02, glow pulse |
| Tap photo | ProfileViewerSheet | Sheet slides up | Standard (240ms) |
| Tap bio/prompt | Inline expand | Fade + slide down | Quick (140ms) |

### 5.2 Navigation Transitions

| Transition | Duration | Curve | Shared Elements |
|------------|----------|-------|-----------------|
| Tab switch | 0ms (IndexedStack) | - | None (stateful) |
| Push (detail) | 240ms | easeOutCubic | Hero: photo, avatar |
| Bottom sheet | 240ms | easeOutCubic | Drag handle |
| Dialog | 200ms | easeOutCubic | None |
| Match celebration | 380ms | elasticOut | Confetti, photos |
| Deep link | 300ms | easeOutCubic | Target screen |

### 5.3 Loading States

| Context | Pattern | Duration Before Showing |
|---------|---------|-------------------------|
| First app load | Splash + shimmer logo | 0ms |
| Tab content | Skeleton (card shapes) | 100ms |
| Image load | Blurhash → Thumbnail → Full | 0ms (progressive) |
| Message send | Optimistic + spinner on send btn | 0ms |
| Profile save | Button loading + toast | 0ms |
| Search/filter | Inline shimmer in results | 150ms |
| Pull-to-refresh | Spinner in header | 0ms |

### 5.4 Error States

| Error Type | User Message | Recovery Action |
|------------|--------------|-----------------|
| Network offline | "You're offline. Changes will sync when reconnected." | Auto-retry queue |
| Auth expired | "Session expired. Please sign in again." | Navigate to auth |
| Photo upload failed | "Photo couldn't upload. Check connection." | Retry button |
| Match failed | "Couldn't create match. Try again." | Restore card |
| Message failed | "Message not sent. Tap to retry." | Inline retry on bubble |
| Verification failed | "Verification couldn't complete. Try again." | Restart flow |
| Server error | "Something went wrong. Please try again." | Generic retry |

---

## 6. Accessibility Specification

### 6.1 Semantic Requirements

- **All interactive elements**: `Semantics(label: "...", button: true/false, selected: true/false)`
- **Images**: `semanticLabel` describing content (not "photo")
- **Live regions**: `Semantics(liveRegion: true)` for toasts, match announcements
- **Reading order**: Logical top-to-bottom, left-to-right (RTL aware)
- **Focus order**: `FocusTraversalGroup` for cards, `FocusTraversalOrder` for forms

### 6.2 Contrast & Scaling

- **Minimum contrast**: 4.5:1 (AA) for all text, 3:1 for large text (18pt+)
- **Non-text contrast**: 3:1 for icons, borders, focus indicators
- **Text scaling**: Support up to 200% (3.0 textScaleFactor) without overflow
- **Touch targets**: Minimum 48x48dp, comfortable 52x52dp

### 6.3 Motion & Haptics

- **Reduced motion**: `MediaQuery.disableAnimations` respected - instant transitions
- **Haptic feedback**: Light (tap), Medium (swipe commit), Heavy (match, error)
- **Audio cues**: Optional, respect system volume, not required for info

### 6.4 Screen Reader Testing

- **TalkBack (Android)**: All flows navigable, labels meaningful
- **VoiceOver (iOS)**: Rotor navigation, custom actions on cards
- **Switch Control**: All targets reachable, grouping logical

---

## 7. Dark/Light Theme Implementation

### 7.1 Theme Switching

```dart
// ThemeMode: light / dark / system
// Persisted in SharedPreferences
// Applied before first frame (main.dart)
// Animated: Theme.of(context).themeAnimationDuration (240ms)
```

### 7.2 Color Adaptation Rules

| Element | Light | Dark | Rule |
|---------|-------|------|------|
| App background | Cream (F8F4F1) | Midnight (0B0714) | Brand warmth preserved |
| Card surface | White (FFFFFF) | Dark violet (171024) | Elevated from background |
| Glass fill | 62% white | 16% white | Readability first |
| Primary text | Dark charcoal (211A20) | Warm white (F7F1FB) | Not pure black/white |
| Secondary text | Muted (6E5E68) | Muted violet (C9BBD5) | Brand tint in dark |
| Primary action | CoralDeep (D92F58) | SunsetCoral (FF4B72) | Vibrant in dark |
| Borders | Warm gray (E4D5CE) | Violet gray (3A2D48) | Subtle, not harsh |

### 7.3 Image Handling

- **Photos**: Same URLs, let device brightness handle
- **Illustrations**: Separate light/dark assets (SVG with currentColor)
- **Logo**: Single WebP with transparency, glow adapts to theme
- **Blurhash**: Same placeholder, CSS filter for theme

---

## 8. Internationalization (i18n)

### 8.1 Text Direction

- **LTR default**: English, Spanish, French, German, Portuguese, etc.
- **RTL support**: Arabic, Hebrew, Persian, Urdu
- **Implementation**: `Directionality.of(context)`, `TextDirection.rtl` for RTL locales
- **Layout**: Mirror horizontal padding, margins, icon order, swipe directions

### 8.2 Localization Keys Structure

```
app/
  onboarding/
    welcome_title, welcome_subtitle, get_started
    age_gate_title, age_gate_subtitle, continue
    gender_title, gender_man, gender_woman, ...
  discovery/
    mode_for_you, mode_nearby, mode_global, mode_travel, mode_crossed_paths
    filter_button, adjust_filters, rediscover
    swipe_pass, swipe_super_like, swipe_like
  profile/
    edit_profile, photos, bio, prompts, interests, lifestyle, availability
    verification_needed, verify_now, verified
  chat/
    type_message, send, voice_message, translate, attach_photo
    match_celebration, start_chatting, keep_swiping
  settings/
    account, discovery, notifications, privacy, safety, appearance, data, legal
  safety/
    block_user, report_user, emergency_help, guidelines, resources
```

### 8.3 Date/Number Formatting

- **Dates**: `Intl.DateFormat` with locale (MMM d, yyyy / d MMM yyyy)
- **Distance**: Metric (km/m) default, Imperial (mi/ft) for US/UK
- **Numbers**: Locale-aware grouping (1,000 vs 1.000 vs 1 000)

---

## 9. Asset Pipeline

### 9.1 Icons

- **Source**: Material Symbols (variable font) + Custom Weekend icons
- **Format**: SVG → Flutter `IconData` (tree-shaken)
- **Weights**: 400 (outlined), 500 (filled), 600 (sharp)
- **Custom**: Weekend logo mark, verification badge, trust icons

### 9.2 Illustrations

- **Source**: Custom Weekend illustrations (Figma → SVG)
- **Format**: SVG (scalable) + WebP fallbacks
- **Themes**: Light/Dark variants (stroke/fill color via currentColor)
- **States**: Empty, Error, Success, Celebration, Offline

### 9.3 Photos

- **Upload**: JPEG (85% quality), max 1920px longest edge
- **Thumbnails**: WebP (75%), 400px longest edge, blurhash (24x16)
- **Delivery**: Signed URLs (1hr TTL), CDN cached
- **Progressive**: Blurhash → Thumbnail → Full (IntersectionObserver)

### 9.4 Video

- **Onboarding clips**: MP4 (H.264), 720p, <5MB each, 15s max
- **Compression**: `tool/compress_videos.py` (SSIM > 0.95)
- **Playback**: `video_player`, muted, loop, preload metadata

---

## 10. Component Test Matrix

### 10.1 Theme × Device × State Coverage

| Component | Light/Compact | Light/Standard | Light/Large | Dark/Compact | Dark/Standard | Dark/Large |
|-----------|---------------|----------------|-------------|--------------|---------------|------------|
| DiscoveryCard | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| SwipeActionBar | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| ChatMessageBubble | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| ChatComposer | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| ProfileViewerSheet | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| FilterSheet | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| MatchCelebration | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| WeekendBottomNavigation | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| WeekendButton (all variants) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| WeekendTextField | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

**Total combinations**: 2 themes × 3 device sizes × 4 states (loading, success, empty, error) = 24 per screen
**Automated**: Golden tests for all 24 combinations per component

### 10.2 Accessibility Test Matrix

| Component | Screen Reader | 200% Text | Reduced Motion | High Contrast | RTL |
|-----------|---------------|-----------|----------------|---------------|-----|
| DiscoveryCard | ✓ | ✓ | ✓ | ✓ | ✓ |
| SwipeActionBar | ✓ | ✓ | ✓ | ✓ | ✓ |
| ChatMessageBubble | ✓ | ✓ | ✓ | ✓ | ✓ |
| ChatComposer | ✓ | ✓ | ✓ | ✓ | ✓ |
| ProfileViewerSheet | ✓ | ✓ | ✓ | ✓ | ✓ |
| FilterSheet | ✓ | ✓ | ✓ | ✓ | ✓ |
| MatchCelebration | ✓ | ✓ | ✓ | ✓ | ✓ |

---

## 11. Implementation Checklist

### Phase 1: Tokens & Primitives
- [ ] ColorScheme (light/dark) with all semantic colors
- [ ] TextTheme with full scale
- [ ] Spacing, Radius, Motion constants
- [ ] Breakpoint helpers
- [ ] Glass morphism utilities

### Phase 2: Atoms
- [ ] WeekendButton (4 variants, 3 sizes, states)
- [ ] WeekendIconButton (3 variants)
- [ ] WeekendChip (3 variants)
- [ ] WeekendTextField (states, icons)
- [ ] WeekendAvatar (6 sizes, states)
- [ ] WeekendBadge (3 variants)

### Phase 3: Molecules
- [ ] DiscoveryCard (full spec)
- [ ] SwipeActionBar (haptics, accessibility)
- [ ] ProfileViewerSheet (draggable, sections)
- [ ] ChatMessageBubble (all variants)
- [ ] ChatComposer (voice, translate, attach)
- [ ] MatchCelebration (animation, haptics)
- [ ] NotificationTile (variants)
- [ ] FilterSheet (sections, persistence)
- [ ] ProfileCompletionCard (progress, actions)

### Phase 4: Organisms
- [ ] WeekendAppShell (atmosphere, indexed stack)
- [ ] WeekendBottomNavigation (glass, badges, haptics)
- [ ] WeekendTopAppBar (variants, scroll)
- [ ] WeekendGlassSheet (sizes, drag handle)
- [ ] WeekendDialog (variants, focus trap)

### Phase 5: Screens
- [ ] Onboarding flow (8 steps)
- [ ] Discover (deck, modes, filters)
- [ ] Explore (travel, global, crossed paths)
- [ ] Likes (priority, realtime)
- [ ] Chats (matches, initiation chips)
- [ ] Chat (realtime, translate, voice)
- [ ] Profile (hero, tabs, completion)
- [ ] Edit Profile (9 sections, validation)
- [ ] Settings (7 sections)
- [ ] Safety Center (6 sections)

### Phase 6: Integration
- [ ] Theme provider integration
- [ ] Router integration
- [ ] Provider integration (split weekendProvider)
- [ ] Realtime subscriptions
- [ ] Image loading pipeline (blurhash → thumb → full)
- [ ] Offline queue
- [ ] Analytics events

### Phase 7: Quality
- [ ] Golden tests (24 combinations × 10 components)
- [ ] Accessibility audit (all screens)
- [ ] Performance profiling (devtools)
- [ ] Device testing (3 sizes × 2 themes)
- [ ] RTL testing (Arabic)
- [ ] Load testing (1000 profiles)

---

## 12. Handoff Notes for Engineers

### Naming Conventions
- **Files**: `snake_case.dart` (e.g., `discovery_card.dart`)
- **Classes**: `PascalCase` (e.g., `DiscoveryCard`)
- **Widgets**: `PascalCase` + `Widget` suffix optional
- **Constants**: `lowerCamelCase` (e.g., `spacingMd`)
- **Private**: `_lowerCamelCase`

### Code Organization
```
lib/
  theme/
    app_theme.dart          # ColorScheme, TextTheme, ThemeData
    tokens.dart             # Spacing, Radius, Motion, Breakpoints
    glass.dart              # Glass morphism utilities
  widgets/
    atoms/
      weekend_button.dart
      weekend_icon_button.dart
      weekend_chip.dart
      weekend_text_field.dart
      weekend_avatar.dart
      weekend_badge.dart
    molecules/
      discovery_card.dart
      swipe_action_bar.dart
      profile_viewer_sheet.dart
      chat_message_bubble.dart
      chat_composer.dart
      match_celebration.dart
      notification_tile.dart
      filter_sheet.dart
      profile_completion_card.dart
    organisms/
      weekend_app_shell.dart
      weekend_bottom_navigation.dart
      weekend_top_app_bar.dart
      weekend_glass_sheet.dart
      weekend_dialog.dart
  screens/                  # Feature screens (organized by feature)
```

### Performance Budgets
- **Frame build**: <16ms (60fps), <8ms (120fps)
- **Image decode**: Off main thread (flutter_image_compress)
- **List scrolling**: 0 jank frames (const widgets, RepaintBoundary)
- **Navigation**: <200ms tab switch, <300ms push
- **Memory**: <150MB steady state, <200MB peak

### Debugging Helpers
- `WeekendDebugOverlay` - Show grid, spacings, touch targets
- `WeekendPerformanceMonitor` - Frame timing, image cache stats
- `WeekendAccessibilityInspector` - Semantics tree, contrast check

---

**Document Version**: 2.0
**Status**: Ready for Implementation
**Next**: Create `PRODUCT_AND_DESIGN_ARCHITECTURE.md` with IA, wireframes, user journeys