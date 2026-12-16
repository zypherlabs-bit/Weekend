# Release Audit Report — Weekend 2.10.1+25

## Scope
Complete production-quality audit of the Weekend repository at
`9fc0375c61d1531199042c80346534d8a6d3260f`, covering Flutter app, Android
native project, Supabase backend, admin dashboard, CI/CD, legal documents,
build scripts, release history and tests. Work was performed on a dedicated
branch `release/closed-testing-preparation` with recovery tag
`backup/pre-closed-testing-audit-9fc0375`.

## Checks performed
- Read-only source audit by four independent domain reviewers (Flutter/tests,
  Android/build/signing, Supabase backend, CI/docs/legal).
- Direct inspection of `pubspec.yaml`, Gradle Kotlin scripts, manifest,
  signing configuration, wrapper and existing artifacts.
- Quality gates: `dart format` check, `flutter analyze`, `flutter test`,
  admin typecheck/test/audit, Node backend guard tests, Python Play-audit suite.
- Release history and GitHub state via `gh` (PR #7 open, releases/tags listed).
- Fresh signed APK/AAB build and independent verification.

## Actual results

| Gate | Result | Evidence |
|---|---|---|
| Flutter formatting | **PASS** (0 changed after cleanup) | `audit_artifacts/format_gate.txt` |
| Flutter static analysis | **PASS** (0 issues) | `audit_artifacts/analyze_gate.txt` |
| Flutter unit/widget tests | **PASS** (555 passed, 36 skipped) | `audit_artifacts/flutter_test_gate.txt` |
| Admin typecheck | **PASS** | `audit_artifacts/admin_typecheck.txt` |
| Admin tests | **PASS** (13 passed) | `audit_artifacts/admin_test.txt` |
| Admin npm audit | **PASS** (0 vulnerabilities) | `audit_artifacts/admin_audit.txt` |
| Backend guard tests | **PASS** (24 passed) | `audit_artifacts/backend_guard_tests.txt` |
| Play-audit pytest | **PASS** (65 passed, 1 skipped) | `audit_artifacts/playaudit_pytest_final.txt` |
| Release APK build | **PASS** (exit 0) | `audit_artifacts/build_apk_final.txt` |
| Release AAB build | **PASS** (exit 0) | `audit_artifacts/build_aab_final.txt` |
| APK signature | **PASS** (v2, cert `15B2F9…2594`) | `apksigner verify --verbose` |
| AAB signature | **PASS** (same cert) | `keytool -printcert -jarfile` |
| Live backend checks | **BLOCKED** (no authorisation) | see `BACKEND_VERIFICATION_REPORT.md` |
| Physical devices | **BLOCKED** (no devices supplied) | see `PHYSICAL_DEVICE_TEST_REPORT.md` |
| Staging integration tests | **NOT VERIFIED** (skipped without `WK_*` config) | Flutter test output `~36` |
| Production migration/application | **NOT PERFORMED** (explicitly prohibited) | — |

## Issues discovered

1. **Release mismatch / consumed version code.** Public GitHub release `v2.10.0`
   contains artifacts actually built as `2.9.3+23`. A local `2.10.0+24`
   artifact also exists. Code 24 is therefore treated as used.
2. **Formatting drift with suppressed gate.** 55 source/test files failed
   `dart format`; CI used `continue-on-error: true`.
3. **Match-list robustness defect.** `match_repository.dart` used
   `DateTime.parse` on a server-supplied timestamp; one malformed row threw
   inside the mapping loop and discarded the entire matches list.
4. **Missing in-app policy entry points.** No `url_launcher` policy links;
   privacy and account-deletion pages were only referenced in external docs.
5. **Stale security policy.** `SECURITY.md` claimed 2.2.x was current.
6. **Legal/URL gaps.** `weekend.app` is parked; operator name, jurisdiction and
   all contact mailboxes are placeholders; no legal identity invented.
7. **Modelling duplication.** Root `app/src/main/java/com/example/*.kt` are
   unreferenced leftovers, not part of the Flutter Android module.
8. **Backend residuals.** Held migration 029, clean-replay incompatibilities,
   and residual risks F6-R/F9-R/F12/F14-R/FL-12/D1 require owner decisions.
9. **FCM unavailable.** No `google-services.json` or Firebase dart-defines;
   the app degrades gracefully but remote push is inactive.
10. **Release-history hygiene.** Stale debug-signed APKs with release-sounding
    names remain in the repo root.

## Fixes completed (commit `61e064b`)
- Version set to `2.10.1+25` and aligned across pubspec, artifacts, notes,
  checksums and reports.
- One-time Dart formatting cleanup; CI format step made fail-closed.
- Added `lib/config/legal_links.dart` with only verified GitHub Pages URLs and
  wired a "Legal & safety information" section into Settings, plus 3
  regression tests.
- Replaced throwing timestamp parse with a neutral fallback.
- Refreshed `SECURITY.md` supported-version table.
- Generated fresh signed APK/AAB and a complete submission package.

## Evidence
All gate logs live in `audit_artifacts/`. Build inputs and verification are in
`BUILD_PROVENANCE_REPORT.md`. Artifacts and checksums are in
`play_store_submission/`.

## Outstanding blockers
Owner actions OA-01 … OA-16 in `OWNER_ACTION_REQUIRED.md`. No critical
application security defect remains statically unverified, but live backend,
physical-device and legal-identity verification are unresolved.

## Exact next steps
1. Complete the owner actions, prioritising OA-01, OA-02, OA-04…OA-08.
2. If any source changes, re-run all gates and rebuild/re-sign both artifacts.
3. Reassess `PLAY_STORE_CLOSED_TESTING_READINESS.md`.
4. Do not merge PR #7, publish a release, or upload to Play without explicit
   authorisation.
