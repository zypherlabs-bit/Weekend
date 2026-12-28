# Weekend — End-to-End User Journeys (Phase D, device-verified)

Device: `Weekend_PhaseD` AVD (Pixel 7 shape, API 36, 1080×2400 @420). Accounts: probe
A `weekend.probe.agent@…`, probe B `weekend.probe.candidate@…` (synthetic). Evidence =
genuine captures in this directory (pixel-validated) + UI-tree dumps + backend REST
probes. Backend mutations were confined to synthetic probe/seed rows.

## Journey A — New user — **PARTIAL**
Launch → splash (`05_discover_v2` frame in `_diagnostics/`) → Onboarding ×3
(`01_welcome`, `02_onboarding_page2`, `03_onboarding_page3`) → Get Started → Signup
wizard Step 1 of 6 (`03_registration_wizard`). **Not completed:** full registration
requires a GoTrue-acceptable email domain + confirmation mailer (owner config;
AUTH-01 BLOCKED). Photo upload + location grant were instead verified on probe A
(Journey D / below). Guest mode: **FAIL (backend config)** — "Explore as Guest" calls
anonymous sign-in, live project returns `422 anonymous_provider_disabled`; originally
silent, now surfaces an error snackbar (F-024 fix, needs rebuild to verify visually).

## Journey B — Discovery and matching — **PASS** (celebration sheet NOT_TESTED)
Login (`04_login`, wrong-password error state in `05_after_login`) → Discover deck with
live profiles (`05_discover`, `05d_no_banner`) → mode tabs + filters
(`06_discover_filters` → `06b_filters_fixed`) → Likes tab Like hz → match appears in
Chats (`09c_chats_after_like`). The match-celebration sheet (Discover listener path)
was not triggered on-device this sprint.

## Journey C — Messaging — **PASS**
Chats → Probe Bravo conversation (`11_conversation`) → typed + sent from UI
(`11e_typed2` → `11f_sent`, "Hello from PhaseD tour · now") → staging MSG-01/02/03
prove persistence, ordering and live Realtime delivery through the new bounded
paginated implementation. Load-older bar renders only when a full page exists
(V-002). Keyboard: composer remains visible above keyboard (stylus-panel aside on
emulator). >50-message scroll pagination NOT exercised live (unit-tested).

## Journey D — Profile management — **PARTIAL**
Profile (`12_profile`, `12b_profile_scrolled`) → Edit Profile (`13_edit_profile`,
`13b_edit_docked`) → Add photo → system picker (`14_photo_picker2`) → select →
"Photo added." + MAIN tile (`14b_photo_selected`) → avatar updated on Profile.
Not completed: field edits save (blocked by design until 4 photos: docked bar
correctly disabled), photo reorder/delete, interests/prompts save. PROFILE-02
staging proves bio/city/intent persistence via API.

## Journey E — Weekend Plans — **PASS** (join leg)
Settings → Weekend Plans (`15_weekend_plans`) → Join Plan → "Joined" + Leave Plan
(`15b_plan_joined`), persisted server-side. Create-plan flow NOT_TESTED on device.

## Journey F — Safety — **Report FAIL (backend F-022) · Block PASS**
Report (chat menu → Report Profile): backend rejects every report on active users
(`submit_report` inverted check, see Integration Report F-022); app honestly shows
"Could not save that action. Please try again." Block (chat menu → Block User):
**PASS** — Bravo removed from Chats, badge cleared (`20c_blocked`), listed under
Safety Center → Blocked Users (`19e_blocked_names`), backend
`enforce_block_unwind` trigger verified to dissolve match/likes/conversation by
design (migration 026). Unblock: **PASS after fix** — rewritten dialog
(name-resolved row + labeled Unblock button) deletes the block; REST re-insert
returning 201 proved deletion. Note: unblock does NOT restore the dissolved match
(by design).

## Journey G — Account management — **PASS** (deletion BLOCKED)
Login → Settings → Sign Out → onboarding → Sign in → login again (`04c_relogin`) →
Discover. Account deletion: dialog verified view-only (`17d_delete_dialog`,
password-required copy, Cancel path); actual deletion NOT executed — no disposable
account D exists and the Management API token is invalid (401), so neither the
staging deletion suite nor a device deletion could run safely. BLOCKED.

## Journey H — Settings & preferences — **PASS**
Appearance Day/Night (`resp_dark_settings`, `resp_dark_notifsettings`), Push toggle,
Notification settings (`16_notifications_settings`), Notifications centre via new
tile + tap-through to conversation (`16_notifications_centre`), App permissions
(`17b_permissions`), Privacy & Availability (`18_privacy_dialog`), Support
(`17c_support_dialog`), Location settings (`14_location_settings`), Opening Moves
(`17e_opening_moves`), QR invite (`24_qr_invite`) + scanner with camera permission
(`25_qr_scanner`, `25b_scanner_view`), Safety Center (`19_safety_center`).

## Responsive — **PASS at tested sizes**
320×568dp Discover (`resp_320_discover`, no overflow; initials fallback `MK`),
dark theme, 1.3× text scale (settings sheet, no overflow reported),
wide density 160 (675dp-wide settings, `resp_wide_discover`). Landscape NOT_TESTED.
