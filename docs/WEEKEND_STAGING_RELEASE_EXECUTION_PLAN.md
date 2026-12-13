# Weekend Staging / Live Verification & Release Execution Plan

- **Repository:** `zypherlabs-bit/Weekend`
- **Baseline branch:** `fix/phase-k-final-production-readiness` @ `c5b8b58`
- **Working branch:** `release/staging-live-verification-v2.10.0`
- **Existing PR:** #6 (OPEN, base `master`, mergeable, no reviews, CI in progress at baseline)
- **Application version:** `2.10.0+24`
- **Date:** 2026-12-13

This plan tracks the outstanding gates for a production release of Weekend. It is
updated with evidence as each gate is executed. A gate is only marked PASS when
the evidence is reproducible and stored in the repository (or linked CI run).

---

## 1. Environment separation (non-negotiable)

| Environment | Identity | Status | Use |
|---|---|---|---|
| Local | Disposable PostgreSQL 17 + PostGIS on `127.0.0.1:55432` (`weekend_local`) | AVAILABLE | Migration replay, SQL/PostgREST security suite |
| Staging | Dedicated Supabase project | **NOT PROVISIONED / NO CREDENTIALS** | Live auth, storage, realtime, Edge Function integration |
| Production | Supabase project `ocypgybqfushqfzisnvs` (name `weekend`) | IDENTIFIED, NOT AUTHORIZED | Genuine user data. No automated test may touch it. |

The local `.env` on this machine points at the **production** project
(`ocypgybqfushqfzisnvs`). It is therefore treated as a production credential
file: no harness in this work reads it, and no test is executed with it.

Any staging operation must first positively verify the project reference against
the staging-only allowlist and refuse otherwise (`supabase/test/staging/`).

---

## 2. Baseline evidence

| Item | Baseline |
|---|---|
| HEAD commit | `c5b8b58` |
| Commits after baseline | none at start |
| PR #6 checks | `admin` PASS; `build-and-test` in progress |
| Latest completed CI | run `49138078351` SUCCESS (prior commit) |
| Migrations | 001–044 present; 029 held in `supabase/migrations-held/` |
| Signing keystore | present locally, gitignored (`android/weekend-release-keystore.jks`) |
| Android application ID | `com.zypherlabs.weekend` |
| Version | `2.10.0+24` |
| Physical devices | none connected (`adb devices` empty); Android emulator available |

---

## 3. Blocker register

| # | Blocker | Owner | Status | Verification |
|---|---|---|---|---|
| B1 | No staging Supabase project or credentials in this environment | Project owner | **BLOCKED** | `STAGING_SUPABASE_*` env vars absent; `.env` is production |
| B2 | Production deployment authorization / maintenance window / verified backup | Project owner | **BLOCKED** | No written authorization in repository |
| B3 | `spatial_ref_sys` owned by `supabase_admin` in production (V-03) | Supabase support / vendor | **ACCEPTED VENDOR EXCEPTION** | Held migration `029`, documented in `044` |
| B4 | Version code 24 publication status must be confirmed before reuse | Project owner | OPEN | No `v2.10.0` tag exists; must confirm no Play upload used code 24 |
| B5 | Physical Android device validation | Project owner / QA | **NOT AVAILABLE** | `adb devices` empty; emulator only |
| B6 | PR #6 review and merge decision | Project owner | OPEN | No reviews submitted |
| B7 | Staging load/performance evidence | Requires B1 | **BLOCKED** | Cannot measure live latency without staging |

---

## 4. Work plan and status

### Phase 2 — Database security completion
- [ ] V-05 profile INSERT privilege: effective privilege audit, column-scoped INSERT, regression tests.
- [ ] V-06 approved-photo read scope: restrict anonymous access, verify path/owner rules, align Edge Function authorization with account state.
- [x] V-03 ownership investigation (local owner `postgres`; production vendor-owned) → accepted exception with held 029.
- [ ] Migration 045 additive and idempotent; full chain 001–045 replayed on disposable DB.
- [ ] Local real-schema suite (SQL + PostgREST) green including new regression checks.

### Phase 3–5 — Staging and live integration
- [ ] Staging identity verification + baseline snapshot. **Blocked by B1.**
- [ ] Incremental migration deployment report.
- [ ] Auth, profile, discovery, matching, messaging/realtime, storage, Edge Functions, account deletion suites.
- [x] Staging harness skeleton with production-refusal guard (can be built without staging).

### Phase 6 — CI
- [ ] Database security suite job in GitHub Actions (PostgreSQL 17 + PostGIS).
- [ ] Environment-protected staging workflow (manual approval only).

### Phase 7–8 — Flutter/Admin and performance
- [ ] `flutter analyze`, `flutter test`.
- [ ] Admin typecheck, unit tests, production build.
- [ ] Android debug + release builds.
- [ ] Device validation (emulator as representative; physical devices blocked by B5).
- [ ] Staging performance measurements. **Blocked by B1.**

### Phase 9 — Dependency/application security
- [ ] Dependency audit (Flutter/Dart, npm, Edge Functions, Actions).
- [ ] SBOM.
- [ ] Security findings register.

### Phase 10–12 — Deployment, signing, release
- [ ] Production readiness checklist. **Blocked by B2.**
- [ ] Signed AAB/APK with the established identity, verified with `apksigner`.
- [ ] SHA-256 checksums, provenance, release notes, SBOM.
- [ ] GitHub release and tag. **Blocked until all gates pass.**

### Phase 13 — Final report
- [ ] `docs/WEEKEND_STAGING_LIVE_RELEASE_FINAL_REPORT.md`.

---

## 5. GO / NO-GO policy

- **STAGING GO:** all staging migration, security, functional and integration gates pass.
- **PRODUCTION DEPLOYMENT GO:** STAGING GO + owner written authorization + production
  backup/recovery verification + migration diff review.
- **PUBLIC RELEASE GO:** production deployment and smoke tests pass + signed Android
  artifacts verified + release approval recorded.

Each decision is recorded independently. Success in one gate never substitutes
for a failed gate.
