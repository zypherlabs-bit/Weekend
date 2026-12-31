# Flutter Full Test Report

**Date:** 2026-12-20
**Status:** PASS — full `flutter test` suite green (0 failures).

## Environment

| Item | Value |
|---|---|
| Flutter | 3.41.9 (stable, revision 00b0c91f06) |
| Dart | 3.11.5 (stable) |
| Platform | windows_x64 |
| Shell | PowerShell 5.1 |

## Commands executed (actual output recorded)

```bash
flutter test
```

Final result line:

```
02:05 +571 ~36: All tests passed!
```

## Results

| Metric | Count |
|---|---|
| Total tests | 607 |
| Passed | 571 |
| Failed | 0 |
| Skipped | 36 |

## Skipped tests (expected, not failures)

The 36 skipped tests are all staging integration tests under
`test/integration/`. Each registers via `stagingTest(...)`, which skips with
the explicit reason when no staging backend is configured:

```
Skip: NOT_EXECUTED: no staging SUPABASE_URL/SUPABASE_ANON_KEY dart-defines.
Staging must be provisioned by the owner (docs/WEEKEND_STAGING_SETUP.md).
```

Affected files: `staging_auth_integration_test.dart`,
`staging_discovery_integration_test.dart`,
`staging_profile_integration_test.dart`,
`staging_likes_matches_integration_test.dart`,
`staging_messaging_realtime_integration_test.dart`,
`staging_rls_negative_integration_test.dart`,
`staging_safety_integration_test.dart`,
`staging_account_deletion_integration_test.dart`.

These talk to a REAL staging Supabase project and are deliberately
credential-gated; they are reported as SKIPPED, never as passed. Running them
requires owner-provisioned `--dart-define` staging credentials and is out of
scope for a host `flutter test` run (see
`docs/frontend-autonomy/BACKEND_HANDOFF_REPORT.md`).

## Regression test results

New `test/auth_repository_test.dart` — 8/8 passed (focused run):

```
00:00 +8: All tests passed!
```

Existing `test/profile_viewer_sheet_test.dart` — 8/8 passed (preserved
ProfileViewerSheet clamp widget tests, verified intact).

## Functional coverage (unit/widget level, all passing)

The suite covers, at minimum: authentication wiring and lifecycle, account
deletion result classification, profile schema/validation and image
normalisation/optimisation, discovery/repository mapping, likes/matches and
interactions contracts, chat/messaging, notifications, MFA attempt limiting,
passkey option shaping, security regressions, VPN guards, design system and
visual layout/touch-target assertions, and app-router stability.

Staging-only end-to-end flows (real backend registration/login/deletion,
realtime delivery, RLS cross-account denial) remain NOT EXECUTED on the host
and are represented by the 36 skips above.

## Actual errors

None. No test failure was observed in either the initial or the final full
run. No test assertion was weakened or removed to obtain this result.
