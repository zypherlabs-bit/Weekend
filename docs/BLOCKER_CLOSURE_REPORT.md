# Production Blocker Closure Report — Weekend

**Date:** 2026-12-15 · **Repository:** `zypherlabs-bit/Weekend` · **PR:** [#7](https://github.com/zypherlabs-bit/Weekend/pull/7) (open, base `master`) · **Branch:** `release/staging-live-verification-v2.10.0` · **Code commit of this pass:** `6377f745d7dc34f217016c0576dc941ffb5ef9f9` (parent `efa9b44226e9a74ddb8bfa583467316384324651`); **documentation commit:** `a09b9da` · **Target:** `2.10.0+24`

This report replaces any earlier blocker register whose claims were not
re-verified against the live repository. Every statement below was checked
against the actual tree, the GitHub API, or an executed local command. No
production or staging project was contacted, no user data was read, modified
or deleted, no credential or `.env` file was read, and no approval gate was
bypassed.

## Gate decisions (unchanged — deliberately not rounded up)

| Gate | Decision | Why |
|---|---|---|
| **STAGING GO** | **AMBER — BLOCKED** | Staging harness, guards, suites and workflow are code-verified, but there is no isolated Supabase staging project, no protected GitHub `staging` environment, no credentials, and no physical devices. No live integration test has run (EXT-01, EXT-02). |
| **PRODUCTION DEPLOYMENT GO** | **RED — NO-GO** | Depends on STAGING GO plus unverified backup/restore, an unreconciled production migration history, the `spatial_ref_sys` vendor disposition, and absent written owner authorization (EXT-03/04/05). **Nothing was deployed.** |
| **PUBLIC RELEASE GO** | **RED — NO-GO** | Depends on production GO, unconfirmed Play version code, unresolved legal substance/owned URLs, zero physical-device evidence, and the mislabeled public `v2.10.0` release (EXT-02/06/07/08). |

These gates cannot be turned GREEN from engineering alone. Doing so would
require fabricating staging, device, backup, vendor, Play Console or owner
evidence, which this pass explicitly does not do.

## What was actually done in this pass

1. **Re-verified the live repository** (branch, HEAD, PR #7, CI history,
   migrations 001–046 with 029 held, docs, workflows) rather than trusting
   earlier reports.
2. **Executed the checks locally:** `flutter analyze` clean; `flutter test`
   552 passed / 36 staging-only skips / 0 failed; admin typecheck clean, 13
   Vitest tests, `npm audit` 0; Node guard + readiness tests 36/36; Python
   328 passed / 26 skipped / 1 genuine FAIL.
3. **Fixed a test-integrity defect:** most Python checks return a
   `CheckResult` instead of asserting, so pytest recorded `FAIL` and
   `NOT VERIFIED` as passes. Pytest now fails on `FAIL`, explicitly skips
   `NOT VERIFIED` with its reason, and only `PASS` counts as a pass. This
   exposed nine hidden failures.
4. **Fixed eight stale/buggy checks** (BOM handling, case-sensitive passkey
   label, search link moved to Explore in the five-tab redesign, compact
   reporter wording with skips, `key.properties` inspected on disk instead of
   in git, checksum path, held migration 029, and Windows UTF-8 decoding).
5. **Protected production:** live Supabase probes now require explicit
   `WEEKEND_ALLOW_LIVE_PROBES=1`; a routine `pytest` run no longer reads
   `.env` to contact the configured (production) project.
6. **Added offline EXT-03 preparation tooling:** fail-closed production
   migration-history reconciliation and backup-evidence validation, with
   unit tests wired into CI.
7. **Verified public policy URLs** with read-only HTTP checks (details in
   EXT-07 below).

## Blocker-by-blocker closure

### EXT-01 — Isolated staging project / protected environment — **OPEN (external)**

- **Verified:** no staging credentials or project exist in this workspace;
  `.github/workflows/staging.yml` is `workflow_dispatch`-only,
  environment-protected, and re-runs target guards immediately before
  `db push`. Guard tests pass 24/24. No live staging run has occurred.
- **Prepared:** `docs/WEEKEND_STAGING_SETUP.md`, `supabase/test/staging/`
  (guard, runner, 10 suites), 36 Flutter staging-integration tests that skip
  by design until defines exist.
- **Exact owner steps:** (1) create a separate Supabase project, never reuse
  production; (2) create GitHub environment `staging` **with required
  reviewers** (referencing it in YAML alone creates it unprotected);
  (3) set `STAGING_SUPABASE_URL`, `STAGING_SUPABASE_ANON_KEY`,
  `STAGING_SUPABASE_SERVICE_ROLE_KEY`, `STAGING_DB_URL` and var
  `STAGING_ALLOWED_PROJECT_REFS`; (4) confirm GoTrue password policy ≥12,
  MFA/passkey and redirect URLs, and bucket MIME/size limits; (5) dispatch
  `Staging Integration` with `apply_migrations=false` first, then with true;
  (6) preserve `reports/staging/` evidence and record it in
  `STAGING_CERTIFICATION_REPORT.md`. **Only then** may STAGING GO turn GREEN.

### EXT-02 — Physical Android devices — **OPEN (external)**

- **Verified:** no physical device evidence exists (`docs/device_test_evidence.json`
  absent). Emulator runs historically recorded in older reports do not
  satisfy the gate.
- **Prepared:** `docs/PHYSICAL_DEVICE_TEST_REPORT.md` template and the
  acceptance matrix (install, upgrade from 2.9.3, passkey/biometric,
  location denial/unavailable, camera QR, notifications, FCM).
- **Exact owner steps:** run the matrix on two devices from different OEMs /
  Android versions (or a cloud device farm), attach the signed v2.10.0+24
  build, and record device model, OS, result and evidence links. No device
  was available in this environment; nothing was fabricated.

### EXT-03 — Backup/restore + production migration history — **ENGINEERING PREPARATION COMPLETE; EVIDENCE OPEN (external)**

- **New, verified tooling** (offline, fail-closed, no credentials read):
  - `supabase/test/production/reconcile_history.mjs` — compares a captured
    `supabase migration list` output against local migrations 001–046,
    treating held 029 as a documented gap; flags missing, unexpected or
    held-but-applied numbers.
  - `supabase/test/production/verify_backup_evidence.mjs` — validates a
    human-attested backup evidence bundle (project ref, operator,
    `<24 h` backup timestamp, integrity check, successful restore drill into
    a *disposable* project, evidence pointer).
  - `supabase/test/production/verify_readiness.test.mjs` — 12 unit tests;
    CI runs all 36 guard/readiness tests (`ci.yml`, admin job).
- **Exact owner steps:** (1) capture read-only history with
  `supabase migration list --db-url "$PRODUCTION_DB_URL" > prod-migrations.txt`
  and run `node supabase/test/production/reconcile_history.mjs --input prod-migrations.txt`;
  (2) confirm backup/PITR entitlement in writing, take/identify a `<24 h`
  backup, restore it into a disposable project, run row-count/RLS smoke checks
  and record `reports/backup/backup_evidence.json` in the format documented in
  `ROLLBACK_AND_DISASTER_RECOVERY.md`; (3) run
  `node supabase/test/production/verify_backup_evidence.mjs --input reports/backup/backup_evidence.json`;
  (4) attach both outputs to the change ticket. Production GO stays RED until
  these artefacts exist. **No production connection was made in this pass.**

### EXT-04 — `spatial_ref_sys` vendor disposition — **OPEN (external)**

- **Verified:** migration 029 is held in `supabase/migrations-held/` and is
  not applied by `db push`. It is documented as vendor-blocked (table owned
  by `supabase_admin`; customer `postgres` cannot enable RLS). The table
  holds EPSG reference metadata only, zero user data.
- **Prepared:** `docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md`; the
  migration-numbering check now recognises 029 as an intentional held gap.
- **Exact owner steps:** open a Supabase support case requesting revocation
  of anon/authenticated `SELECT` on `public.spatial_ref_sys` or a superuser
  path, or sign a written owner acceptance of the residual. Record the
  response in `SECURITY_RISK_REGISTER.md`.

### EXT-05 — Written production authorization + maintenance window — **OPEN (owner)**

- **Verified:** `.github/workflows/production-deploy.yml` is manual,
  environment-protected, concurrency-serialised, dry-run by default, and
  only applies migrations when the operator types `APPLY`; the guard checks
  project ref, DB-URL ref, backup freshness and a SHA/URL evidence pointer.
- **Exact owner steps:** record written authorization naming the exact
  migration set (046 on the reconciled baseline), maintenance window,
  comms plan and rollback decision-maker; create the `production` GitHub
  environment **with required reviewers** and set `PRODUCTION_DB_URL` /
  `PRODUCTION_PROJECT_REF`; dispatch dry-run, review the plan, then dispatch
  `APPLY`. **No deployment was attempted.**

### EXT-06 — Play Console version-code 24 — **OPEN (owner)**

- **Verified:** `pubspec.yaml` declares `2.10.0+24`; the public `v2.10.0`
  GitHub release contains `2.9.3+23` binaries, so it does not prove code 24
  was consumed on Play. No Play Console access exists here.
- **Prepared:** `docs/PLAY_CONSOLE_VERSION_CODE_VERIFICATION.md` with the
  exact Console review steps and the branch/version-bump procedure if 24 is
  already used.
- **Exact owner steps:** in Play Console inspect every release/draft on all
  tracks for version code 24; report "unused" or authorize the next code,
  then rebuild/re-sign and update `release/RELEASE_MANIFEST.md`,
  `SHA256SUMS.txt` and release notes consistently.

### EXT-07 — Legal/privacy substance and URLs — **PARTIALLY CLOSED (URLs verified); SUBSTANCE OPEN (owner + counsel)**

- **Verified live (read-only HTTP, 2026-12-15):** the public GitHub Pages
  policy pages are **live** under the `/pages/` path used by
  `admin/data/policy.json`:
  `privacy.html`, `delete-account.html`, `terms.html`, `dating-safety.html`,
  `child-safety.html`, `community-guidelines.html` all return **HTTP 200**.
  (Earlier reports saying "GitHub Pages 404" used the `/docs/...` path; the
  site is configured with `/docs` as its root, so the correct path is
  `/pages/...`.) Markdown sources under `/Weekend/*.md` also return 200.
- **Still open:** `weekend.app` remains a parked domain, so the canonical
  owned-domain URLs and `legal@weekend.app` contact are not valid; the
  documents still carry a California governing-law/jurisdiction mismatch,
  and DPDP/GDPR rights, grievance officer, retention/export, breach process
  and qualified legal sign-off are unresolved. In-app policy links must be
  reconciled with the published URLs, and the Play Data Safety form must be
  reconciled with the shipped binary (location precision, FCM status, AI
  processors).
- **Exact owner steps:** decide operator identity/jurisdiction/contact;
  publish canonical URLs on an owned domain (or formally accept the GitHub
  Pages URLs); add DPDP/GDPR substance; obtain counsel review recorded in
  `REMEDIATION_TRACKER.md`.

### EXT-08 — Mislabeled public `v2.10.0` release — **OPEN (owner); genuine test finding**

- **Verified live:** `gh release view v2.10.0` shows exactly two assets,
  `app-release.aab` and `app-release.apk`, with **no SHA-256 checksum asset**.
  Independent inspection recorded in `release/release-notes-v2.10.0.md`
  identifies those assets as `2.9.3+23`. With the corrected pytest harness,
  `test_latest_github_release_has_assets` is the suite's one genuine FAIL —
  it is not a stale check and was not suppressed.
- **Exact owner steps:** choose between retaining the release as an
  explicitly labelled audit record or replacing it with owner-approved,
  correctly versioned `2.10.0+24` artifacts after EXT-06, including a
  checksum asset. Until then PUBLIC RELEASE GO stays RED.

## Defects fixed and regression coverage

| Defect | Fix | Regression test |
|---|---|---|
| `CheckResult` FAIL/NOT VERIFIED counted as passes | pytest hooks in `tests/python/conftest.py` | `test_helper_integrity.py::test_check_outcome_*` |
| `dart_defines_dart()` referenced undefined `key` | explicit `key` argument | `test_helper_integrity.py::test_dart_defines_dart_takes_the_key_as_an_argument` |
| UTF-8 BOM in `pubspec.yaml` broke `^name:` check | `utf-8-sig` in `read_text` | `test_helper_integrity.py::test_read_text_strips_a_utf8_bom` |
| Routine pytest contacted production via `.env` | `WEEKEND_ALLOW_LIVE_PROBES=1` opt-in | `test_helper_integrity.py::test_live_probes_are_opt_in` |
| Windows locale codec crashed on Flutter UTF-8 output | explicit UTF-8 in `run_tool` | `test_helper_integrity.py::test_run_tool_decodes_utf8_output` |
| Case-sensitive passkey label / stale search link check | intent-based checks | `test_navigation.py` checks |
| Held migration 029 read as a numbering failure | held migrations accounted for | `test_helper_integrity.py::test_migration_numbering_allows_documented_held_migration` |
| `key.properties` on disk confused with committed | git-tracked + git-ignore check | `test_helper_integrity.py::test_keystore_check_inspects_git_not_the_workspace` |
| Checksum read from volatile local path | committed `release/SHA256SUMS.txt` | `test_helper_integrity.py::test_checksum_record_is_the_committed_manifest` |
| CI comment said chain ended at 045 | corrected to 046 with 029 held | review in `.github/workflows/ci.yml` |

No test, security policy or acceptance criterion was weakened to obtain a
pass. The single remaining failure is a true open blocker (EXT-08).

## Evidence and provenance

- Verification commit: `6377f745d7dc34f217016c0576dc941ffb5ef9f9`
- CI: because `ci.yml` uses `cancel-in-progress: true` per ref, successive
  pushes supersede earlier runs. The two runs triggered by the code commit
  (`49484255543`, `49484246254`) were cancelled by the later documentation
  push; they are **not** evidence of a result. The authoritative run is the
  latest CI run on this branch's HEAD — check the live Actions page for PR #7:
  https://github.com/zypherlabs-bit/Weekend/actions/workflows/ci.yml. Its
  `admin` job includes the 36 guard/readiness tests added in this pass.
- Prior green CI on the audited baseline:
  [run 49246764156](https://github.com/zypherlabs-bit/Weekend/actions/runs/49246764156).
- Local results (`flutter analyze`, `flutter test`, admin typecheck/tests/audit,
  `node --test`, `python -m pytest`) were executed on 2026-12-15 in this
  workspace and reported verbatim, including the one genuine failure.

## Outstanding external dependencies (summary)

Owner: EXT-01 project/environment/secrets, EXT-02 devices, EXT-05
authorization/window, EXT-06 Play code, EXT-07 legal identity/substance,
EXT-08 release disposition. Owner + Supabase: EXT-03 backup/restore and
read-only history, EXT-04 vendor disposition. None of these can be satisfied
from engineering, and none were simulated.
