# Frontend Repository Audit

**Audit date:** 2026-12-09  
**Repository root:** `E:\Projects\Weekend`  
**Branch:** `feature/weekend-complete-frontend-replacement`  
**Audited HEAD:** `9658da06b487417feb91583c56cf1cbb160eb1df` (`chore: release v2.10.0 — complete frontend rebuild`)

## 1. Scope and protection status

This audit covers the consumer Flutter frontend, its Android/iOS hosts, the separate Next.js release-control frontend, tests, assets and development tooling. Supabase and all other backend resources are outside the modification scope. The authoritative protection list is in [BACKEND_BOUNDARY_REGISTER.md](BACKEND_BOUNDARY_REGISTER.md).

The working tree was **not clean** before this assignment:

- Pre-existing tracked modifications: `docs/WEEKEND_ACCOUNT_DELETION_VERIFICATION.md` and `docs/WEEKEND_FINAL_BLOCKER_REGISTER.md`.
- Pre-existing untracked work includes `docs/frontend/`, several `docs/WEEKEND_*.md` reports, `docs/product/`, `docs/admin/`, `admin/docs/`, `test/integration/`, release notes, IDE files and local build/analysis output.
- No existing change was reverted, deleted, staged or committed. No baseline commit was created because the tree was dirty and commit authorisation was not given.

All reports in `docs/frontend-autonomy/` are new files, deliberately separate from the pre-existing documentation.

## 2. Repository map

| Path | Ownership / role | Assignment treatment |
|---|---|---|
| `lib/` | Main Flutter application: 140 tracked Dart files | Frontend; contract-sensitive API files preserved |
| `android/` | Flutter Android host, Kotlin channels, Gradle, resources | Frontend platform host; signing/secrets protected |
| `ios/` | Flutter iOS host and Swift app delegate | Frontend platform host; not released or tested here |
| `assets/` | Images, icons, videos and README captures | Frontend assets |
| `test/` | Dart unit/widget tests plus untracked staging integration tests | Test scope; live tests remain unexecuted without staging |
| `tests/python/` | Python static/security/backend checks | Mixed; existing files left untouched |
| `admin/` | Next.js 15 / React 19 release-control application with client UI and server-only code | Inspected and baseline-tested; left untouched because ownership is mixed |
| `app/` | Two orphaned native Kotlin source files, no independent Flutter/Gradle entry point found | Not a build target; left untouched |
| `supabase/` | PostgreSQL migrations, RLS tests, Edge Functions and backend configuration | **Backend: protected in full** |
| `scripts/` | Live backend probes and E2E scripts | **Protected; not executed** |
| `tool/` | Mixed release, asset, screenshot and backend-mutating utilities | Existing files protected by default; only new `tool/frontend_qa/` is permitted |
| `tools/play_store_audit/` | Python release/artifact audit tooling | Read-only test tooling |
| `docs/` | Product, security, release and frontend documentation | Existing user work preserved; new reports isolated |
| `.github/` | GitHub Actions and repository templates | CI frontend/build tooling scope |
| `build/`, `.dart_tool/`, `.next/`, `admin/.next/` | Generated build state | Regenerable; not source |
| `release/`, `apk_analysis/`, root APK/log files | Existing release evidence and generated output | Not modified |
| `.env`, `admin/.env.local`, `android/key.properties` | Local credentials/configuration | Never read, printed or committed |

There are 742 tracked files at the audited HEAD. Principal tracked file types include Dart (189 including tests/tools), Markdown (118), Python (99), TypeScript/TSX (62 combined), SQL (43), Kotlin/Gradle and native platform resources.

## 3. Applications, frameworks and entry points

### Consumer application

- **Framework:** Flutter 3.41.9, Dart 3.11.5, Material 3.
- **State:** `flutter_riverpod` 2.6.1.
- **Navigation:** `go_router` 14.8.1.
- **Integration:** `supabase_flutter` (resolved 2.17.2), Firebase messaging, native Android method channels.
- **Entry point:** `lib/main.dart` → `main()` → `WeekendApp` → `MaterialApp.router`.
- **Active router:** `lib/routing/app_router.dart`, exposed as `appRouterProvider`.
- **Inactive/experimental router:** `lib/routing/app_router_v2.dart`; no production import was found.
- **Android application ID:** `com.zypherlabs.weekend`; minimum API 24; Java/Kotlin 17.
- **Web:** Chrome is available on the host, but the repository has no Flutter `web/` target and README explicitly says there is no web build.

### Release Control Center

- **Framework:** Next.js 15.5.29, React 19.2.3, TypeScript, Tailwind 4.
- **Entry points:** `admin/src/app/layout.tsx`, route `page.tsx` files and `admin/src/components/`.
- **Server-only/mixed areas:** `admin/src/lib/`, server actions, evidence collectors and local admin data. These are not modified under the frontend-only restriction.
- **Baseline command:** `npm run verify` (typecheck, Vitest and Next build).

### Native Kotlin prototype

`app/src/main/java/com/example/` contains `ImageProcessor.kt` and `ErrorScreen.kt`, but no independent application entry point or build configuration was identified. It is not treated as a frontend build target.

## 4. Navigation and application flow

The active GoRouter configuration contains 30 route declarations (including nested `/profile/viewer`). Main flow:

1. `/` restores session and redirects.
2. Unauthenticated users go to `/onboarding`, then `/signup` or `/auth`.
3. MFA, email confirmation, recovery and profile-setup guards have dedicated routes.
4. `/home` owns an `IndexedStack` with five tabs: Discover, Explore, Likes, Chats and Profile.
5. Secondary routes cover chat, search, plans, notification centre/settings, safety, permissions, location, QR and open-source information.
6. VPN and biometric gates wrap the application below `MaterialApp.router`.

The route table and acceptance criteria are inventoried in [EXISTING_FEATURE_INVENTORY.md](EXISTING_FEATURE_INVENTORY.md).

## 5. Design and component architecture

- Central colour/typography/spacing/radius/shadow/motion tokens: `lib/core/theme/`.
- Theme assembly: `lib/core/theme/weekend_theme.dart`, exposed through the compatibility facade `lib/theme/app_theme.dart`.
- Product glass components: `lib/widgets/weekend_design_system.dart` and shared state widgets in `lib/widgets/`.
- A newer atomic component tree also exists at `lib/core/widgets/` (`atoms`, `molecules`, `organisms`), but production screens still predominantly use `lib/widgets/`.
- `lib/core/widgets/molecules/profile_viewer_sheet.dart` has pre-existing syntax errors and no production call site.

See [FRONTEND_ARCHITECTURE_REPORT.md](FRONTEND_ARCHITECTURE_REPORT.md) and [FRONTEND_TECHNICAL_DEBT.md](FRONTEND_TECHNICAL_DEBT.md).

## 6. Existing API clients and contracts

Frontend integration is repository-based:

- `lib/repositories/` contains auth, discovery, match, message, profile, plan, safety, notification, search, referral, privacy, ad, date-idea and icebreaker clients.
- `lib/models/` contains response/domain mapping.
- `lib/config/supabase_config.dart` uses compile-time environment configuration and exposes a nullable client for unconfigured tests.
- `lib/services/` owns location, notifications, secure storage, passkeys, biometrics, photos, QR and platform integrations.

Endpoint URLs, RPC names, request/response models and auth behaviour are contract-sensitive and must remain unchanged. No backend implementation was modified or invoked by live probe scripts.

## 7. Tests and build commands

| Area | Commands |
|---|---|
| Dependencies | `flutter pub get --enforce-lockfile`; `npm ci` in `admin/` |
| Formatting | `dart format --output=none --set-exit-if-changed lib test` |
| Static analysis/type checking | `flutter analyze`; `npm run typecheck` in `admin/` |
| Flutter tests | `flutter test` |
| Admin tests/build | `npm test`; `npm run build`; or `npm run verify` |
| Android debug build | `flutter build apk --debug` |
| Android release verification | `ALLOW_DEBUG_SIGNING=true flutter build apk --release` produces a non-distributable verification artifact only |
| Existing CI | `.github/workflows/ci.yml` |

The existing CI format step uses `flutter format`, which is not a supported command in the pinned Flutter CLI; it should be `dart format --output=none --set-exit-if-changed`.

## 8. Emulator and device inventory

- Android SDK 36, build tools 36.0.0, Emulator 37.3.10.0 and ADB 1.0.41 are installed.
- One AVD exists: `Weekend_API36` (`Weekend API36`, Google, Android).
- No Android device/emulator was running during Phase 1 (`adb devices -l` returned no devices).
- Flutter initially detected Windows, Chrome and Edge only.
- JDK 17 and Android licences are valid. Visual Studio C++ tooling is absent, which only blocks the optional Windows desktop target.
- No Firebase Test Lab, Appium or cloud-device connection was found. Emulator results must therefore be reported as local, not cloud.

## 9. Baseline result summary

Detailed evidence is in [BASELINE_VERIFICATION.md](BASELINE_VERIFICATION.md).

| Check | Baseline result |
|---|---|
| Flutter dependency resolution | PASS with enforced lockfile |
| Flutter debug APK build | PASS: `build/app/outputs/flutter-apk/app-debug.apk` |
| `flutter analyze` | **FAIL: 24 errors + 25 warnings** |
| `flutter test` | **FAIL: 459 passed, 36 skipped, 3 failed** |
| Dart formatting check | **FAIL: 43 files require formatting; one file cannot parse** |
| Admin typecheck | PASS |
| Admin Vitest | PASS: 9 tests in 2 files |
| Admin production build | PASS |
| Admin dependency audit | **7 findings: 2 moderate, 3 high, 2 critical** |
| Runtime Android UI test | NOT TESTED in Phase 1 |
| Live staging integration tests | NOT TESTED: 36 skips; staging dart-defines absent |

These are pre-existing baseline findings, not regressions introduced by this assignment.
