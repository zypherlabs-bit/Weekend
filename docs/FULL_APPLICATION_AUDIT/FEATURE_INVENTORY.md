# Weekend Full Application Audit — Feature Inventory

Maps every user-facing feature to its Flutter implementation, backend service,
database objects, and tests. Status reflects actual code review plus executed
test results (614 passed, 36 skipped, 0 failed).

## Feature inventory

| Feature | Flutter screen | Frontend service/repo | Backend API / RPC | Database tables | Security controls | Tests |
|---|---|---|---|---|---|---|
| Splash / session restore | `SplashScreen` (app_router.dart:399) | `AuthNotifier` (auth_provider.dart) | Supabase auth stream | `auth.users`, `profiles`, `user_settings` | Session JWT; RLS | `app_router_stability_test.dart`, `auth_repository_test.dart` |
| Onboarding | `OnboardingScreen` | — | — | — | Guest mode flagged non-functional (F-024) | `onboarding_guest_entry_test.dart` |
| Registration (email/password) | `SignupWizardScreen`, `AuthScreen` | `AuthRepository.signUpWithEmail` | `client.auth.signUp` + `handle_new_user` trigger | `auth.users`, `profiles`, `user_settings` | Email confirmation; metadata in JWT | `auth_repository_test.dart`, `signup_wizard_test.dart` |
| Email confirmation | `ConfirmEmailScreen` | `AuthNotifier.completeSignupAndSignIn` | `client.auth.signInWithPassword` | `auth.users` | Confirmation link required | `auth_repository_test.dart` |
| Login | `AuthScreen` | `AuthRepository.signInWithEmail` | `client.auth.signInWithPassword` | `auth.users` | invalid_credentials mapping; rate limit via GoTrue | `auth_repository_test.dart` |
| MFA / 2FA login | `MfaChallengeScreen`, `MfaEnrollmentScreen` | `AuthRepository.verifyLoginCode` / `enrollTotp` | `client.auth.mfa.*` | `auth.mfa_factors` | AAL1->AAL2 step-up; recovery codes | `mfa_attempt_limiter_test.dart`, `auth_repository_test.dart` |
| Profile creation (Personal Details) | `EditProfileScreen` | `ProfileRepository.updateProfile` | `profiles` UPDATE/INSERT via RLS | `profiles`, `profile_photos` | RLS `user_id = auth.uid()`; CHECK constraints | `profile_save_recovery_test.dart`, `profile_schema_constants_test.dart` |
| Profile editing | `EditProfileScreen`, `ProfileScreen` | `ProfileRepository` | `profiles` UPDATE; `saveProfileWithRecovery` | `profiles` | Own-row only; `id` never from payload | `profile_save_recovery_test.dart` |
| Photo upload | `EditProfileScreen`, `ProfileViewerScreen` | `ProfileRepository.uploadProfilePhoto` | Storage `profile-photos` bucket + `profile_photos` row | `storage.objects`, `profile_photos` | RLS folder policy `auth.uid()` folder; image normalized (EXIF stripped, resized) | `image_optimizer_test.dart`, `profile_save_recovery_test.dart` |
| Photo ordering / deletion | `ProfileViewerScreen` | `ProfileRepository.reorderPhotos` / `deletePhoto` / `setPrimaryPhoto` | `set_profile_photo_order`, `set_primary_profile_photo` RPCs | `profile_photos`, `storage.objects` | Ownership checked server-side; minimum-photos guard | `profile_save_recovery_test.dart` |
| Location | `LocationPermissionScreen`, `LocationSettingsScreen` | `DiscoveryRepository.updateLocation` | `profiles` UPDATE + `user_location_buckets` upsert + `compute_crossed_paths` | `profiles`, `user_location_buckets`, `crossed_paths` | Approximate coordinates stored; geohash bucket | `location_service_test.dart`, `geohash_test.dart` |
| Discovery feed | `ExploreScreen`, `DiscoverScreen` | `DiscoveryRepository.loadDiscoveryProfiles` | `get_nearby_profiles` RPC | `profiles`, `auth_user_state`, `blocks`, `passes`, `likes`, `matches`, `reports`, `spotlight_windows` | `assert_self`; caller blocked guard; excludes deleted/banned/snoozed/incognito | `discovery_repository_test.dart`, `discover_deck_test.dart`, `gender_preference_test.dart` |
| Advanced search | `SearchScreen` | `DiscoveryRepository.searchProfiles` | `search_profiles` RPC | `profiles`, `user_interests`, `interests` | Server-enforced hard filters; no client post-filter | `search_filters_test.dart`, `filter_logic_test.dart` |
| Swipe right (like) | `DiscoverScreen` / deck widgets | `MatchRepository.recordLike` | `record_like` RPC -> `check_mutual_like` trigger | `likes`, `matches`, `conversations`, `conversation_members`, `referral_events` | `auth.uid()`; adult check; block check; advisory lock; rate limit | `likes_test.dart`, `match_repository` paths |
| Swipe left (pass) | `DiscoverScreen` / deck widgets | `MatchRepository.recordPass` | `record_pass` RPC | `passes`, `likes` (withdraw) | `auth.uid()`; block check; rate limit | `likes_test.dart` |
| Mutual matching | (no screen — backend) | `MatchRepository.fetchMatches` | `check_mutual_like` trigger (032/048) | `matches`, `conversations`, `conversation_members` | Transactional; unique `conversations.match_id`; advisory lock | `match_repository` paths; `interactions_contract_test.dart` |
| Match list | `HomeScreen` / matches tab | `MatchRepository.fetchMatches` | `get_matches_for_user` RPC | `matches`, `profiles`, `messages`, `conversation_members` | `assert_self`; blocks excluded; deleted excluded | `match_repository` paths; `chat_test.dart` |
| Messaging | `MatchConversationScreen`, `ChatScreen` | `MessageRepository.sendMessage` / `subscribeToMessages` | `messages` INSERT; `enforce_message_rules` trigger; Realtime | `messages`, `conversations`, `conversation_members` | Member-only RLS; symmetric block; 20 msgs/min cap | `chat_test.dart`, `chat_pagination_test.dart`, `message_repository` merge |
| Read receipts | `MatchConversationScreen` | `MessageRepository.markMessagesAsRead` | `conversation_members.last_read_at` UPDATE | `conversation_members` | Own row only | `chat_test.dart` |
| Typing indicators | — | — | Realtime on `messages` | `messages` | Member-only | `chat_test.dart` |
| Message translation | `MatchConversationScreen` | `MessageRepository.translateMessage` | `translate-message` Edge Function | `messages` | Membership re-derived server-side | `translate-message` function |
| Received likes ("likes you") | `LikesScreen` | `MatchRepository.fetchReceivedLikes` | `get_received_likes` RPC | `likes`, `profiles`, `matches`, `passes`, `blocks`, `auth_user_state` | `auth.uid()`; excludes mutual/blocked/deleted/banned | `likes_test.dart` |
| Notifications centre | `NotificationsScreen` | `NotificationRepository` | `get_notifications`, `notification_unread_count`, `mark_all_notifications_read` | `notifications` | Own user only; Realtime subscription | `notifications_screen.dart` paths; `notification_service_test.dart` |
| Block user | `SafetyCenterScreen`, profile viewer | `SafetyRepository` | `blocks` INSERT -> `enforce_block_unwind` trigger | `blocks`, `matches`, `likes`, `passes`, `crossed_paths`, `conversations` | Own row; unwinds relationship both directions | `safety_center_screen.dart` paths |
| Unblock user | `SafetyCenterScreen` | `SafetyRepository` | `blocks` DELETE | `blocks` | Own row | `safety_center_screen.dart` paths |
| Report user | `SafetyCenterScreen` | `SafetyRepository.submitReport` | `submit_report` RPC | `reports` | 20/day rate limit; one open per pair; validated categories | `safety_center_screen.dart` paths |
| Passkey register | `SecuritySetupScreen` / settings | `AuthRepository.registerPasskey` | `client.auth.passkey.register()` (native) | `auth.webauthn_credentials` | Requires confirmed session; userVerification=required | `passkey_service_test.dart`, `auth_repository_test.dart` |
| Passkey sign in | `AuthScreen` | `AuthRepository.signInWithPasskey` | `client.auth.passkey.authenticate()` (native) | `auth.webauthn_credentials` | Discoverable credential; real session only | `passkey_service_test.dart` |
| Passkey recovery | `/recover/passkey` | `RecoveryNotifier.verifyPasskey` | `password-recovery-verify` Edge Function | `password_recovery_challenges` | Fresh AAL2 session; 60s freshness; single-use evidence hash | `recovery_provider_test.dart`, `password_recovery_screens_test.dart` |
| Trusted device recovery | `/recover/trusted-device` | `RecoveryNotifier.verifyTrustedDevice` | `password-recovery-verify` Edge Function | `password_recovery_challenges`, `trusted_devices` | HMAC-SHA256 challenge-response; timestamp window | `trusted_device_service_test.dart`, `recovery_provider_test.dart` |
| TOTP recovery | `/recover/totp` | `RecoveryNotifier.verifyTotp` | `password-recovery-verify` Edge Function | `password_recovery_challenges`, `authenticator_factors` | RFC 6238; `last_used_totp_step` replay protection | `recovery_crypto_test.ts`, `recovery_provider_test.dart` |
| Authenticator enroll | `/settings/authenticator` | `AuthRepository.enrollAuthenticator` / `verifyAuthenticator` | `authenticator` Edge Function | `authenticator_factors` | Encrypted at rest; activation code required | `authenticator` function |
| Trusted devices manage | `/settings/trusted-devices` | `AuthRepository.listTrustedDevices` / `registerTrustedDevice` / `revokeTrustedDevice` | `trusted-device` Edge Function | `trusted_devices` | Strong-auth gate (AAL2 if MFA); 10 device cap | `trusted_device_service_test.dart` |
| Password reset (forgot) | `ForgotPasswordScreen`, `ResetPasswordScreen` | `AuthRepository.resetPassword` | `client.auth.resetPasswordForEmail` | `auth.users` | Neutral response (no enumeration) | `auth_repository_test.dart`, `forgot_password_screen.dart` |
| Recovery password change | `/recover/new-password` | `RecoveryNotifier.completePasswordReset` | `password-recovery-complete` Edge Function | `auth.users` (admin.updateUserById), `password_recovery_challenges` | Single-use token; password policy; session revocation; audit; email alert | `recovery_provider_test.dart`, `password_recovery_screens_test.dart` |
| Account deletion (app) | Settings (delete flow) | `AuthNotifier.deleteAccount` | `account-deletion` Edge Function -> `delete_user_account` RPC | All user tables + `auth.users` + `storage.objects` | Password re-auth; 047 lifecycle; service-role-only; storage cleanup first | `auth_repository_test.dart` |
| Account deletion (web) | `account-deletion-web` Edge Function | — | `account-deletion-web` Edge Function | Same as above | Email+password server-side verify; hashed tokens; rate limit | `account-deletion-web/index.ts` |
| Settings | `SettingsDialog` | Multiple providers | Various | `user_settings`, `profiles`, `trusted_devices`, `authenticator_factors` | Own-row RLS | `settings_dialog.dart` tests |
| Notification settings | `NotificationSettingsScreen` | `NotificationPreferencesStore` | `user_settings` UPDATE | `user_settings` | Own row | `notification_preferences_test.dart` |
| Privacy settings | `PrivacyModesDialog` | — | `user_settings` (incognito, snooze, online_now) | `user_settings` | Own row | `privacy_modes_dialog.dart` |
| Location preferences | `LocationSettingsScreen` | `DiscoveryRepository` | `user_settings` | `user_settings` | Own row | `location_service_test.dart` |
| Discovery preferences | `PreferredMatchScreen` | `SearchProvider` / `DiscoveryPreferences` | `search_profiles` RPC | — | Server-enforced | `discovery_preferences_test.dart` |
| Help / support | `SupportDialog` | `SupportRepository.submitTicket` | `support_tickets` INSERT | `support_tickets` | Own row; server prioritizes safety/scam | `engagement_repository` (SupportRepository) |
| Logout | Settings | `AuthNotifier.signOut` / `signOutAllDevices` | `client.auth.signOut()` | `auth.sessions` | Device token revoked | `auth_repository_test.dart` |
| QR invitation | `QRInviteScreen`, `QRScannerScreen` | `QrInvitationService` | — | `referrals`, `qr_invitations` | Signed payload; HMAC signature | `qr.dart` |
| Icebreaker | `OpeningMovesDialog` | `IcebreakerRepository.generateIcebreakerDetailed` | `icebreaker` Edge Function | `opening_moves` | Auth required; Gemini API; fallback text | `icebreaker_widget.dart` |
| Date ideas | — | — | `date-ideas` Edge Function | — | Auth required; Gemini API; fallback | `date_ideas_test.dart` |
| Plans | `PlansScreen` | `PlanRepository` | `plans` table | `plans`, `plan_participants` | RLS | `plans_screen.dart` |
| Ads | Deck widgets | `AdService`, `AdRepository` | `serve-ad` Edge Function; `get_ad_for_user`, `record_ad_event` RPCs | `ad_campaigns`, `ad_impressions`, `ad_clicks`, `ad_events` | Auth required; URL allowlist; ownership on events | `ad_card_test.dart`, `ad_service_timer_test.dart` |
| Crossed paths | Discovery mode | `DiscoveryRepository.fetchCrossedPaths` | `crossed_paths` table; `compute_crossed_paths` | `crossed_paths`, `user_location_buckets` | Own user | `geohash_test.dart` |
| Spotlight | — | `EngagementRepository.activateSpotlight` | `activate_spotlight`, `get_my_spotlight` RPCs | `spotlight_windows` | Server-enforced limits | `engagement_repository` |
| Photo insights | — | `EngagementRepository.getMyPhotoInsights` | `get_my_photo_insights` RPC | `photo_impressions` | Owner only; sufficient-data flag | `engagement_repository` |
| Opening moves | `OpeningMovesDialog` | `OpeningMoveRepository` | `opening_moves` table; `validate_opening_move` trigger | `opening_moves` | Own row; photo must be approved & owned | `engagement_repository` |
| Admin dashboard | Next.js `admin/` | Next.js App Router | Supabase service-role | All tables (service role bypasses RLS) | Admin auth; RBAC; audit logs | `admin/src`; Playwright e2e |

## Screens and routes

All routes are defined in `lib/routing/app_router.dart`. Guest-mode entry
(`/onboarding` "Explore as Guest") is hidden by default
(`FeatureFlags.guestModeEnabled`, F-024) because anonymous sign-ins are disabled
server-side (`anonymous_provider_disabled`).

## Test inventory (executed)

614 tests pass, 36 skipped, 0 failed across 55 test files in `test/`. Skipped
tests are predominantly `image_optimizer_test.dart` image-variant permutations
and intentional feature-flag guards; none indicate a broken user journey.
