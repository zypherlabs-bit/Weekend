# Production Readiness Matrix — Weekend

**Date:** 2026-12-14 · **Release target:** 2.10.0+24 (version code subject to Play Console confirmation, EXT-06)

Legend: ✅ verified this pass · 🚧 code-ready, live evidence pending · ❌ blocked · ⏸ accepted residual with plan

| # | Criterion | Status | Evidence / blocker |
|---|---|---|---|
| 1 | `flutter analyze` clean | ✅ | Local run 2026-12-14 |
| 2 | Flutter tests pass (no silent skips counted as passes) | ✅ | 552 pass / 36 staging-integration skipped (by design) |
| 3 | Admin typecheck + tests + build + audit | ✅ | 13 Vitest, build PASS, audit 0 |
| 4 | Full migration chain replays (001–046, idempotent) | ✅ | Local PG17+PostGIS suite 275 checks; CI `db-security` |
| 5 | RLS/column-grant/function-privilege/storage tests | ✅ (local) / 🚧 (live staging) | Local suites 20/25/30/40/50/60; live needs EXT-01 |
| 6 | No unresolved Critical/High code findings | ✅ (code) | F1/F2/FL-01/S1 fixed; Highs remaining are external gates, not code defects |
| 7 | Auth flows (register/login/verify/recovery/MFA/passkey/session revoke/deletion) | 🚧 | Code fixed FL-02/FL-11; live verification needs staging (EXT-01). Passkey RP/assetlinks publication is ops (needs owned domain or Supabase host assetlinks) |
| 8 | Discovery/likes/matches/messaging vs real backend | 🚧 | Client on RPCs; local DB suite covers logic; live needs EXT-01 |
| 9 | Photo pipeline (magic/decode/EXIF/size/ownership/private bucket) | ✅ code / 🚧 live bucket limits | 046 + edge; bucket MIME/size enforcement to confirm on staging |
| 10 | Admin authorization (every endpoint) | ✅ code | Server actions self-defend; A1–A11 fixed; live endpoint fuzz needs staging admin deployment |
| 11 | Location privacy (no precise coords out; coarse display; consent paths) | ✅ code / 🚧 live | 046 RPCs + client buckets; device permission flows need EXT-02 |
| 12 | Physical-device testing (≥2 devices, install+upgrade) | ❌ | EXT-02 — zero device tests ever executed |
| 13 | Performance/load within documented targets | ❌ | No measurements exist (`PERFORMANCE_REPORT.md`); needs staging (EXT-01) |
| 14 | Backup verified <24h + restore tested | ❌ | EXT-03 |
| 15 | Production migration history reconciled (read-only) | ❌ | EXT-03 |
| 16 | `spatial_ref_sys` vendor disposition | 🚧 | Support request prepared (EXT-04); signed URLs/bucket policy verified locally |
| 17 | Deployment dry-run + rollback rehearsal | 🚧 | Workflows + runbook ready; never executed (no approval) |
| 18 | CI: PR gates, pinning, least-privilege, fail-closed | ✅ | SHA-pinned actions, guard tests in CI, release fail-closed |
| 19 | Fresh signed APK/AAB + signature/checksum verification | 🚧 | Awaiting EXT-06 (version code) then owner-approved build; Guava fix IS in tree (constraints pin) |
| 20 | Play Console version-code uniqueness | ❌ | EXT-06 |
| 21 | Public legal URLs live + DPDP/GDPR substance | ❌ | EXT-07 (`PRIVACY_AND_COMPLIANCE.md`) |
| 22 | Store data-safety accuracy | 🚧 | Doc exists; must be reconciled after EXT-07 fixes + FCM status |
| 23 | Mislabeled public v2.10.0 GitHub release | ❌ | Confirmed live 2026-12-15: only `app-release.apk`/`.aab`, **no checksum asset**; 2.9.3+23 binaries. Owner disposition EXT-08 pending; this is the suite's one genuine FAIL |
| 24 | Offline production history reconciliation tool | ✅ | `supabase/test/production/reconcile_history.mjs` + 12 unit tests; no credentials read; handles held 029 |
| 25 | Backup-evidence validation tool | ✅ | `supabase/test/production/verify_backup_evidence.mjs`; validates <24h, integrity, disposable restore drill; evidence bundle still owner-supplied |
| 26 | Public policy pages reachable | ✅ (GitHub Pages) / ❌ (owned domain) | `/pages/*.html` verified HTTP 200 on 2026-12-15; `weekend.app` parked and legal substance remain EXT-07 |

**Test-count correction (2026-12-15):** the Python suite's earlier "336 passed /
0 failed" figure was inflated because check functions returned `FAIL` / `NOT
VERIFIED` values that pytest treated as passes. The conftest hooks now enforce
statuses: honest result is **328 passed / 26 skipped / 1 genuine FAIL** (EXT-08).
No acceptance criterion was weakened to produce this number.

## Gate roll-up

| Gate | Status | One-line basis |
|---|---|---|
| **STAGING GO** | **AMBER** | Harness/guards/workflows ready and unit-verified; no staging project/environment/credentials exist (EXT-01), no devices (EXT-02) |
| **PRODUCTION DEPLOYMENT GO** | **RED** | Blocked by STAGING GO + EXT-03/04/05 |
| **PUBLIC RELEASE GO** | **RED** | Blocked by production + EXT-02/06/07/08 |

Statuses follow the rule: a gate is GREEN only when every mandatory criterion passed with recorded evidence. AMBER = ready pending external prerequisites. RED = blocked by unmet prerequisites.
