# Release Blockers

**Date:** 2026-12-20

**Overall status: BLOCKED — not release-ready.** No build, signing, publication, merge, deploy, DNS, or production operation was performed or authorised.

## Status summary

| Item | Status |
|---|---|
| Frontend clamp fix present + focused tests present | **PASS** — fix verified; formatter, targeted analyzer, and 8/8 widget tests executed this session |
| Targeted `flutter analyze` (touched files) | **PASS** — No issues found |
| Full-project `flutter analyze` | **PASS** — `FunctionException.statusCode` error fixed (`e.status`), no issues found |
| Full `flutter test` suite | **PASS** — 571 passed / 36 skipped / 0 failed (36 skips are credential-gated staging tests) |
| Independent review | **PASS** — `frontend-independent-reviewer` APPROVE (10/10 items) |
| Backend local migration replay (001–048) | **PASS** — 284/284 checks on disposable PG17+PostGIS |
| Backend live verification (hosted RLS, RPC, referral, concurrency, notifications, banned users, edge limits, deletion) | **BLOCKED** — no isolated staging project exists |
| Staging integration tests (36 Flutter + Node suites) | **BLOCKED** — no staging credentials |
| Repository state | **VERIFIED** — branch `remediation/backend-verification-account-deletion`; dirty tree preserved; no staged files; no reset/revert/commit |
| Release permissions | **NOT GRANTED** — no signing, build, publish, or release authority in this session |

## Release readiness checklist

| # | Gate | Required action | Status |
|---|---|---|---|
| 1 | **Original signing certificate verification** | Verify existing release keystore/certificate (without printing secrets) matches Play Console upload identity for `com.zypherlabs.weekend`. Historical reference from docs: SHA-256 `15b2f91a…c2594`, subject `CN=Weekend, O=ZypherLabs` (v2.8.6). Compare new APK/AAB certificate SHA-256 to this/Play identity. **Never generate a replacement key; never expose passwords/keystores.** | **BLOCKED** — signing config/cert not inspected; requires owner-authorised signing access |
| 2 | **Version-code availability** | Current `pubspec.yaml` version is `2.10.1+25`. Historical docs record ambiguity around earlier codes (a public GitHub release named `v2.10.0` actually contains 2.9.3+23; availability of code 24/25 unconfirmed). Confirm in Play Console that code `25` has never been uploaded across all tracks before claiming 2.10.1+25; if used, increment to the next unused code with owner authorisation. Never reuse a published version code. | **NOT VERIFIED** — Play Console confirmation required |
| 3 | **APK generation** | After gates 1–2 and clean analysis/tests: build signed release APK with approved build command and local secrets from environment (never committed). | **BLOCKED / NOT TESTED** |
| 4 | **AAB generation** | Build signed release AAB with approved build command and local secrets from environment. | **BLOCKED / NOT TESTED** |
| 5 | **Physical-device testing** | Install signed release artifacts on physical devices covering supported Android versions; verify cold start, auth, discovery/profile viewer (including zero-photo profile if reachable), account deletion flow, update-in-place over prior install, crash-free smoke. | **NOT TESTED** |
| 6 | **SHA-256 verification** | Compute and record SHA-256 checksums for final APK and AAB; verify artifact signatures (`apksigner`/`jarsigner`) match original certificate; cross-check AAB extracted `base.apk` certificate. | **BLOCKED / NOT TESTED** |
| 7 | **GitHub release publication** | Only after all above pass and explicit release authority: create/publish release with correct version label matching artifact contents (avoid prior mislabelled `v2.10.0`), attach verified APK/AAB and checksums. Do not merge PR #7, deploy Supabase, publish to Google Play, modify DNS, or run production operations without separate explicit approval. | **BLOCKED** |

## Known open owner items (from existing docs, not re-verified)

Staging project/credentials, physical devices, production authorisation/maintenance window, legal review, version-code confirmation, mislabelled `v2.10.0` GitHub release.

The previously blocking `auth_repository.dart:269` analyzer error is now FIXED and regression-tested (`test/auth_repository_test.dart`); independent review is APPROVED; the local migration replay (001–048) is PASS. See `FLUTTER_ANALYZER_REMEDIATION_REPORT.md`, `FLUTTER_FINAL_QUALITY_REPORT.md`, `STAGING_VERIFICATION_REPORT.md`.

## Required to unblock

1. Owner provisioning of an isolated Supabase staging project + disposable accounts + `STAGING_*` credentials (per `docs/WEEKEND_STAGING_SETUP.md`) to run the 36 staging integration tests and live deletion/RLS/Realtime/Storage/Edge certification.
2. Explicit release authority and Play Console version-code confirmation for signing verification, builds, device testing, and GitHub publication.
3. (Resolved) The `auth_repository.dart:269` analyzer error and the independent-review path are no longer blockers.
