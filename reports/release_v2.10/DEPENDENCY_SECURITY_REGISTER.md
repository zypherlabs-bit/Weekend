# Dependency and application security register

**Date:** 2026-12-14
**Scope:** Flutter/Dart packages, admin npm packages, Edge Function imports,
GitHub Actions, Android release manifest.

## 0. Update 2026-12-14 (supersedes the open items below)

The three major admin upgrades have landed and the Android Guava finding is
fixed in source. Current evidence:
`reports/release_v2.10/DEPENDENCY_AUDIT_2026-12-14.md`.

| Area | Result |
|---|---|
| `npm audit` (admin) | **0 vulnerabilities** — Next 16.5.1, Zod 4.6.7, Vitest 5.1.2 |
| Admin verification | `npm run verify` passes (typecheck, 9 tests, production build) |
| Pub packages (211) | **0** known OSV advisories |
| Resolved Android Maven (174) | **0** known OSV advisories after pinning Guava 33.7.2-android |
| SBOM | Regenerated: 526 components |

Sections 1–2 below are kept as historical evidence of the pre-remediation
state. The release-gate impact in section 1 no longer applies to npm.

## 1. npm advisories (`admin`)

`npm audit` before remediation: **7** (2 critical, 3 high, 2 moderate).
After upgrading `adm-zip` 0.5.x → 0.6.1: **6** (2 critical, 2 high, 2 moderate).
Raw evidence: `reports/release_v2.10/npm_audit.json`,
`reports/release_v2.10/npm_audit_after_admzip.json`.

| Package | Severity | Direct | Shipped in production build | Assessment | Action / owner |
|---|---|---|---|---|---|
| `vitest` → `tinypool` | Critical | Yes (dev) | No | Test runner only; advisories require running untrusted test code/worker options | Upgrade to vitest 5 (major) in a dedicated change. Owner: frontend. |
| `vitest` → `@vitest/mocker` | Moderate | No (dev) | No | Test runner only | Same as above. |
| `adm-zip` | High | Yes | No (used only by `scripts/collect-evidence.mjs`) | Extraction of untrusted ZIPs could overwrite files; evidence script runs on trusted release archives | **Fixed:** upgraded to 0.6.1; import verified. |
| `zod` | High | Yes | Yes | Memory exhaustion with oversized constrained collections | Upgrade zod 3→4 (major, API changes) with full regression. Owner: frontend. Deferred, tracked. |
| `postcss` (via `next`) | High | No | Build-time | Arbitrary `.map` read requires attacker-controlled CSS input at build time | Fixed by next 16 major upgrade. Owner: frontend. Deferred, tracked. |
| `next` | Moderate | Yes | Yes | Advisories in the 15.x range fixed in 16.5.1 | next 15→16 major upgrade with Play/admin regression. Owner: frontend. Deferred, tracked. |

**Release-gate impact:** the remaining critical/high advisories are either
dev-only or require a major framework upgrade. They are **not** marked fixed.
The strict "no unresolved critical/high findings" gate therefore remains
**NO-GO** until the major upgrades land and `npm run verify` passes.

## 2. Dart/Flutter packages

`flutter pub outdated` reports 38 locked upgradable packages and 29 constrained
below a resolvable version. No `dart pub audit` exists in Dart 3.11.5, so no
vulnerability database is queried by the toolchain. Two packages
(`flutter_secure_storage_macos`, `js`) are marked discontinued (low impact;
platform-specific/transitive).

No upgrades were applied: each requires compatibility review and full
`flutter test` regression, and none is a demonstrated exploitable vulnerability.
Owner: frontend. Full output: `reports/release_v2.10/flutter_pub_outdated.txt`.

## 3. Edge Functions

Imports are pinned by version (`deno.land/std@0.224.0`, `esm.sh` Supabase JS
2.45.6) but fetched from remote URL imports at deploy time with no lockfile.
Recommendation: add a `deno.lock` and deploy from lockfile. Owner: backend.

## 4. GitHub Actions

Workflows use major-version tags (`actions/checkout@v4`,
`supabase/setup-cli@v1`) rather than commit SHAs. A compromised tag could move.
Recommendation: pin third-party actions to SHAs. Owner: maintainers.

## 5. Android application configuration (release APK inspected)

| Check | Result |
|---|---|
| `allowBackup` | `false` |
| `usesCleartextTraffic` | `false` |
| Network security config | present |
| Exported components | MainActivity (launcher, required) + Firebase/MLKit/ProfileInstaller receivers/services protected by signature or system permissions. Reviewed, no app-owned unprotected exported component. |
| Permissions | INTERNET, NETWORK_STATE, CAMERA, COARSE/FINE_LOCATION, POST_NOTIFICATIONS, RECORD_AUDIO, BIOMETRIC, FINGERPRINT, VIBRATE, WAKE_LOCK, C2DM RECEIVE |
| Signing | production identity, verified (see SIGNING_VERIFICATION.md) |
| Minify/shrink | R8 enabled in release build |

## 6. Secret scan of the tracked tree

Scanning tracked files for the local credential values found **no** passwords,
access tokens, service-role/anon keys or signing passwords. Expected, non-secret
strings appear in documentation: the production project URL, the keystore alias
and the keystore filename. Pre-existing probe-account **email addresses** appear
in `tool/create_probe_account.py`, `tool/privacy_bypass_probe.py` and
`docs/live-backend-audit-2026-10-19.md`; their passwords are not present.
Recommendation: remove those probe emails from tracked files. Owner:
maintainers.

## 7. Remaining actions

1. ~~Major-upgrade plan for `next`, `zod`, `vitest` with regression evidence.~~
   **Done 2026-12-14** (see section 0).
2. Enable GitHub Dependabot alerts (currently disabled; `gh api` returns 403).
3. Pin GitHub Actions to commit SHAs.
4. Add `deno.lock` for Edge Functions.
5. Rebuild and re-verify the signed APK/AAB so they include the Guava
   33.7.2-android constraint.
