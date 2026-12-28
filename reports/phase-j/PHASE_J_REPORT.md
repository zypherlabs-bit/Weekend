# Weekend Phase J - Backend Security Remediation and Production Readiness

**Date:** 2026-12-13
**Branch:** `feature/weekend-complete-frontend-replacement` (existing work preserved)
**Scope:** SEC-01, F-022, guest decision, staging, integration verification,
physical-device verification, regression, final certification.

## Verdict

**Production: NO-GO.** Critical backend fixes are implemented and proven in a
local PostgreSQL harness, but they are not deployed or live-verified. No valid
owner credential for deployment exists in this environment and no staging
project is provisioned.

The frontend/regression work is green:
`flutter analyze` clean · **543 passed / 36 skipped / 0 failed** · admin
typecheck + **9/9** tests + production build pass.

## Step status

| Step | Status | Detail |
|---|---|---|
| 1. SEC-01 location privacy | **FAIL (live) / BLOCKED (deploy)** | Root cause proven (migration 023 table-level SELECT). Migration 039 written and harness-verified. Live probe still exposes B's coordinates to A. |
| 2. F-022 report submission | **FAIL (live) / BLOCKED (deploy)** | Inverted `auth_user_state` check confirmed. Migration 040 written and harness-verified. Live no-write probe still `Profile unavailable`. |
| 3. Guest authentication decision | **PARTIAL** | Product feature exists in code/docs but the backend has anonymous sign-ins disabled. Guest entry now hidden by default (`GUEST_MODE_ENABLED=false`) with a regression test; enabling it needs owner backend config + abuse protection. |
| 4. Staging environment | **BLOCKED** | No staging project, no C/D accounts, Management API tokens 401, pooler password rejected. |
| 5. Integration verification | **BLOCKED** | AUTH-01, MSG-04, SAFETY, RLS, deletion cannot run without staging/C/D. LIKES-02 test-state fix implemented but not executable. PROFILE-03/SAFETY-02 post-fix verification needs deployed migrations. |
| 6. Physical-device verification | **NOT_TESTED** | Only an emulator is attached. Launch smoke passed; full journeys need real hardware and live staging accounts. |
| 7. Regression | **PASS (required gates)** | Flutter analyze + 543/36/0, admin typecheck/9-9/build, APK+AAB rebuild. Optional Python static suite: 330 passed / 14 failed / 1 skipped, all 14 stale pre-rebuild expectations (e.g. it reads the deleted `lib/widgets/discovery_card.dart`), unrelated to Phase J. |
| 8. Final certification | **DONE (NO-GO)** | All required reports updated; GO gates remain open. |

Test-only corrections prepared but not executable without staging: the
LIKES-02 A/B pair reset and the RLS-negative update assertion (a PostgREST
update filtered by RLS returns zero rows rather than throwing, so the test now
asserts emptiness).

## Evidence index

- `reports/phase-j/sql_harness_evidence.txt` - full PostgreSQL harness transcript.
- `supabase/test/phase_j/phase_j_harness.sql` - reproducible harness.
- `supabase/test/phase_j/00_submit_report_original.sql` - F-022 pre-fix fixture.
- `tool/phase_j/probe_sec01.ps1` - live SEC-01 probe (read-only).
- `tool/phase_j/probe_f022.ps1` - live F-022 probe (no write possible).
- `reports/phase-j/device_smoke_window.xml` - emulator UI hierarchy.
- `WEEKEND_SECURITY_AUDIT.md`, `WEEKEND_INTEGRATION_TEST_REPORT.md`,
  `WEEKEND_FINAL_CERTIFICATION.md` - Phase J sections.

## Live probe results (configured project, synthetic probe accounts)

```text
SEC-01  A reads B coordinates (cross-account): HTTP 200; row-count=1; coordinates-returned=True
SEC-01  A reads B public columns (control):     HTTP 200; row-count=1; coordinates-returned=False
F-022   submit_report(active target, invalid category): HTTP 400; server message: Profile unavailable
```

The F-022 probe uses an invalid category so it cannot insert a report in either
the broken or fixed state: it only reveals which check runs first.

## Remediation design

- **039** revokes table-level and per-column SELECT on `profiles.latitude/longitude`
  from `anon`, `authenticated` and `PUBLIC`, restores the coordinate-free column
  allow-list, keeps column-scoped UPDATE for the owner's own location, and
  self-verifies (fails if the exposure survives, if a public column is
  over-revoked, or if a view exposes coordinates).
- **040** requires a live profile row and rejects the deleted/banned registry,
  leaving self-report rejection, category validation, 20/day rate limit,
  duplicate absorption and grants unchanged.

## Exact owner actions to unblock

1. Rotate `SUPABASE_ACCESS_TOKEN` (both stored tokens return 401) or provide a
   working database connection string.
2. Provision a separate staging project and disposable C/D accounts
   (`docs/WEEKEND_STAGING_SETUP.md`), plus a valid test mail domain for AUTH-01.
3. Approve applying 039/040 to staging; re-run PROFILE-03, SAFETY-02 and the
   C/D suites.
4. Approve production deployment after staging PASS; re-run the live probes.
5. Run the deletion suite and physical-device checklist.

No production data was changed. No secret is printed or committed.
