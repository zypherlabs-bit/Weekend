# Weekend Full Application Audit — Frontend Audit

**Verdict: VERIFIED (code-level). Physical-device and live-backend testing not performed.**

## Static analysis & tests (executed)
- `flutter analyze`: **PASS** — No issues found (after fixing 3 type defects)
- `flutter test`: **PASS** — 614 passed, 36 skipped, 0 failed
- `dart format --set-exit-if-changed lib test`: **PASS** — 0 changed

## Defects fixed
1. `lib/repositories/engagement_repository.dart:217` — `return status ?? '';` (String? returned as String)
2. `lib/widgets/icebreaker_widget.dart:89` — `Text(suggestion.text)` (record used as String)
3. `lib/widgets/icebreaker_widget.dart:114` — `ClipboardData(text: suggestion.text)` (record used as String)

## Architecture
- **State management:** Riverpod 2.6.1 (StateNotifier providers)
- **Navigation:** GoRouter 14.8.1 with redirect guard (auth + VPN security)
- **Backend:** Supabase Flutter 2.15.0; unconfigured mode for tests (null-guarded, no fabricated data)
- **Secure storage:** `flutter_secure_storage` (encrypted SharedPreferences / Keychain)
- **Image handling:** `image` package — decode+re-encode strips EXIF/GPS, caps at 2048px, max 10MB upload
- **Location:** `geolocator` (aliased), approximate coordinates stored (~2km grid)
- **Notifications:** `flutter_local_notifications` + foreground Realtime subscription
- **Passkeys:** `credential_manager` + Supabase native `client.auth.passkey.*`
- **FCM:** `firebase_core` / `firebase_messaging` (remote push blocked — no credentials)

## Security review
- ✅ No hardcoded secrets (Supabase via `--dart-define`; Firebase via `String.fromEnvironment`)
- ✅ Session token stored in secure storage, never in plaintext preferences
- ✅ Password never written to disk (`pendingPassword` cleared after use)
- ✅ Reset token held in memory only (RecoveryState), cleared on completion/cancellation
- ✅ Debug logging minimal; no PII/tokens logged
- ✅ Input validation at repository boundary (image format/size/dimension, password policy, message length)
- ✅ Certificate pinning: NOT implemented (no claim made)
- ✅ Device integrity: not claimed beyond platform passkey/Credential Manager

## Stability
- ✅ App lock observer loads before first frame (cold-start lock)
- ✅ Notification channels initialized before first frame
- ✅ Theme loaded before first frame (no flash)
- ✅ Router built once with `refreshListenable` (no splash-loop on auth change)
- ✅ Realtime channels owned and cancelled (no subscription leaks)
- ✅ Errors caught at repository boundary; empty results returned, never fabricated
- ✅ Null-safe throughout; `DateTime.tryParse` used everywhere (no crashes on bad timestamps)

## Not verifiable locally
- Physical device testing (passkeys, biometrics, app lifecycle, low memory)
- Certificate pinning (not implemented)
- Real-device crash conditions
- Accessibility screen-reader testing (semantics labels present on key widgets; not audited with a reader)
- Slow-connection behavior (no network throttling available)

## Screens / routes (all in app_router.dart)
Splash, Onboarding, Auth, ForgotPassword, ResetPassword, Recover/{passkey,trusted-device,totp,new-password}, Signup, ConfirmEmail, SecuritySetup, MFA/{challenge,enrollment}, VPN-blocked, Home, Profile/{viewer}, EditProfile, Explore, PreferredMatch, Location/{permission,settings}, QR/{invite,scanner}, OpenSource, Search, SafetyCenter, Notifications, Likes, NotificationSettings, Permissions, Settings/{authenticator,trusted-devices}, Plans, Chat/:matchId

## Limitations
- Guest mode (`Explore as Guest`) hidden by default — anonymous sign-ins disabled server-side (F-024)
- Some settings dialogs (privacy modes, support) verified at code level only
