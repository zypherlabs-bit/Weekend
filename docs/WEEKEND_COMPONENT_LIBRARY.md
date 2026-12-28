# Weekend Component Library

**Date:** 2026-12-08  
**Status:** Phase 3 Foundation Build — Complete

---

## Overview

This document catalogs the reusable UI components built during Phase 3 of the Weekend frontend rebuild. All components consume central design tokens from `lib/core/theme/` and follow the Weekend design system specified in `docs/WEEKEND_FRONTEND_DESIGN_SYSTEM.md`.

---

## Architecture

```
lib/core/
├── theme/
│   ├── app_colors.dart      # Brand, semantic, light/dark ColorSchemes
│   ├── app_typography.dart  # TextTheme builder
│   ├── app_spacing.dart     # Spacing scale (xxs..huge)
│   ├── app_radii.dart       # Border radius scale (xs..pill)
│   ├── app_shadows.dart     # Elevation/shadow tokens
│   ├── app_motion.dart      # Animation durations/curves
│   └── weekend_theme.dart   # ThemeData assembly
├── widgets/
│   ├── atoms/               # Atomic components
│   ├── molecules/           # Composite components
│   ├── organisms/           # Complex layout components
│   ├── atoms.dart           # Barrel export
│   ├── molecules.dart       # Barrel export
│   ├── organisms.dart       # Barrel export
│   └── widgets.dart         # Main barrel export
```

---

## Atoms

### WeekendButton
**File:** `lib/core/widgets/atoms/weekend_button.dart`

Primary, secondary, outlined, and destructive button variants with loading state, icon support, and responsive sizing.

```dart
WeekendButton(
  label: 'Like',
  onPressed: () {},
  variant: WeekendButtonVariant.primary,
  icon: Icons.favorite_rounded,
  loading: false,
)
```

**Variants:**
- `primary` — Coral→violet gradient, white text, shadow
- `secondary` — Translucent surface, border
- `outlined` — Transparent, primary border
- `destructive` — Error red, white text, shadow

---

### WeekendChip
**File:** `lib/core/widgets/atoms/weekend_chip.dart`

Selectable filter chip with optional leading icon, animated selection state.

```dart
WeekendChip(
  label: 'Coffee',
  icon: Icons.coffee_rounded,
  selected: true,
  onTap: () {},
)
```

---

### WeekendTextField / WeekendPasswordField
**File:** `lib/core/widgets/atoms/weekend_text_field.dart`

Glass-styled text field with validation, error/helper messages, password visibility toggle.

```dart
WeekendTextField(
  label: 'Email',
  controller: controller,
  keyboardType: TextInputType.emailAddress,
  validator: (v) => v?.contains('@') != true ? 'Invalid' : null,
)

WeekendPasswordField(
  label: 'Password',
  controller: controller,
)
```

---

### WeekendAvatar
**File:** `lib/core/widgets/atoms/weekend_avatar.dart`

Profile avatar with image loading, fallback initials, verification badge, online indicator.

```dart
WeekendAvatar(
  imageUrl: profile.photos.first,
  name: 'John Doe',
  radius: 24,
  showVerificationBadge: profile.isPhotoVerified,
  showOnlineIndicator: true,
  isOnline: true,
)
```

---

### WeekendBadge
**File:** `lib/core/widgets/atoms/weekend_badge.dart`

Semantic badges for verification, online status, match, new messages, spotlight.

```dart
WeekendBadge.verified()
WeekendBadge.online()
WeekendBadge.match()
WeekendBadge.newMessage(count: 5)
WeekendBadge.spotlight()
WeekendBadge.custom(label: 'VIP', icon: Icons.star, color: Colors.amber)
```

---

## Molecules

### DiscoveryCard
**File:** `lib/core/widgets/molecules/discovery_card.dart`

Full discovery profile card with photo carousel, name/age, distance, relationship intent, interests, and like/pass/super-like actions.

```dart
DiscoveryCard(
  profile: userProfile,
  onLike: () => provider.swipeRight(profile),
  onPass: () => provider.swipeLeft(profile),
  onSuperLike: () => provider.superLike(profile),
  photoIndex: 0,
  photoCount: profile.photos.length,
  onPhotoPageChanged: () {},
)
```

---

### SwipeActionBar
**File:** `lib/core/widgets/molecules/swipe_action_bar.dart`

Accessible action bar with Pass, Like, Super Like buttons and undo support.

```dart
SwipeActionBar(
  onPass: () => provider.swipeLeft(),
  onLike: () => provider.swipeRight(),
  onSuperLike: () => provider.superLike(),
  onUndo: () => provider.undo(),
  showUndo: false,
)
```

---

### ProfileViewerSheet
**File:** `lib/core/widgets/molecules/profile_viewer_sheet.dart`

Full-screen draggable profile viewer with photo gallery, bio, prompts, interests, lifestyle details, trust section, and action buttons.

```dart
await showProfileViewerSheet(
  context: context,
  profile: userProfile,
  onLike: () {},
  onPass: () {},
  onReport: () {},
  onBlock: () {},
)
```

---

### ChatMessageBubble
**File:** `lib/core/widgets/molecules/chat_message_bubble.dart`

Incoming/outgoing message bubble with timestamp, delivery status, risk flags, retry action.

```dart
ChatMessageBubble(
  message: chatMessage,
  isOutgoing: true,
  showTimestamp: true,
  onRetry: () => resend(message),
)
```

---

### ChatComposer
**File:** `lib/core/widgets/molecules/chat_composer.dart`

Keyboard-aware composer with text input, send/voice toggle, attachment button, sending state.

```dart
ChatComposer(
  controller: controller,
  onSend: () => sendMessage(),
  onAttach: () => pickImage(),
  onVoice: () => startVoiceRecording(),
  sending: false,
)
```

---

### MatchCelebration
**File:** `lib/core/widgets/molecules/match_celebration.dart`

Animated match celebration dialog with both avatars, "Start Chatting" and "Keep Discovering" actions.

```dart
await showMatchCelebration(
  context: context,
  currentUser: me,
  matchedUser: them,
  onStartChat: () => navigateToChat(),
  onDismiss: () {},
)
```

---

### FilterSheet
**File:** `lib/core/widgets/molecules/filter_sheet.dart`

Comprehensive discovery filter modal with age range, distance, city, genders, relationship intents, interests, languages, and lifestyle preferences.

```dart
await showFilterSheet(
  context: context,
  initialFilters: currentFilters,
  onApply: (filters) => provider.applyFilters(filters),
  onReset: () => provider.resetFilters(),
)
```

---

## Organisms

### WeekendAppShell / WeekendBottomNavigation / WeekendTopAppBar
**File:** `lib/core/widgets/organisms/weekend_app_shell.dart`

App shell with session-aware routing, safe areas, 5-tab bottom navigation with notification badges, and contextual top app bar.

```dart
WeekendAppShell(
  child: currentScreen,
  router: router,
  currentIndex: 2,
  onTabChanged: (i) => context.go(tabRoutes[i]),
  chatUnreadCount: 5,
  likesUnreadCount: 3,
)
```

---

### WeekendGlassSheet
**File:** `lib/core/widgets/organisms/weekend_glass_sheet.dart`

Reusable modal bottom sheet with glass morphism, drag handle, keyboard compatibility, and scroll support.

```dart
await showWeekendGlassSheet(
  context: context,
  title: 'Settings',
  child: SettingsContent(),
)
```

---

### WeekendDialog
**File:** `lib/core/widgets/organisms/weekend_dialog.dart`

Glass dialog shell for confirmations, destructive actions, errors, and success states with factory constructors.

```dart
// Confirmation
await showConfirmationDialog(
  context: context,
  title: 'Delete Account?',
  message: 'This cannot be undone.',
  destructive: true,
)

// Error
await showErrorDialog(
  context: context,
  title: 'Connection Failed',
  message: 'Please check your internet.',
  onRetry: () => retry(),
)
```

---

## Usage

Import the main barrel:
```dart
import 'package:weekend/core/widgets.dart';
```

Or import specific categories:
```dart
import 'package:weekend/core/widgets/atoms.dart';
import 'package:weekend/core/widgets/molecules.dart';
import 'package:weekend/core/widgets/organisms.dart';
```

---

## Design Token Compliance

All components reference tokens from `lib/core/theme/`:
- Colors → `AppColors` / `Theme.of(context).colorScheme`
- Spacing → `WeekendSpacing`
- Radii → `WeekendRadius`
- Motion → `AppMotion`
- Typography → `Theme.of(context).textTheme`

No hardcoded visual values in component code.

---

## Accessibility

- Semantic labels on all interactive elements
- Sufficient touch targets (≥48dp)
- Color contrast ratios maintained
- Screen reader compatible
- Reduced motion support via `MediaQuery.disableAnimations`
- Keyboard navigation support

---

## Testing

Component tests in `test/core_widgets_test.dart`:
- WeekendButton rendering and states
- WeekendChip selection
- WeekendTextField input
- WeekendAvatar fallback
- WeekendBadge variants
- SwipeActionBar actions
- WeekendDialog confirmation
- ProfileViewerSheet display

Run with: `flutter test test/core_widgets_test.dart`

---

## Phase 3 Completion Checklist

- [x] Central theme tokens (`lib/core/theme/`)
- [x] Atoms (5 components)
- [x] Molecules (7 components)
- [x] Organisms (3 component groups)
- [x] Barrel exports
- [x] Design token compliance
- [x] Accessibility support
- [x] Component tests
- [x] Documentation (`WEEKEND_COMPONENT_LIBRARY.md`)

---

**Phase 3 Status:** ✅ COMPLETE