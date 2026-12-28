# Weekend — Final Certification (Phase D Completion Sprint)

**Date:** 2026-12-13 · **Baseline:** `9658da0` on
`feature/weekend-complete-frontend-replacement` (verified at sprint start:
analyze clean, 508 passed / 36 skipped / 0 failed, `supabase/` clean) ·
**Companion reports:** `WEEKEND_VISUAL_QA_REPORT.md`, `WEEKEND_SECURITY_AUDIT.md`,
`WEEKEND_PERFORMANCE_REPORT.md`, `WEEKEND_INTEGRATION_TEST_REPORT.md`,
`reports/frontend/visual/SCREEN_INVENTORY.md`,
`reports/frontend/visual/END_TO_END_USER_JOURNEYS.md`.

## Verdict

- **Frontend-code certification (executed scope): PASS.**
  `flutter analyze` clean · **541 passed / 36 skipped / 0 failed** · debug APK,
  release APK (103.9 MB) and AAB (83.3 MB) built · admin typecheck + 9/9 tests +
  production build pass · 25 of 36 staging tests executed against the configured
  backend (18 PASS) · every reachable screen captured with genuine device evidence
  and visually inspected; all reproducible visual/functional defects found were
  fixed and re-verified (V-001…V-011, F-021, F-023, F-024-frontend, F-025/F-026).
- **Overall production release: NO-GO.** Two inherited backend defects block
  release and are owner-actionable with single migrations (specified in the
  Integration/Security reports):
  1. **SEC-01** — raw `latitude/longitude` SELECT-able cross-account (privacy).
  2. **F-022** — `submit_report` inverted availability check; reporting is broken
     for every active user (safety).
  Plus owner-config items: enable anonymous sign-in or remove Guest (F-024),
  provision staging C/D accounts + valid Management token + test mail domain
  (unblocks AUTH-01, MSG-04, SAFETY×4, RLS×2, deletion suite), and physical-device
  performance verification (NOT_TESTED).

Numeric gate summary: mandatory staging/device verification is **partially**
missing (C/D suites, deletion execution, hardware perf), so per instructions no
GO is issued for production. The frontend PASS above is explicitly scoped to
executed evidence.

## Acceptance criteria checklist (§13)

| Criterion | Status | Evidence |
|-----------|--------|----------|
| Every route inventoried | PASS | SCREEN_INVENTORY.md (26 routes + splash + sheets/dialogs) |
| Every major screen genuine visual evidence | PASS | 57 canonical captures, pixel-validated |
| Every major screen inspected | PASS | Visual QA report screen table |
| All critical visual defects fixed | PASS | V-001…V-011 (V-007b/V-009/V-010 trivial open) |
| Primary buttons/interactions work | PASS | tour-verified taps (send, join, block/unblock, upload, filters…) |
| Five primary tabs work | PASS | Discover/Explore/Likes/Chats/Profile on device |
| Profile creation/editing | PARTIAL | Edit screen + photo upload verified; full save gated by 4-photo rule (by design); signup completion BLOCKED (mailer) |
| Discovery and matching | PASS | live deck, Likes→match verified |
| Messaging incl. pagination | PASS | UI send + MSG-01/02/03 + unit tests; >50 scroll unit-only |
| Weekend Plans | PASS (join) | browse + join/leave persisted; create NOT_TESTED |
| Notifications to configured extent | PASS* | centre + tap-through PASS; push delivery NOT_TESTED (no FCM config; local-only honest state) |
| Privacy and safety workflows | PARTIAL | block/unblock PASS; report FAIL (backend F-022); deletion BLOCKED |
| Backend integration verified | PARTIAL | 18 staging PASS; 11 BLOCKED (C/D/mailer) |
| No critical security issue unresolved | **FAIL** | SEC-01 + F-022 open (backend) |
| Performance checks with measurements | PARTIAL | emulator/host measurements recorded; hardware NOT_TESTED |
| Automated regression passes | PASS | 541/36/0 + admin 9/9 |
| Android release builds verified | PASS | release APK + AAB built; package/non-debuggable verified; installed/launched (debug on device; release not installed this sprint) |
| Admin build and tests pass | PASS | typecheck, 9/9, `next build` |
| Outstanding risks recorded | PASS | this report + companion reports |

## Sprint changes (frontend only; `supabase/` untouched)

- Chat: cursor pagination + bounded Realtime window + subscription lifecycle
  (`message_repository.dart`, `chat_screen.dart`, `test/chat_pagination_test.dart`).
- Capture unblock (debug-only): FLAG_SECURE debuggable gate (`MainActivity.kt`),
  Skia-for-QA source set (`src/debug/AndroidManifest.xml`).
- Visual fixes: location banner in-flow (V-001), Load-older derived visibility
  (V-002), docked edit save bar (V-004), tab contrast (V-005), filters title (V-006),
  viewer duplicate photo (V-007), blocked-dialog rewrite ×2 implementations
  (V-008/F-025/F-026), photo-count copy (V-011).
- Reachability: Search entry (Explore header), Notifications tile (Settings)
  (F-021); forgot-password guest-route fix (F-023); guest-error surfacing (F-024).
- Test infra: staging harness plugin mock (F-019), AUTH-01 domain (F-020),
  MSG/LIKES setUp ordering + MSG contract alignment.

## Release blockers (owner actions, in order)

1. Apply SEC-01 column-grant migration; re-run PROFILE-03.
2. Apply F-022 `submit_report` predicate migration; re-run SAFETY-02 + device report.
3. Decide Guest: enable anonymous sign-ins **or** remove entry (F-024).
4. Provision staging project/accounts C/D + Management token + test email domain;
   run remaining 11 staging tests incl. deletion suite.
5. Physical-device pass: performance (startup/frames/memory), push delivery if
   FCM is configured, landscape, passkey/biometric enrolment.
6. Install + smoke the **release** APK/AAB on device (debug-only exercised here).

---

# Phase J update (2026-12-13) — backend security remediation

## Verdict

**Production: NO-GO.** The two critical backend findings now have proven root
causes, reviewed migrations and reproducible local SQL evidence, but neither is
deployed or live-verified. No owner-controlled credential in this environment
can deploy them (both Management tokens → `401`; pooler DB password →
authentication failed), and no staging project exists.

## Gate summary

| Production GO requirement | Status | Evidence |
|---|---|---|
| SEC-01 fixed and live-verified | **FAIL** | Migration 039 written + local harness PASS; live REST probe still returns B's coordinates to A (HTTP 200) |
| F-022 fixed and live-verified | **FAIL** | Migration 040 written + local harness matrix PASS; live no-write probe still `Profile unavailable` |
| No unresolved critical security exposure | **FAIL** | SEC-01 and F-022 remain live until 039/040 are deployed |
| Mandatory staging integration journeys passed | **BLOCKED** | No staging project/C/D accounts; AUTH-01, MSG-04, SAFETY×4, RLS×2, deletion unexecuted |
| Account deletion verified | **BLOCKED** | No disposable staging account; production probe accounts must not be deleted |
| Required physical-device checks passed | **NOT_TESTED** | Only an emulator is attached; full journeys require real hardware |
| Release artifacts independently verified | **PARTIAL** | APK/AAB rebuilt, badging checked, release APK installed + launched on emulator; no external independent verifier and no physical-device run |

## What changed this phase

- `supabase/migrations/039_profile_coordinate_column_grants.sql` (SEC-01):
  revokes the table-level SELECT re-introduced by migration 023 and restores the
  coordinate-free column allow-list, with self-verifying guards and a view audit.
- `supabase/migrations/040_submit_report_target_eligibility.sql` (F-022):
  corrects the inverted target check (live profile required; deleted/banned
  registry rejected) without weakening any other validation.
- `supabase/test/phase_j/` local PostgreSQL harness + pre-fix fixture
  (transcript: `reports/phase-j/sql_harness_evidence.txt`).
- `tool/phase_j/probe_sec01.ps1` / `probe_f022.ps1` read-only live probes.
- `lib/config/feature_flags.dart` and onboarding gate: guest entry hidden unless
  explicitly enabled (no dead button); `test/onboarding_guest_entry_test.dart`.
- LIKES-02 staging-test state reset.
- No Android application ID change; no production data changed; no secrets
  printed or committed.

## Regression evidence

- `flutter analyze`: clean.
- Flutter suite: **543 passed / 36 skipped / 0 failed**.
- Admin: typecheck clean, **9/9** unit tests, production `next build` succeeds.
- Android release artifacts rebuilt:
  - `app-release.apk` **103.9 MB**;
  - `app-release.aab` **83.3 MB**.
  - `aapt` badging: package `com.zypherlabs.weekend`, versionName `2.10.0`,
    versionCode `24`, targetSdk 36; no `application-debuggable` flag.
  - Release APK installed and launched on the attached emulator
    (`sdk_gphone64_x86_64`, Android 16 / API 36, Google). UI hierarchy
    (`reports/phase-j/device_release_window.xml`) shows no "Explore as Guest"
    entry while "Already have an account? Sign in" and "Next" are present.
  - This is emulator evidence, not physical-device certification.
- SQL harness: every post-fix SEC-01/F-022 probe PASS; the only pre-fix
  vulnerability marker is the documented "BEFORE" result.
- Optional Python static-check suite: **330 passed / 14 failed / 1 skipped**.
  The 14 failures are pre-existing stale expectations of the pre-rebuild
  layout (for example `tests/python/test_profile_card.py` still reads the
  deleted `lib/widgets/discovery_card.dart`), not Phase J regressions; they are
  recorded, not counted as PASS.

## Exact owner actions to reach GO

1. Rotate `SUPABASE_ACCESS_TOKEN` (or provide a working DB connection string).
2. Approve applying 039 and 040 to a **staging** project; then re-run PROFILE-03
   (A/B) and SAFETY-02, plus the C/D suites.
3. Provision staging C/D accounts and a valid test mail domain (AUTH-01).
4. After staging PASS, approve production deployment and re-run the live probes.
5. Execute the deletion suite on disposable staging accounts and the physical
   device checklist, then re-issue this certification.

The Phase J artifacts are complete and reviewable; only owner-controlled
credentials, staging infrastructure and production approval are missing.

## Phase K update (2026-12-13)

**Verdict: NO-GO.** Phase K re-verified the baseline and executed every task
that does not require owner access:

- Both live defects were **reproduced again** (SEC-01: A read B's coordinates,
  HTTP 200; F-022: active target returned `Profile unavailable`).
- Supabase access is still unavailable: both stored Management API tokens
  return HTTP 401 and the direct database host does not resolve.
- No staging project exists; no C/D accounts; no test mail domain.
- Only an emulator is attached; physical-device verification is not claimed.
- Migrations 039/040 were re-proven locally (both directions, alternate paths,
  idempotency) and reviewed with checksums.
- `flutter analyze` clean; **543 passed / 36 skipped / 0 failed**; admin
  typecheck + 9/9 tests + production build pass; release APK installed and
  launched on the emulator.

Full report: `reports/phase_k/PHASE_K_FINAL_REPORT.md`. Production remains
NO-GO until 039/040 are deployed and independently live-verified.
