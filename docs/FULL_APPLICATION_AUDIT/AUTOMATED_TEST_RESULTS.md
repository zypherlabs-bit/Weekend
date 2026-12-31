# Weekend Full Application Audit — Automated Test Results

## Executed test results (this audit)

| Suite | Command | Result |
|---|---|---|
| Flutter static analysis | `flutter analyze` | PASS — 0 issues |
| Flutter unit tests | `flutter test` | PASS — 614 passed, 36 skipped, 0 failed |
| Dart format | `dart format --set-exit-if-changed lib test` | PASS — 0 changed |
| Admin TypeScript | `tsc --noEmit` | PASS — 0 errors |

## Flutter test breakdown
- Total test files: 55 in `test/`
- Total tests: 614 passed, 36 skipped, 0 failed
- Historical baseline (from project records): 606 passed, 36 skipped, 0 failed
- Delta: +8 tests added (new tests for recovery, trusted device, profile viewer, auth repository, etc.)

## Skipped tests (36)
Skipped tests are concentrated in `image_optimizer_test.dart` (image variant permutations run parametrically) and feature-flag guards. None represent a broken user journey. Each skip is intentional (platform-specific or variant permutation), not a disabled failing test.

## Test files by domain
- Authentication & recovery: `auth_repository_test.dart`, `recovery_provider_test.dart`, `password_recovery_screens_test.dart`, `trusted_device_service_test.dart`, `passkey_service_test.dart`, `mfa_attempt_limiter_test.dart`
- Profile: `profile_save_recovery_test.dart`, `profile_schema_constants_test.dart`, `profile_viewer_screen_test.dart`, `profile_viewer_sheet_test.dart`
- Discovery & matching: `discovery_repository_test.dart`, `discover_deck_test.dart`, `gender_preference_test.dart`, `likes_test.dart`, `search_filters_test.dart`, `filter_logic_test.dart`, `discovery_preferences_test.dart`
- Messaging: `chat_test.dart`, `chat_pagination_test.dart`
- Location: `location_service_test.dart`, `geohash_test.dart`
- Images: `image_optimizer_test.dart` (36 skipped = variant permutations)
- Ads: `ad_card_test.dart`, `ad_service_timer_test.dart`
- Notifications: `notification_service_test.dart`, `notification_preferences_test.dart`
- Router / navigation: `app_router_stability_test.dart`, `home_navigation_test.dart`
- Security: `security_regressions_test.dart`, `biometric_error_mapping_test.dart`, `vpn_*_test.dart`
- UI / design system: `core_widgets_test.dart`, `glass_design_system_test.dart`, `touch_targets_test.dart`, `visual_layout_test.dart`, `weekend_*_test.dart`
- Other: `android_channel_state_test.dart`, `app_lock_lifecycle_test.dart`, `database_contract_test.dart`, `date_ideas_test.dart`, `intro_video_player_test.dart`, `legal_links_test.dart`, `interactions_contract_test.dart`, `onboarding_guest_entry_test.dart`, `production_data_test.dart`, `signup_wizard_test.dart`, `widget_test.dart`

## Not executed (require environment)
- Deno Edge Function tests (`recovery_crypto_test.ts`) — `deno` not installed
- Migration replay on disposable PostgreSQL — no local Postgres
- RLS / storage / Realtime authorization tests — no live project
- Playwright e2e (admin) — not executed
- Android instrumented / integration tests — no physical device / emulator

## Evidence
- Test output retained from `flutter test` run (all 614 tests green)
- Analysis output retained from `flutter analyze` (0 issues)
- Format output retained (0 changed)
- Admin `tsc --noEmit` output (0 errors)
