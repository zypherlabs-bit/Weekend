# Weekend — Complete Screen Inventory (Phase D)

**Date:** 2026-12-13 · **Device:** `Weekend_PhaseD` AVD (Pixel 7 shape, API 36 google_apis x86_64,
1080×2400 @ 420 dpi, 4 GB RAM) · **App:** debug APK (Skia backend + FLAG_SECURE exempt in
debuggable builds — see §6) signed into probe account A on the live backend.

Router source: `lib/routing/app_router.dart` (26 routes + splash). Every route is listed;
"entry" was verified on-device in the Phase D tour unless marked otherwise.

Legend: Screenshot = genuine device capture in this directory (pixel-validated: valid PNG,
non-black). Status: PASS = rendered + primary interaction verified on device this sprint;
PARTIAL = rendered, interaction not fully exercised; NOT_TESTED = not reached on device
(with reason); BLOCKED = infrastructure/credentials unavailable.

## 1. Entry / auth flow

| # | Screen | Route | Entry point | Back behaviour | Provider / Repository | Supabase source | Screenshot | Status |
|---|--------|-------|-------------|----------------|------------------------|-----------------|------------|--------|
| 1 | Splash | `/` | cold start | — (redirect-driven) | authStateProvider | session restore | `05_discover_v2.png` (mid-restore frame) | PASS |
| 2 | Onboarding (3 pages, video bg) | `/onboarding` | unauthenticated redirect; Get Started → `/signup` | none (root) | authStateProvider | — | `01_welcome.png`, `02_onboarding_page2.png`, `03_onboarding_page3.png` | PASS (Next ×2, dots, Sign-in link, Guest) |
| 3 | Sign in | `/auth` | onboarding "Sign in"; logout | system back → onboarding root | authStateProvider | GoTrue password + passkey | `04_login.png`, `05_after_login.png` | PASS (Journey G leg 1; wrong-password error state verified) |
| 4 | Sign-up wizard | `/signup` | onboarding Get Started / login "Sign up" | first step returns to `?from=` target | authStateProvider | GoTrue signUp | step 1 captured (`03_registration_wizard`) | PARTIAL (steps 2-6 NOT_TESTED; completion BLOCKED on mailer) |
| 5 | Confirm email | `/confirm-email` | post-signup redirect | — | authStateProvider | GoTrue | — | NOT_TESTED (needs fresh signup; AUTH-01 covers API leg, rate-limited) |
| 6 | Forgot password | `/forgot-password` | login "Forgot password?" | back → `/auth` | authStateProvider | GoTrue reset email | `04b_forgot_fixed.png` | PASS (after F-023 fix) |
| 7 | Reset password | `/reset-password` | recovery deep link/session | forced while `isPasswordRecovery` | authStateProvider | GoTrue update password | — | NOT_TESTED (needs recovery session) |
| 8 | Security setup | `/security-setup` | post-signup (exempt from profile-setup redirect) | — | authStateProvider | passkey/biometric enrolment | — | NOT_TESTED (device) |
| 9 | MFA challenge | `/mfa-challenge` | `needsMfaChallenge` step-up | locked until verified / signed out | authStateProvider | GoTrue MFA | — | NOT_TESTED (no factor enrolled; AUTH-06 endpoint verified) |
| 10 | MFA enrolment | `/mfa-enrollment` | Security & 2FA settings | back → settings | AuthRepository | GoTrue MFA enrol | — | NOT_TESTED (needs authenticator) |
| 11 | VPN blocked | `/vpn-blocked` | `vpnSecurityProvider` guard redirect | re-check restores denied location | vpnSecurityProvider | local network signals | — | NOT_TESTED (no VPN on emulator) |

Loading/empty/error states for auth screens use `WeekendLoadingState`/`WeekendErrorState`
(F-004/F-008, verified by `test/weekend_states_test.dart`).

## 2. Home shell (5 tabs, IndexedStack in `HomeScreen`)

The location-permission banner is rendered by `HomeScreen` above the tab stack (in-flow
since V-001 fix). Bottom nav: Discover / Explore / Likes / Chats (unread badge) / Profile.

| # | Screen | Route/tab | Entry | Provider / Repository | Supabase source | Screenshot | Status |
|---|--------|-----------|-------|------------------------|-----------------|------------|--------|
| 12 | Discover (swipe deck) | `/home` tab 1 | default post-login | weekendProvider; DiscoveryRepository, AdRepository | `get_discovery_*` RPCs, profiles, ads | `05_discover.png` (v2), `05_discover_fresh.png` | PASS (profiles load live; Like/Pass/Super-like buttons labelled; filters button opens sheet) |
| 12a | Discovery filters sheet | modal | Discover tune icon | _DiscoveryFilterSheet → weekendProvider.saveLocationPreferences | location preferences | `06_discover_filters.png` | PASS (radius slider + Apply; duplicate-title fixed V-006) |
| 12b | Profile detail sheet (from card tap) | modal | tap deck card | _ProfileDetailSheet (DraggableScrollableSheet) | profile row data | opens (settled capture via Explore equivalent `07c_viewer_fixed`) | PARTIAL |
| 12c | Match celebration | modal | mutual-like listener in Discover | weekendProvider.recentMatchCelebration | `check_mutual_like` outcome | not observed (Likes like created match silently, `09c_chats_after_like`) | NOT_TESTED | |
| 13 | Explore | `/explore` tab 2 | bottom nav | weekendProvider; AdRepository | nearby/weekend/crossed-paths queries | `06_explore.png` | PASS (sections render real data; crossed-paths use real photos F-016) |
| 13a | Search | `/search` | **new** search icon in Explore header (F-021 fix) | searchProvider | profile search | `13b_search.png` | PASS |
| 13b | Preferred match | `/preferred-match` | Explore entry (`context.go`) | weekendProvider; SearchRepository | search RPC | `13c_preferred_match.png` | PASS |
| 14 | Likes | `/home` tab 3 (`/likes` route also exists) | bottom nav | receivedLikesProvider, weekendProvider | incoming likes query (RLS-scoped) | `08_likes.png` | PASS (Priority like card; Pass/Like ≥48dp F-010) |
| 15 | Matches/Chats list | `/home` tab 4 | bottom nav | weekendProvider (MatchesScreen) | `get_matches_for_user` | `09_matches_chats.png` | PASS (Probe Bravo row, unread 3, realtime last-message) |
| 16 | Conversation | `/chat/:matchId` | chat row tap; notification deep link via MatchConversationScreen | MessageRepository (paginated, Phase D), MatchRepository, PrivacyRepository | `conversations`, `messages` (+Realtime) | `11_conversation.png`, `11e_typed2.png`, `11f_sent.png` | PASS (history, send from UI, timestamps, Translate, Load-older pagination, block/report menu) |
| 17 | Profile (own) | `/home` tab 5 (`/profile`) | bottom nav | weekendProvider, authStateProvider; ProfileRepository | own profile row | `12_profile.png`, `12b_profile_scrolled.png` | PASS (avatar fallback initials, stats, tools, referral, QR entries, Sign Out) |
| 17a | Own photo viewer | `/profile/viewer?index=` | avatar tap | weekendProvider | photo URLs | pending | NOT_TESTED (probe A has no photos) |
| 17b | Edit profile | `/edit-profile` | Profile → Edit Profile | weekendProvider, authStateProvider; ProfileRepository | profiles update, Storage photos | `13_edit_profile.png` | PASS (completeness card, photos gate, docked save bar V-004 fix; save blocked w/o 4 photos as designed) |
| 17c | Opening Moves dialog | modal | Profile Tools → Opening Moves | OpeningMoveRepository | opening-move lines | `17e_opening_moves.png` | PASS |
| 17d | Photo Verification dialog | modal | Profile Tools / Safety Center | VerificationRepository | selfie verification flow | pending | NOT_TESTED (device; camera) |
| 17e | Visibility dialog | modal | profile visibility entry | EngagementRepository | visibility modes | pending | NOT_TESTED (device) |

## 3. Standalone pushed screens

| # | Screen | Route | Entry | Provider / Repository | Supabase source | Screenshot | Status |
|---|--------|-------|-------|------------------------|-----------------|------------|--------|
| 18 | Weekend Plans | `/plans` | Settings → Weekend Plans | weekendProvider | `plans`, `plan_participants` | `15_weekend_plans.png`, `15b_plan_joined.png` | PASS (list real plan; Join→Joined→Leave verified live) |
| 19 | Notifications centre | `/notifications` | **new** Settings tile (F-021 fix); push deep links | notificationCentreProvider, unreadCountProvider | `notifications` table | `16_notifications_centre.png` (+ tap→conversation verified) | PASS |
| 20 | Notification settings | `/notification-settings` | Settings → Notification settings | local prefs + Android channels | notification channels | `16_notifications_settings.png` | PASS (honest "Android blocking" state on emulator) |
| 21 | App permissions | `/permissions` | Settings → App permissions | permission_handler | OS permission state | `17b_permissions.png` | PASS |
| 22 | Location settings | `/location-settings` | banner chevron; Explore gear; Settings | weekendProvider | discovery radius prefs | `14_location_settings.png` | PASS |
| 23 | Location permission | `/location-permission` | onboarding/discovery variants (`context.go` targets) | weekendProvider | — | system permission dialog via banner (`14b_location_granted`) | PARTIAL (in-app screen not separately reached) |
| 24 | QR invite (my code) | `/qr-invite` | Profile → My Weekend QR | weekendProvider | referral data | `24_qr_invite.png` | PASS |
| 25 | QR scanner | `/qr-scanner` | Profile → Scan Weekend QR | authStateProvider | camera | `25_qr_scanner.png`, `25b_scanner_view.png` | PASS |
| 26 | About open source |
| 26 | About open source | `/open-source` | QR screen footer (to confirm) | — | static | pending | NOT_TESTED |
| 27 | Safety Center | `/safety-center` | Settings → Safety Center | weekendProvider | blocks/reports | `19_safety_center.png` | PASS (Blocked Users / Report / Share My Date / Verification / Tips tiles) |
| 27a | Blocked users dialog | modal | Safety Center → Blocked Users | PrivacyRepository | `blocks` | `19b_blocked_users.png` | PASS (empty state: "You have not blocked anyone yet.") |
| 27b | Report user dialog | modal | Safety Center → Report a User; chat menu | weekendProvider.reportUser | `reports` insert | submit attempted → honest error snackbar; backend always rejects (F-022) | FAIL (backend) — see Integration Report |
| 28 | Settings sheet |
| 28 | Settings sheet | modal (dialog) | Profile → Settings | themeModeProvider; AuthRepository | prefs, push master switch | `17_settings_dialog.png`, `17b_settings_scrolled.png` | PASS (appearance, push switch, all tiles incl. Delete Account) |
| 28a | Privacy & Availability dialog | modal | Settings → Privacy | PrivacyRepository | privacy modes, away note | `18_privacy_dialog.png` | PASS |
| 28b | Support dialog |
| 28b | Support dialog | modal | Settings → Support | SupportRepository | support tickets | `17c_support_dialog.png` | PASS |
| 28c | Delete account confirm | modal | Settings → Delete Account | AuthRepository (backend workflow) | account-deletion Edge Function/RPC | `17d_delete_dialog.png` (view + Cancel verified) | PARTIAL (submit BLOCKED: no disposable account) | |
| 29 | Biometric lock gate | overlay gate | resume when enabled | authStateProvider | local_auth | — | NOT_TESTED (emulator has no enrolment; AUTH-06 notes) |
| 30 | VPN security gate | overlay gate | resume fingerprint change | vpnSecurityProvider | ConnectivityManager (native channel) | — | NOT_TESTED (device) |

## 4. States coverage (F-004/F-008)

Every async screen renders exactly one of `WeekendLoadingState` /
`WeekendErrorState` (retry) / `WeekendEmptyState` / content. Verified on device:
Discover loading → content; Likes populated; Chats populated; Plans populated + joined;
Blocked empty; Notification-settings denied-permission state. Error/retry states are
covered by widget tests (`weekend_states_test.dart`, 11 tests) and were not force-failed
on device this sprint (airplane-mode pass NOT_TESTED).

## 5. Responsive coverage

Primary device 1080×2400 @ 420 dpi (≈411×914 dp). Exercised this sprint:
320×568dp Discover (`resp_320_discover`, no overflow) · dark theme
(`resp_dark_settings`, `resp_dark_notifsettings`) · 1.3× text scale
(`resp_bigtext_settings`, no overflow) · wide density 160 (675dp, settings sheet,
`resp_wide_discover`, no overflow). Landscape NOT_TESTED. Details in
WEEKEND_VISUAL_QA_REPORT.md.

## 6. Capture method (why earlier attempts failed)

1. `MainActivity` sets `FLAG_SECURE` → SurfaceFlinger blacks every capture path
   (the prior "SystemUI ANR / black frame" evidence across 3 GPU modes).
   Debug builds are now exempt (release unchanged).
2. Impeller/Vulkan over gfxstream (API 36) presents a `(Secure)` SurfaceView layer
   that captures black even without FLAG_SECURE. Debug source set forces Skia
   (`EnableImpeller=false` in `src/debug/AndroidManifest.xml`).
3. PowerShell `>` redirection corrupted PNGs (UTF-16). Method B (device-side
   `screencap -p` + `adb pull`) + Pillow pixel validation is the standard now.
4. SwiftShader is too slow for glass-blur sheets (frozen transitions); host GPU
   windowed is the interactive configuration, headless SwiftShader only for
   splash/simple screens. `shot_swiftshader*.png` in this directory are the
   SystemUI ANR dialog, **not** app evidence — retained for the record.
