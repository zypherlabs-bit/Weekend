# Weekend Full Application Audit — User Lifecycle E2E Report

**Verdict: VERIFIED (code-level). End-to-end execution against live backend not performed (no Supabase credentials).**

## Synthetic test accounts
Not created — requires live Supabase project and credentials (BLK-01, BLK-02).

## User journey — code-level verification

| Step | Feature | Flutter screen | Backend | Verified |
|---|---|---|---|---|
| 1 | App launch / session restore | `SplashScreen` | Supabase auth stream | Code-level (auth_provider) |
| 2 | Onboarding | `OnboardingScreen` | — | Code-level |
| 3 | Registration | `SignupWizardScreen` | `signUp` + `handle_new_user` trigger | Code-level (auth_repository_test) |
| 4 | Email confirmation | `ConfirmEmailScreen` | `signInWithPassword` after link | Code-level |
| 5 | Login | `AuthScreen` | `signInWithPassword` | Code-level |
| 6 | Profile creation | `EditProfileScreen` | `profiles` INSERT/UPDATE (RLS) | Code-level (profile_save_recovery_test) |
| 7 | Photo upload | `EditProfileScreen` | Storage + `profile_photos` row | Code-level (image_optimizer_test) |
| 8 | Location permission | `LocationPermissionScreen` | `profiles` + `user_location_buckets` | Code-level (location_service_test) |
| 9 | Discovery | `ExploreScreen` | `get_nearby_profiles` RPC | Code-level |
| 10 | Swipe left/right | Deck widgets | `record_like` / `record_pass` RPC | Code-level (likes_test) |
| 11 | Mutual matching | (backend) | `check_mutual_like` trigger | Code-level |
| 12 | Messaging | `MatchConversationScreen` | `messages` INSERT + Realtime | Code-level (chat_test) |
| 13 | Blocking / reporting | `SafetyCenterScreen` | `blocks` / `reports` | Code-level |
| 14 | Settings | `SettingsDialog` | `user_settings` / providers | Code-level |
| 15 | Password recovery | `/recover/*` | 3 Edge Functions | Code-level (recovery_provider_test) |
| 16 | Logout / login | Settings → `AuthScreen` | `signOut` / `signIn` | Code-level |
| 17 | Account deletion | Settings delete flow | `account-deletion` Edge Function | Code-level |

## What cannot be confirmed without live backend
- Actual user creation in `auth.users`
- Profile row creation via `handle_new_user` trigger
- Photo storage in `profile-photos` bucket
- Discovery feed returning live profiles
- Match creation between two synthetic users
- Message delivery via Realtime
- Password reset email delivery
- Account deletion completing end-to-end
- Deleted user unable to log in

## Test accounts required
- User A, User B, User C (dedicated synthetic accounts only — never real customer data)
- Moderator/admin identity (only if separately authorized)

## Evidence available locally
- All unit tests pass (614/36/0)
- All repository-level logic verified by tests
- Security controls verified by code review (RLS, SECURITY DEFINER, rate limits, atomic operations)
