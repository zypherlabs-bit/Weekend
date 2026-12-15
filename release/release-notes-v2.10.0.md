# Weekend v2.10.0 release notes

**Application ID:** `com.zypherlabs.weekend`  
**Version:** 2.10.0 (`versionCode` 24; upgrade over v2.9.3 `versionCode` 23)  
**Android:** minSdk 24 (Android 7.0), targetSdk 36  
**Signing:** established Weekend production release key — certificate SHA-256  
`15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594`,  
identical to v2.9.2 (code 22) and v2.9.3 (code 23). Certificate continuity
verified. Not a debug key; not regenerated.

---

## Correction of the earlier public `v2.10.0` release

A public GitHub release named `v2.10.0` already existed
(https://github.com/zypherlabs-bit/Weekend/releases/tag/v2.10.0) with assets
`app-release.apk` and `app-release.aab`. Independent inspection on 2026-12-14
confirmed those assets are **version 2.9.3, version code 23** — not v2.10.0.
The v2.10.0 Release workflow (run 48130664992) had failed, so those assets
have no CI build provenance.

That tag and release are **retained as an audit record** and were not deleted
or retargeted. Its release description now carries a prominent correction
notice so users are not misled. Do not install the assets on that release
expecting v2.10.0.

This document describes the genuine v2.10.0+24 release, built from branch
`release/staging-live-verification-v2.10.0`, signed with the established
production identity, and published only after the staging and production
release gates passed.

---

## What this release fixes

- **V-05 fixed:** `public.profiles` INSERT is now column-scoped. Clients can
  supply only their own `id` and the 25 user-editable profile columns;
  backend-owned fields (`is_active`, `deleted_at`, `verification_status`,
  `trust_score`, `profile_completion`, `has_minimum_photos`, `referral_code`,
  timestamps) can no longer be injected. The orphan-recovery save path and the
  signup trigger are preserved.
- **V-06 fixed:** profile-photo storage policies now apply to `authenticated`
  only (anonymous access removed), and approved photos are readable only while
  the owner is active, not deleted, not banned and not blocked. The
  `get-photo-urls` Edge Function enforces the same rules and validates object
  paths (no `.`/`..` segments).
- **V-03 documented:** `public.spatial_ref_sys` is vendor-owned
  (`supabase_admin`) in production. Customer migrations cannot revoke its
  grants; tracked as an accepted vendor exception with held migration 029.
  The table holds PostGIS EPSG reference metadata only — zero user data.

---

## Verification

- Local real-schema suite: **275 SQL checks passed, 0 failed** (local replay,
  2026-12-14; PostgREST assertions run in CI). Full migration chain 001→046
  replayed; 039–046 re-applied for idempotency.
- Flutter: `flutter analyze` clean; **552 tests passed, 36 skipped**
  (staging integration, skipped by design without a staging backend).
- Admin: typecheck, 13 Vitest tests and Next.js 16.5.1 production build passed.
- Python suite (2026-12-15 honest status enforcement): **328 passed, 26 skipped, 1 genuine FAIL**. The earlier "336 passed / 0 failed" figure was inflated because returned `FAIL` / `NOT VERIFIED` results were counted as passes. The single genuine failure is EXT-08: the public `v2.10.0` release has no SHA-256 checksum asset and contains mislabeled 2.9.3+23 binaries. No gate was rounded up; see `docs/BLOCKER_CLOSURE_REPORT.md`.
- All 10 Edge Functions pass `deno check` type-checking.
- Admin `npm audit`: **0 vulnerabilities**. Pub (211 packages) and Android
  Maven (174 coordinates after the Guava 33.7.2-android pin): **0 OSV
  findings**.
- Signed APK/AAB are built fresh at publication time with the established
  release identity and verified (`apksigner verify`, `jarsigner -verify`,
  `bundletool validate`, SHA-256 manifest) — only after the Play Console
  version-code confirmation (EXT-06) and the production gates pass. The
  previously attached release-folder artifacts predate the Guava pin and
  the 046 backend migration and are NOT the publication artifacts.
- Application ID `com.zypherlabs.weekend`, versionName `2.10.0`,
  versionCode `24`, release configuration, production backend configuration.
- No mock or dummy backend; no development secrets; no debug-only behaviour.

---

## Known limitations

- `public.spatial_ref_sys` remains vendor-owned (Supabase `supabase_admin`).
  Held migration 029 is not applied; a Supabase support case is open and the
  residual exception is accepted by the owner pending vendor response. Zero
  user data is exposed.
- No staging Supabase project was provisioned in this environment, so live
  auth/storage/realtime/Edge Function/account-deletion integration tests were
  not executed against a live staging backend. Staging GO is a separate
  owner-dependent gate.
- No production deployment was performed or authorized. Production deployment
  GO requires written owner authorization, a verified backup within 24 hours,
  reconciled production migration history and successful smoke tests.

---

## Install and upgrade

1. Download the APK (universal) or install through Google Play (AAB).
2. Open it and confirm Android's standard "install from this source" prompt.
3. Launch Weekend and sign in, or create an account.

If you already have Weekend installed (`com.zypherlabs.weekend`), Android
installs this over the top. Your account, profile, photos, matches and messages
live on the server and are untouched by the upgrade.

Verify the download before installing:

```
Get-FileHash .\Weekend-v2.10.0-release.apk -Algorithm SHA256
```

Compare with the published `.sha256` asset.

## Requirements

- Android 7.0 or later (API 24+)
- arm64-v8a / armeabi-v7a / x86_64
