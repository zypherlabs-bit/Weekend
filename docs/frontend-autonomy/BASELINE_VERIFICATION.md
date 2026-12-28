# Baseline Verification Evidence

**Execution date:** 2026-12-09  
**Revision:** `9658da06b487417feb91583c56cf1cbb160eb1df` plus pre-existing uncommitted user work  
**Machine:** Windows, Flutter 3.41.9, Dart 3.11.5, JDK 17, Android SDK 36

Raw command logs were written outside the repository to `C:\Users\Admin\AppData\Local\Temp\opencode\weekend-frontend\`. No credential file was read or printed.

## 1. Dependency integrity

```powershell
flutter pub get --enforce-lockfile
```

**PASS.** Dependencies resolved with the existing lockfile. The tool reported newer incompatible package versions; this is drift information, not a vulnerability scan.

```powershell
cd admin
npm ci
```

**PASS.** 257 packages installed. npm reported 7 vulnerabilities (2 moderate, 3 high, 2 critical). `npm ci` also warned that the `esbuild` install script was not covered by the local `allowScripts` policy; the existing admin build nevertheless completed.

## 2. Existing Flutter build

```powershell
flutter build apk --debug
```

**PASS.** Gradle `assembleDebug` completed and produced:

```text
build\app\outputs\flutter-apk\app-debug.apk
```

This proves the existing debug build, not runtime correctness or release readiness.

## 3. Static analysis

```powershell
flutter analyze
```

**FAIL — 49 issues: 24 errors and 25 warnings.**

Primary compiler defect:

```text
lib/core/widgets/molecules/profile_viewer_sheet.dart:156-160
Expected ')' / ']'; subsequent class-member and undefined getter errors cascade.
```

Warnings are primarily unused imports and unused local variables in the atomic widget tree, `app_router_v2.dart` and `core_widgets_test.dart`.

Full local log: `baseline-flutter-analyze.txt`.

## 4. Flutter unit/widget/staging-discovery tests

```powershell
flutter test
```

**FAIL — 459 passed, 36 skipped, 3 failed.**

All three failures are in `test/discover_deck_test.dart`:

1. Pass button: expected `SwipeDirection.pass`, captured `null`.
2. Like button: expected `SwipeDirection.like`, captured `null`.
3. Super-like button: expected `SwipeDirection.superLike`, captured `null`.

The failing expectations are at lines 149, 173 and 197. The implementation waits for its exit animation before invoking `onAction`, while the baseline tests assert after the tap and one pump.

All 36 skips are staging integration tests reporting:

```text
NOT_EXECUTED: no staging SUPABASE_URL/SUPABASE_ANON_KEY dart-defines.
Staging must be provisioned by the owner.
```

They are **NOT TESTED**, not passes. No credentials were supplied and no backend records were created.

Full local log: `baseline-flutter-test.txt`.

## 5. Formatting

```powershell
dart format --output=none --set-exit-if-changed lib test
```

**FAIL.** The formatter reported 43 files requiring changes and could not parse `profile_viewer_sheet.dart`. `--output=none` meant no source files were changed by this check.

The existing CI uses `flutter format --set-exit-if-changed lib test`; `flutter format` is not a valid command in the pinned toolchain and must be corrected in CI.

Full local log: `baseline-dart-format.txt`.

## 6. Admin typecheck, tests and build

```powershell
cd admin
npm run verify
```

**PASS** for all included steps:

- `tsc --noEmit`: passed.
- Vitest: 2 test files passed, 9 tests passed.
- `next build`: compiled, linted/type-checked and generated all static pages successfully.

This was not an admin E2E/browser test. Playwright tests were not run in Phase 1.

Full local logs: `baseline-admin-npm-ci.txt`, `baseline-admin-verify.txt`.

## 7. Admin dependency audit

```powershell
cd admin
npm audit --json
```

**FINDINGS — 7 total:** 2 moderate, 3 high, 2 critical.

| Package | Severity | Direct | Audit-suggested fix |
|---|---:|---:|---|
| `vitest` / `tinypool` | critical | yes / transitive | Vitest 5.1.2 (major) |
| `adm-zip` | high | yes | 0.6.1 (major) |
| `zod` | high | yes | 4.6.7 (major) |
| `next` / `postcss` | moderate / high | yes / transitive | Next 16.5.1 (major) |
| `@vitest/mocker` | moderate | transitive | Vitest 5.1.2 (major) |

No `npm audit fix --force` was run. Shared admin client/server dependency upgrades require separate ownership and regression authorisation.

Raw local log: `baseline-admin-npm-audit.json`.

## 8. Toolchain and current runtime behaviour

```powershell
flutter doctor -v
flutter emulators
adb devices -l
```

- Flutter, Android toolchain, JDK 17, Chrome/Edge and network checks passed.
- One AVD exists: `Weekend_API36`.
- No Android device was connected in Phase 1.
- Visual Studio C++ is missing; Windows desktop was not an assignment target.
- Application launch, navigation, screenshot capture and crash inspection were **NOT TESTED** during baseline. Existing static audit notes are not presented as fresh visual evidence.

## 9. Baseline classification

Every failure above existed before new source changes. Subsequent reports must distinguish these from newly introduced regressions. A later pass supersedes the corresponding baseline failure only when the exact command is rerun and evidence is recorded.
