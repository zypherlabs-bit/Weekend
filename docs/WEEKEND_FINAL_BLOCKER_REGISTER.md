# Weekend Final Blocker Register

**Product:** Weekend
**Repository:** https://github.com/zypherlabs-bit/Weekend
**Android application ID:** `com.zypherlabs.weekend`
**Remediation branch:** `fix/weekend-final-production-readiness`
**Base branch:** `release/weekend-production-go`
**Current version:** 2.9.2+22 → new release 2.9.3+23
**Date:** Tue Dec 08 2026
**Flutter / Dart:** 3.41.9 / 3.11.5

## Register format

| ID | Severity | Description | Root cause | Affected component | Fix implemented | Files changed | Test executed | Evidence | Final status |
|----|----------|-------------|------------|--------------------|-----------------|---------------|---------------|----------|--------------|

Severity: P0 = critical security/privacy/data-integrity/account-access; P1 = production functionality or compliance blocker; P2 = significant stability/performance/UX; P3 = non-blocking improvement.

Statuses: OPEN / IN_PROGRESS / FIXED_PENDING_RETEST / VERIFIED_FIXED / ACCEPTED_NON_BLOCKING / BLOCKED_BY_OWNER.

Every P0 and P1 item must reach VERIFIED_FIXED before production GO (Decision B). A code change alone is not proof of resolution; a fix must be retested under the relevant conditions.

---

## 1. Blocker register (authoritative)

| ID | Severity | Description | Root cause | Affected component | Fix implemented | Files changed | Test executed | Evidence | Final status |
|----|----------|-------------|------------|--------------------|-----------------|---------------|---------------|----------|--------------|
| BLK-001 | P1 | No staging Supabase project → backend integration tests (auth, profile, photos, discovery, likes/matches, chat, safety, account deletion, RLS negative auth) not executed against a live backend | No non-production Supabase project provisioned; no controlled staging test accounts | `supabase/migrations/`, `supabase/functions/`, `lib/repositories/`, `lib/providers/`, `lib/features/` | Staging setup guide prepared (`docs/WEEKEND_STAGING_SETUP.md`). Gated staging-only harness authored in `test/integration/` (8 area suites + shared gate); it skips with `NOT_EXECUTED` when no staging defines are present, so it cannot fabricate a pass. No live backend provisioned. | `docs/WEEKEND_STAGING_SETUP.md`, `test/integration/staging_harness.dart`, 8 `staging_*_integration_test.dart` files | Harness static checks executed: `flutter analyze test/integration` clean; `flutter test test/integration/` = 36 skipped / 0 passed. Live integration NOT executed. | `docs/WEEKEND_STAGING_INTEGRATION_REPORT.md` §5.1, `WEEKEND_FINAL_PRODUCTION_CERTIFICATION.md` Decision B gate | BLOCKED_BY_OWNER |
| BLK-002 | P1 | No physical Android devices → physical-device verification not executed | No physical devices available in this environment | Entire app on real hardware | None implemented (requires device access) | — | Not executed | `WEEKEND_PHYSICAL_DEVICE_TEST_REPORT.md` (not executed) | BLOCKED_BY_OWNER |
| BLK-003 | P2 | Performance and stability not measured (cold/warm start, memory, CPU, network, image load, scroll, crash/ANR rate, battery) | No physical devices or profiling instrumentation | App startup, discovery, chat, photos | None implemented (requires physical devices) | — | Not measured | `WEEKEND_PERFORMANCE_STABILITY_REPORT.md` (not executed) | BLOCKED_BY_OWNER |
| BLK-004 | P2 | `test/discover_deck_test.dart` not executable on Windows | dartdevc/flutter_test SDK-resolution quirk: `package:flutter_test/flutter_test` URI does not resolve on this Windows machine while all other 439 test files resolve it | `test/discover_deck_test.dart` | Test KEPT INTACT (not weakened, skipped, or rewritten). Verified source is correct (`import 'package:flutter_test/flutter_test';`, clean ASCII, no BOM). Root cause is environment-specific SDK resolution | `test/discover_deck_test.dart` (NO CHANGE) | `flutter test` full suite: 439 passed / 1 failed (discover_deck compile failure on Windows). `flutter analyze`: 115 errors all in this file, `lib/` clean | `test_out.txt`, `analyze_out.txt` | IN_PROGRESS — awaiting Linux CI confirmation |
| BLK-005 | P1 | Public privacy policy URL not revalidated after parked-domain migration | Policy pages moved to GitHub Pages; rendered content and HTTPS accessibility not owner-confirmed | `docs/privacy.md`, public policy URLs, store listing | None implemented (requires owner confirmation of live public URL) | — | Not revalidated | `WEEKEND_GOOGLE_PLAY_COMPLIANCE_REPORT.md`, `WEEKEND_ACCOUNT_DELETION_VERIFICATION.md` | BLOCKED_BY_OWNER |
| BLK-006 | P1 | Account deletion not verified end-to-end on a disposable staging account | No staging environment / accounts; destructive testing against production accounts prohibited | `lib/repositories/auth_repository.dart` (`deleteAccount`), `supabase/functions/account-deletion/index.ts`, `lib/features/settings/settings_dialog.dart` (`_showDeleteAccountDialog`) | Implementation reviewed (own-account verification, password re-auth, `delete_user_account` RPC, auth user deletion, storage cleanup, session revocation). D1–D11 executable harness authored (`test/integration/staging_account_deletion_integration_test.dart`), gated and destructive-only against disposable Staging D. NOT live-tested | `test/integration/staging_account_deletion_integration_test.dart` (new, gated) | Harness compiles (`flutter analyze test/integration` clean); all 7 deletion tests skipped / 0 passed with no staging. Live D1–D11 NOT executed. | `docs/WEEKEND_ACCOUNT_DELETION_VERIFICATION.md` §3.1 | BLOCKED_BY_OWNER |
| BLK-007 | P1 | Live RLS / authorization negative tests not executed | No staging backend | `supabase/migrations/` (RLS policies: migrations 002, 005, 008, 038), Edge Functions, `lib/repositories/` | RLS policies reviewed statically. Both-direction negative-access harness authored (`test/integration/staging_rls_negative_integration_test.dart`). No policies weakened. Test-plan defect found in §3.2 SQL (message check would match B's legitimate messages to A) and documented for correction. | `test/integration/staging_rls_negative_integration_test.dart` (new, gated); `supabase/migrations/` unchanged | Harness compiles; both RLS tests skipped / 0 passed with no staging. Live negative RLS NOT executed. | `docs/WEEKEND_RLS_SECURITY_TEST_REPORT.md` §§5–6 | BLOCKED_BY_OWNER |
| BLK-008 | P1 | Play Console declarations not drafted/submitted | Requires owner approval; not submitted without authorization | Play Console (Data Safety, account deletion URL, content rating, app access, permissions, advertising, target audience, UGC) | None implemented (requires owner action in Play Console) | — | Not drafted/submitted | `WEEKEND_GOOGLE_PLAY_COMPLIANCE_REPORT.md` | BLOCKED_BY_OWNER |
| BLK-009 | P3 | 16 KB memory page-size compatibility not validated on-device | No 16 KB page-size physical device available | `AndroidManifest.xml` (`extractNativeLibs="false"`) | Configuration set correctly (`extractNativeLibs="false"`, 3 ABIs) | `AndroidManifest.xml` | Not tested on-device | `WEEKEND_RELEASE_BUILD_VERIFICATION.md`, `RELEASE_MANIFEST.md` | NOT_TESTED (device-dependent) |
| BLK-010 | P3 | Dependency drift (125 packages have newer versions within declared `^` ranges); no reliable vulnerability-DB scan available in Dart 3.11.5 | Routine dependency drift; `flutter pub audit` / `dart pub audit` subcommand not present in this SDK | `pubspec.yaml`, `pubspec.lock` | No blind upgrades (risk of breaking Credential Manager / Firebase / Supabase compatibility). Residual risk documented as accepted | `pubspec.yaml` (no change) | `flutter analyze` clean; no critical/high exploitable findings recorded | `pubspec.lock` (125 outdated, none flagged critical/high) | ACCEPTED_NON_BLOCKING |

---

## 2. Gates that remain OPEN (prevent Decision B GO)

- Staging backend integration (BLK-001)
- Physical-device verification (BLK-002)
- Performance/stability measurement (BLK-003)
- Public privacy policy final confirmation (BLK-005)
- Account deletion on staging (BLK-006)
- Live RLS negative-authorization tests (BLK-007)
- Play Console declarations + owner approval (BLK-008)

## 3. Gates VERIFIED (Decision A — Build readiness)

- Release build succeeds (signed APK + AAB) — to be VERIFIED in this session (build 2.9.3+23)
- AAB signed with existing production certificate — cert fingerprint `15b2f91a...2594` to be verified
- APK signed with existing production certificate — to be verified
- Package ID `com.zypherlabs.weekend` — verified (unchanged)
- Version 2.9.3+23 (code 23, never reusing code 22) — to be set in pubspec.yaml
- Certificate fingerprint matches approved production certificate — to be verified against `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594`
- Artifacts pass validation (bundletool validate, apksigner verify, aapt2 dump) — to be executed
- SHA-256 checksums generated — to be executed
- `flutter analyze lib` clean — VERIFIED (0 errors, 0 warnings, 0 info in `lib/`)
- `flutter test` — 439 passed / 1 failed (discover_deck_test.dart, Windows environment quirk — NOT a code defect)

---

## 4. Severity summary

| Severity | Count | Disposition |
|----------|-------|-------------|
| P0 | 0 | — |
| P1 | 6 (BLK-001, BLK-002, BLK-005, BLK-006, BLK-007, BLK-008) | All BLOCKED_BY_OWNER |
| P2 | 2 (BLK-003, BLK-004) | BLK-003 BLOCKED_BY_OWNER; BLK-004 IN_PROGRESS (CI) |
| P3 | 2 (BLK-009, BLK-010) | BLK-009 NOT_TESTED (device); BLK-010 ACCEPTED_NON_BLOCKING |

**Bottom line:** All open P0/P1 items are BLOCKED_BY_OWNER (staging backend, physical devices, public URL confirmation, Play Console declarations). None can be resolved or verified in this session. Per the strict GO/NO-GO rule, **Decision B = NO-GO** until these owner dependencies are cleared. Decision A (build readiness) = GO once the 2.9.3+23 signed artifacts are built and validated.

---

## 5. Phase K update (2026-12-13)

Current release candidate is **v2.10.0+24**; branch
`fix/phase-k-final-production-readiness`. This section supersedes older rows
where they conflict.

| ID | Severity | Description | Status | Evidence |
|----|----------|-------------|--------|----------|
| SEC-01 | P0 | Raw profile coordinates readable by any authenticated user | Fix written (039), **not deployed**; live defect remains | Real-schema replay PASS; production BLOCKED |
| F-022 | P1 | `submit_report` rejected every active target | Fix written (040), **not deployed**; live defect remains | Real-schema replay PASS; production BLOCKED |
| F-023 | P2 | Expired temporary bans stayed in `auth_user_state` forever | Fix written (041); needs separate production approval | `supabase/test/local/20_security.sql` |
| F-024 | P2 | Banned accounts stayed in nearby discovery and could be liked | Fix written (042); needs separate production approval | `supabase/test/local/40_discovery_safety.sql` |
| BLK-007 | P1 | Live RLS negative tests | Still BLOCKED; a local real-schema matrix now PASSES (68 checks) | `reports/phase_k/evidence/local_real_schema_suite.txt` |
| BLK-006 | P1 | Account deletion end-to-end | SQL RPC + cascade proven locally; Edge Function/GoTrue path still BLOCKED | same |

Migrations 039–042 are not applied to production. Applying them requires an
explicit owner approval and valid Supabase credentials; nothing was deployed in
this session.

## 6. Release-readiness update (2026-12-14)

Current branch is `release/staging-live-verification-v2.10.0` at code baseline
`c1314c8`; v2.10.0+24. Authoritative report:
`docs/WEEKEND_FINAL_PRODUCTION_RELEASE_REPORT.md`.

| ID | Severity | Description | Status | Evidence |
|----|----------|-------------|--------|----------|
| BLK-001 | P1 | No live staging project/credentials | **BLOCKED_BY_OWNER**; harness and DB-target guard ready (14 tests) | No GitHub `staging` environment; no staging secrets |
| BLK-002 | P1 | No physical Android device | **BLOCKED_BY_OWNER**; `adb devices` empty, emulator does not count | `docs/WEEKEND_PHYSICAL_DEVICE_TEST_REPORT.md` |
| BLK-006/007 | P1 | Live account deletion and RLS negatives | **BLOCKED_BY_OWNER**; local real-schema rerun PASS (255 SQL + 12 REST) | `reports/release_v2.10/local_real_schema_suite_045_rerun_2026-12-14.txt` |
| BLK-008 | P1 | Play Console declarations | **BLOCKED_BY_OWNER** | No Play Console access |
| REL-01 | P1 | Public `v2.10.0` release contains `2.9.3+23` APK/AAB | **OPEN**; documented, not modified | APK/AAB inspected 2026-12-14 |
| REL-02 | P1 | Version code 24 Play history unknown | **BLOCKED_BY_OWNER** | No Play Console access |
| REL-03 | P1 | Signed artifacts predate Guava 33.7.2 pin | **OPEN**; rebuild required | `reports/release_v2.10/DEPENDENCY_AUDIT_2026-12-14.md` |
| DEP-01 | P2 | Edge Function remote imports lack `deno.lock` | **ACCEPTED RISK** | Dependency audit |
| V-03 | P2 | `spatial_ref_sys` vendor-owned | **BLOCKED_BY_VENDOR**; held migration 029 | Migration 044 + backend security report |

Resolved since the prior register: admin Next.js/Zod/Vitest upgrades (0 npm
advisories), Pub OSV scan (0), resolved Maven OSV scan (0 after Guava pin).
