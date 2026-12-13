# Weekend — Visual QA Report (Phase D)

**Date:** 2026-12-13 · **Device:** `Weekend_PhaseD` AVD (Pixel 7 shape, API 36 google_apis
x86_64, 1080×2400 @420dpi, 4GB RAM) · 57 canonical genuine captures in
`reports/frontend/visual/` (pixel-validated), diagnostics in `_diagnostics/`.
Full per-screen inventory: `reports/frontend/visual/SCREEN_INVENTORY.md`.

## Capture problem — root cause (solved)

Earlier black-frame/ANR evidence had **three compounding causes**, none of them the
app's rendering:

1. **`FLAG_SECURE`** (`MainActivity.kt`) makes SurfaceFlinger return black frames to
   every capture path (verified: layers tagged `(Secure)`, Settings app captures fine
   on the same emulator while Weekend was pure black). Fixed for debuggable builds
   only (`ApplicationInfo.FLAG_DEBUGGABLE` gate): release/profile keep the flag.
2. **Impeller/Vulkan over gfxstream (API 36)** presents a `(Secure)` SurfaceView that
   screencaps black even without FLAG_SECURE (window flags verified SECURE-free after
   fix #1, still black; Settings HWUI fine). Debug source set now forces Skia
   (`EnableImpeller=false` in `android/app/src/debug/AndroidManifest.xml`); release
   keeps Impeller default.
3. **PowerShell redirection corruption** (`device_screenshot.png` is UTF-16 text).
   Standard now: device-side `screencap -p` + `adb pull` (Method B) + Pillow
   validation (valid PNG, non-zero, non-black).

Retired evidence: `shot_swiftshader*.png` are the **SystemUI ANR dialog**, not app
frames (kept in `_diagnostics/`). SwiftShader is also too slow for glass-blur sheets
(frozen transitions/empty semantics); host-GPU windowed is the interactive config
and degrades (GL 0x501 context death) after ~15–25 min — restart between sessions.

## Defects found in captures and fixed (verified by re-capture)

| ID | Severity | Defect | Fix | Verification |
|----|----------|--------|-----|--------------|
| V-001 | Major | Location banner was a Stack overlay covering tab titles/first rows on **every** tab | In-flow `Column` in `HomeScreen` | `05_discover.png` / `05d_no_banner.png` |
| V-002 | Minor | Chat "Load older messages" shown with <1 page of history (dead end) | Derived visibility (full page or already-paged only) | Conversation dump: bar absent with 5 msgs |
| V-004 | Major | Edit-profile save FAB pill floated translucency over form content (icon/text collision over Gender chips) | Docked `bottomNavigationBar` save bar; list padding 120→24 | `13b_edit_docked.png` |
| V-005 | Minor | Unselected Discover mode tabs: white text on light chips (invisible) | `onSurface` in light theme | `05_discover_v2`→`05_discover.png` tabs readable |
| V-006 | Minor | Filters sheet-in-sheet: double drag handle + double "Discovery Filters" title | Removed inner handle/title in `_DiscoveryFilterSheet` | `06b_filters_fixed.png` |
| V-007 | Minor | Profile viewer duplicated current photo (PageView + 140dp header banner) | Removed header banner | `07c_viewer_fixed.png` |
| V-007b | Trivial | Viewer shows two drag handles (outer sheet + inner) | — | ACCEPTED_RISK (cosmetic) |
| V-008 | Minor | Blocked-users rows showed raw UUIDs | Name resolution via profiles query | `19e_blocked_names.png` shows "Probe Bravo" |
| V-009/V-010 | Trivial | Switch thumbs low-contrast/invisible (Privacy OFF pills blank; some Location ON pills solid without visible thumb) | — | OPEN (cosmetic; semantics correct) |
| V-011 | Minor | Edit-profile copy said "Add 4 photos" even after adding photos (total vs remaining) | Remaining-count copy in save bar + completeness | Code + semantics ("Add 3 more" section already correct) |

## Screen-by-screen verdict (1096×2400-class, light theme unless noted)

| Screen | Capture | Verdict |
|--------|---------|---------|
| Onboarding ×3 | `01_welcome`, `02_onboarding_page2`, `03_onboarding_page3` | PASS — video bg, dots, hierarchy clean; "Explore as Guest" low-contrast grey over photo (minor, noted) |
| Login | `04_login`, `05_after_login` (error state) | PASS |
| Signup wizard step 1 | `03_registration_wizard` | PASS (remaining steps NOT_TESTED) |
| Forgot password | `04b_forgot_fixed` | PASS (after F-023 router fix) |
| Discover | `05_discover`, `05d_no_banner` | PASS |
| Filters (radius) | `06b_filters_fixed` | PASS |
| Explore | `06_explore` | PASS |
| Search (empty) | `13b_search` | PASS |
| Preferred Match | `13c_preferred_match` | PASS |
| Likes (populated/empty) | `08_likes`, `09b_likes_empty_after_like` | PASS |
| Chats list | `09_matches_chats`, `09c_chats_after_like` | PASS |
| Conversation | `11_conversation`, `11e_typed2`, `11f_sent` | PASS (app-bar "Last message: Just n…" truncates mid-word — trivial) |
| Profile | `12_profile`, `12b_profile_scrolled` | PASS (empty Interests header when none — trivial) |
| Edit profile | `13_edit_profile`, `13b_edit_docked` | PASS after V-004 |
| Photo picker/upload | `14_photo_picker2`, `14b_photo_selected` | PASS |
| Location settings | `14_location_settings` | PASS with V-010 note |
| Plans / Joined | `15_weekend_plans`, `15b_plan_joined` | PASS |
| Notifications centre | `16_notifications_centre` | PASS |
| Notification settings | `16_notifications_settings` | PASS |
| Permissions | `17b_permissions` | PASS |
| Settings sheet | `17_settings_dialog`, `17b_settings_scrolled` | PASS |
| Support dialog | `17c_support_dialog` | PASS |
| Delete dialog | `17d_delete_dialog` | PASS (view/cancel only) |
| Opening Moves | `17e_opening_moves` | PASS |
| Privacy dialog | `18_privacy_dialog` | PASS with V-009 note |
| Safety Center / Blocked | `19_safety_center`, `19b_blocked_users`, `19e_blocked_names` | PASS |
| QR invite / scanner | `24_qr_invite`, `25_qr_scanner`, `25b_scanner_view` | PASS |
| Profile viewer | `07c_viewer_fixed` | PASS after V-007 |
| Dark theme | `resp_dark_settings`, `resp_dark_notifsettings` | PASS |
| 320×568dp | `resp_320_discover` | PASS (no overflow; initials fallback) |
| Wide (160dpi→675dp) | `resp_wide_discover` (settings wide) | PASS (no overflow) |
| 1.3× text scale | `resp_bigtext_settings` | PASS (no overflow reported) |

Not captured (device): confirm-email, reset-password, security-setup, MFA screens,
VPN-blocked, own-photo viewer (`/profile/viewer`), location-permission screen
(system dialog captured instead: `14b_location_granted`), open-source, photo
verification dialog, visibility dialog, match-celebration sheet, guest home
(backend-blocked), landscape. Reasons in SCREEN_INVENTORY.md.

## Typography / colour / component compliance

- Colours: tokenized to `AppColors` (F-015); remaining literals are 4 intentional
  black-alpha scrims (auth/onboarding). Buttons/chips/cards consistent; touch
  targets ≥48dp verified by widget tests (F-010) and on-device semantics.
- Images: real profile photos render correctly (Discover/Explore/Viewer/Likes);
  photo-less profiles use initials fallback (no stock placeholders — F-016);
  uploaded photo appears as MAIN tile + avatar.
- Status-bar icon contrast flagged during the tour was a preview-downscale
  artifact (icons verified dark in native-res captures); styling code was already
  correct (`main.dart` overlay by brightness).
