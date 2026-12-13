# Weekend Frontend Design System

**Status:** Phase 2 — Design system
**Based on:** Existing `lib/theme/app_theme.dart` and `lib/widgets/weekend_design_system.dart`
**Date:** Mon Dec 07 2026

## Design philosophy

Weekend's identity is **premium, modern, elegant**, built around immersive profile photography and the coral→violet ribbon "W" brand mark. It is inspired by Tinder's swipe interaction and Bumpy's interest-based discovery, but it is an **original Weekend identity** — not a copy.

Visual characteristics:
- Premium, modern, elegant
- Immersive profile photography (edge-to-edge images)
- Clean typography and strong visual hierarchy
- Carefully controlled gradients (coral→violet primary; restrained elsewhere)
- Subtle glass effects where they improve usability (frosted cards, navigation bar, dialogs)
- Rounded cards and consistent spacing
- Smooth but lightweight transitions
- Clear, recognisable icons
- Excellent readability in bright and dark environments
- Consistent across Android and iOS screen sizes

Avoid: excessive blur, excessive gradients, unnecessary animation, cluttered screens, tiny buttons.

---

## 1. Design tokens

All tokens live in `lib/theme/app_theme.dart` (`AppTheme`, `WeekendSpacing`, `WeekendRadius`, `WeekendMotion`) and `lib/widgets/weekend_design_system.dart` (`WeekendTokens`). Every screen reads from `Theme.of(context)` or these tokens — **no independent local styles**.

### Colours

| Token | Role | Light | Dark |
|---|---|---|---|
| `sunsetCoral` (`#FFFF4B72`) | Primary brand / action | `#FFFF4B72` | `#FFFF4B72` |
| `sunsetCoralDark` | Primary dark variant | `#FFE0385D` | `#FFE0385D` |
| `coralDeep` | Primary container / on-primary | `#FFD92F58` | `#FFD92F58` |
| `goldenPeach` | Secondary accent | `#FFFF9966` | `#FFFF9966` |
| `violet` | Secondary brand | `#FF8B5CF6` | `#FF8B5CF6` |
| `onlineGreen` | Verification / online presence | `#FF6FD08C` | `#FF6FD08C` |
| `errorRed` | Destructive / error | `#FFE5484D` | `#FFFF6B6E` |
| `successGreen` | Success | `#FF2E9E6B` | `#FF2E9E6B` |
| `warningAmber` | Warning / away | `#FFD98324` | `#FFD98324` |

Backgrounds and surfaces come from `ColorScheme.light` / `ColorScheme.dark` in `app_theme.dart`:
- `scaffoldBackgroundColor`: light background / dark background
- `surface`: cards, sheets, dialogs
- `onSurface`, `onSurfaceVariant`: text
- `primary`, `onPrimary`: primary actions

Text colours and semantic colours are read from `theme.colorScheme` — never hardcoded hex in screens.

### Typography

| Token | Size | Weight | Use |
|---|---|---|---|
| `displayLarge` | 54 | w700 | Rare marketing headlines |
| `headlineMedium` | 25 | w700 | Screen titles |
| `titleLarge` | 20 | w700 | Card name + age |
| `titleMedium` | 16 | w600 | Section headings |
| `bodyLarge` | 16 | w400 | Body text |
| `bodyMedium` | 14 | w400 | Subtitle / city |
| `labelLarge` | 15 | w600 | Button labels |
| `labelMedium` | 12 | w600 | Chip labels |
| `bodySmall` / `labelSmall` | 11–12 | w400/w500 | Captions, timestamps |

All text styles are tuned in `AppTheme._textTheme` and read via `theme.textTheme`.

### Spacing

| Token | Value | Use |
|---|---|---|
| `WeekendSpacing.xxs` | 2 | Tight gaps |
| `WeekendSpacing.xs` | 4 | Icon-text gaps |
| `WeekendSpacing.sm` | 8 | Standard small gap |
| `WeekendSpacing.md` | 12 | Section gap |
| `WeekendSpacing.lg` | 16 | Card padding / section |
| `WeekendSpacing.xl` | 20 | Larger section |
| `WeekendSpacing.xxl` | 24 | Empty-state padding |
| `WeekendSpacing.huge` | 48 | Major separation |

### Border radii

| Token | Value | Use |
|---|---|---|
| `WeekendRadius.xs` | 8 | Chips, small buttons |
| `WeekendRadius.sm` | 12 | Photo tiles, section cards |
| `WeekendRadius.md` | 16 | Main cards, dialogs |
| `WeekendRadius.lg` | 20 | Larger panels |
| `WeekendRadius.xl` | 26 | Profile cards, glass dialogs |
| `WeekendRadius.pill` | 999 | Chips / pills |

### Elevation & shadows

Glass surfaces use `WeekendGlass` with a soft outer shadow (`blurRadius: 24`, `offset: Offset(0, 10)`), hairline border, and backdrop blur (`sigmaX: 18`, `sigmaY: 18`). Blur is disabled under reduced motion (`MediaQuery.disableAnimations`).

Cards use `WeekendCard` (flat surface + hairline border) or `WeekendGlassCard` (frosted).

### Icon dimensions

| Token | Value | Use |
|---|---|---|
| Icon button | 44×44 dp | Guaranteed touch target (`WeekendGlassIconButton`) |
| Icon size (button) | 21 | Inside 44dp button |
| Icon size (list tile) | 20–24 | Navigation / actions |
| Logo size | 96 (default) | Brand mark |

### Button heights

- Primary / secondary / outlined / text buttons: **52dp** minimum (set in `app_theme.dart` button themes)
- Glass button: **54dp**
- Small action: **44dp**

### Input heights

Text fields use `InputDecorationTheme` with `contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 17)`, outlined border radius 16.

### Animation durations

| Token | Value | Use |
|---|---|---|
| `WeekendMotion.quick` | 140ms | Button press, chip select |
| `WeekendMotion.standard` | 240ms | Page transitions, card swap |
| `WeekendMotion.gentle` | 380ms | Splash, onboarding |
| `WeekendMotion.curve` | `Curves.easeOutCubic` | Standard easing |

### Breakpoints & responsive layout

Flutter has no native breakpoints; responsiveness is achieved via:
- `LayoutBuilder` / `MediaQuery.sizeOf(context)` for adaptive widths
- `SafeArea` on every screen
- `IndexedStack` for tab state preservation
- `DraggableScrollableSheet` for bottom sheets (respects keyboard)
- `SingleChildScrollView` + `Flexible` for long forms
- Buttons scale to `double.infinity` on narrow screens, constrained width on wide

No hardcoded screen dimensions anywhere.

---

## 2. Reusable components

All components live in `lib/widgets/weekend_design_system.dart` unless noted. Every screen uses these rather than inventing local styles.

| Component | Purpose | Status |
|---|---|---|
| `WeekendAtmosphere` | Gradient backdrop with glows | Exists |
| `WeekendGlass` | Frosted glass surface (blur + border + shadow) | Exists |
| `WeekendGlassCard` | Card-shaped glass with optional onTap | Exists |
| `WeekendGlassPanel` | Flat glass panel for dense rows (no blur) | Exists |
| `WeekendCard` | Flat shared card surface | Exists |
| `WeekendGlassButton` | Primary/secondary glass action with loading state | Exists → rename to `PrimaryButton`/`SecondaryButton` |
| `WeekendGlassIconButton` | 44dp round icon button | Exists → `IconButton` |
| `WeekendGlassDialog` / `showWeekendGlassDialog` | Glass dialog shell | Exists → `ConfirmationDialog`/`ReportDialog` |
| `WeekendGlassBottomSheet` / `showWeekendGlassSheet` | Glass bottom sheet | Exists → `BottomSheet` |
| `WeekendGlassChip` | Selectable pill chip | Exists → `InterestChip`/`FilterChip` |
| `WeekendGlassTextField` | Glass text field | Exists → `SearchBar` |
| `WeekendLogo` | Brand mark with fallback icon | Exists |
| `WeekendEmptyState` | Shared empty state (icon, title, subtitle, action) | Exists |
| `WeekendErrorState` | Shared inline error + retry | Exists |
| `SwipeDeck` / `SwipeProfile` | Swipe card deck | Exists → `ProfileCard` |
| `WeekendNavigationBar` (bottom nav) | Needs consolidation into `AppBottomNavigation` | Partial |

### Components to create / consolidate

| Component | Where | Notes |
|---|---|---|
| `PrimaryButton` | `weekend_design_system.dart` | Filled, 52dp, primary colour, loading state |
| `SecondaryButton` | `weekend_design_system.dart` | Outlined, 52dp, surface colour |
| `IconButton` | `weekend_design_system.dart` | 44dp touch target, theme-aware |
| `ProfileCard` | `weekend_design_system.dart` | Edge-to-edge photo card with overlay text |
| `ProfilePhotoGallery` | `weekend_design_system.dart` | PageView + indicator for photo browsing |
| `ProfileBadge` | `weekend_design_system.dart` | Verified / online / spotlit badges |
| `InterestChip` | `weekend_design_system.dart` | Pill chip for interests |
| `FilterChip` | `weekend_design_system.dart` | Selectable filter chip |
| `SearchBar` | `weekend_design_system.dart` | Glass text field with search icon |
| `AppBottomNavigation` | `weekend_design_system.dart` | 5-tab bottom nav with selection state |
| `EmptyState` | `weekend_design_system.dart` | (alias `WeekendEmptyState`) |
| `ErrorState` | `weekend_design_system.dart` | (alias `WeekendErrorState`) |
| `LoadingSkeleton` | `weekend_design_system.dart` | Shimmer skeleton for loading content |
| `ConfirmationDialog` | `weekend_design_system.dart` | Destructive confirmations |
| `BottomSheet` | `weekend_design_system.dart` | (alias `showWeekendGlassSheet`) |
| `ReportDialog` | `weekend_design_system.dart` | Report reason selection |
| `UserSafetyMenu` | `weekend_design_system.dart` | Block / report / unmatch overflow |
| `MessageBubble` | `weekend_design_system.dart` | Sent/received message bubble |
| `ChatInput` | `weekend_design_system.dart` | Keyboard-aware composer |
| `NotificationTile` | `weekend_design_system.dart` | Notification list row |

---

## 3. Theme usage rules

1. **Never hardcode a colour** in a screen. Use `theme.colorScheme.*` or `AppTheme` semantic colours.
2. **Never hardcode a font size** — use `theme.textTheme.*`.
3. **Never hardcode spacing** — use `WeekendSpacing.*` / `WeekendTokens.*`.
4. **Never hardcode a radius** — use `WeekendRadius.*`.
5. **Light/dark must both work** — every colour is read from `ColorScheme`, which adapts to `themeMode`.
6. **Verification badge** is `onlineGreen` and only rendered when the backend confirms `is_photo_verified`.

---

## 4. Accessibility tokens

- Touch targets: minimum 48dp (`WeekendGlassIconButton` guarantees 44dp + padding; all list tiles and buttons meet 48dp).
- Semantics labels on every interactive element (`Semantics(button: true, label: ...)`).
- `materialTapTargetSize: MaterialTapTargetSize.padded` in theme.
- Reduced motion: `MediaQuery.maybeOf(context)?.disableAnimations` disables blur and carousel auto-advance.
- Colour contrast: primary on surface and error on surface meet ≥ 4.5:1 (verified via `ColorScheme`).

---

## 5. Migration checklist for screens

For each screen being redesigned:
- [ ] Replace hardcoded `Color(...)` with `theme.colorScheme.*`
- [ ] Replace hardcoded `TextStyle(fontSize:)` with `theme.textTheme.*`
- [ ] Replace hardcoded padding with `WeekendSpacing.*`
- [ ] Replace hardcoded `BorderRadius.circular(x)` with `WeekendRadius.*`
- [ ] Wrap interactive elements in `Semantics`
- [ ] Ensure touch targets ≥ 48dp
- [ ] Verify light + dark readability
- [ ] Use shared components (`WeekendEmptyState`, `WeekendErrorState`, `WeekendGlassButton`)
- [ ] Dispose controllers / streams in `dispose()`
