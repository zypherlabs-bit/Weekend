# Final Production Certification — Weekend

**Date:** 2026-12-14 · **Baseline:** `b5ab6a8` + master engineering pass (this change set) · **Branch/PR:** `release/staging-live-verification-v2.10.0` / #7 · **Target:** 2.10.0+24 (version code pending EXT-06)

This is the authoritative certification for the current tree. It replaces
all earlier GO/NO-GO certifications (banner-marked superseded where they
claimed GO). Evidence standard: a gate is GREEN only when every mandatory
criterion passed *with recorded evidence*; external prerequisites that
cannot be supplied from engineering are reported BLOCKED, never rounded up.

## Decisions

| Gate | Decision | Basis (one line) |
|---|---|---|
| **STAGING GO** | **AMBER — BLOCKED (not GREEN)** | Staging harness, guards, workflows and suites are ready and unit/local-verified; no isolated staging project, GitHub `staging` environment, credentials, or physical devices exist, so **no live integration test has run** (EXT-01, EXT-02) |
| **PRODUCTION DEPLOYMENT GO** | **RED — NO-GO** | Blocked by STAGING GO plus unverified backup/restore, unreconciled production migration history, `spatial_ref_sys` vendor disposition, and absent written owner authorization (EXT-03/04/05). **Nothing was deployed** |
| **PUBLIC RELEASE GO** | **RED — NO-GO** | Blocked by production gate, Play Console version-code confirmation (EXT-06), dead public legal URLs + DPDP/GDPR gaps (EXT-07), zero physical-device evidence (EXT-02), and the mislabeled public `v2.10.0` release disposition (EXT-08) |

## What IS certified (code-level, reproduced 2026-12-14)

- Flutter: `flutter analyze` clean; **552 passed / 36 skipped (staging-only) / 0 failed**.
- Database: migrations **001–046** replay cleanly **twice** on disposable PostgreSQL 17 + PostGIS; local real-schema suite **275/275 checks pass** (RLS, column grants, storage scope, discovery safety, blocks, deletion). CI `db-security` runs the same runner incl. PostgREST probes.
- Edge Functions: all 10 pass `deno check`; F1/F2/F3/F14a authorization fixes in place.
- Admin: typecheck clean, 13/13 tests, production build passes, `npm audit` 0; A1–A11 fixed.
- Python: 336 passed / 9 skipped-with-reason / 0 failed.
- CI: actions SHA-pinned, CLI pinned, checksums verified, guards in PR CI, release workflow fail-closed.
- No tracked secrets found (scripted scan); `.env`/keystores remain ignored/untracked; **no production data was read, modified, or deleted in this pass, and `.env` was not read.**

## What is explicitly NOT certified

Live staging behaviour of any kind (auth, RLS under hosted PostgREST, storage, realtime, edge functions, deletion) · physical-device operation incl. passkeys/biometrics · performance/load · backup/restore · production migration state · Play Console state · legal/public-URL readiness. Prior documents claiming any of these (notably the superseded GO certifications and the historically production-run "staging" tests) are **not** relied upon.

## Path to GREEN (owner actions, in order)

1. EXT-01 staging project + protected GitHub environment + secrets → run staging workflow → record evidence in `STAGING_CERTIFICATION_REPORT.md` → **STAGING GO GREEN**.
2. EXT-02 two physical devices through the acceptance matrix.
3. EXT-03 backup verification + restore drill + production history reconciliation; EXT-04 vendor disposition; EXT-05 written authorization + window → dry-run → typed-APPLY deploy of 046 → smoke → **PRODUCTION GO GREEN**.
4. EXT-06 Play version-code confirmation → fresh signed APK/AAB + verification; EXT-07 legal/URL publication + counsel review; EXT-08 mislabeled-release disposition → **PUBLIC RELEASE GO GREEN**.

Until each prerequisite lands, the gates stay exactly as tabled above. Engineering-side remediation for every code-level Critical/High found in this pass is complete and verified; the remaining distance to GREEN is external evidence, not code.
