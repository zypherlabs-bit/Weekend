# Google Play Closed-Testing Readiness — Weekend 2.10.1+25

**Date:** 2026-12-20 · **Branch:** `remediation/backend-verification-account-deletion`
**Base:** reconstructed `9fc0375` (see OWNER_ACTION_REQUIRED OA-18)

## Final status

> **BLOCKED — NOT READY FOR CLOSED TESTING**

Mission blockers, independently:

- **Supabase live-backend verification: PARTIALLY RESOLVED.** Config
  consistent; Auth/REST proven live (read-only probe login + SELECT, anon
  denied); full local replay 001–047 PASS. Live schema/migration/RLS state
  NOT VERIFIED — management token rejected (OA-10), backup unverified (OA-11).
- **Account deletion: IMPLEMENTED — DEPLOYMENT REQUIRED.** In-app + web
  paths fully implemented with lifecycle/idempotency/rate-limiting and local
  test evidence; **not deployed**, public URL not live-verified (OA-02).

Source-code gates pass (`flutter analyze` clean, format gate pass,
`flutter test` 561 passed/36 skipped, admin gates pass), but submission
readiness additionally needs signed artifacts rebuilt (OA-08), deployment
(OA-02), legal identity/domain/support (OA-01/OA-17), devices (OA-04),
reviewer account (OA-05), screenshots (OA-06) and Child Safety
self-certification (OA-07). Per acceptance rules, unverified ≠ READY.

## Acceptance criteria

| # | Criterion | Result | Evidence / gap |
|---|---|---|---|
| 1 | Static analysis + format gates | **PASS** | `flutter analyze` clean; `dart format --set-exit-if-changed` pass |
| 2 | Flutter tests | **PASS (local)** | 561 passed, 36 skipped (staging suites need `WK_*` config) |
| 3 | Admin gates | **PASS** | typecheck clean, 13 vitest passed, build OK, audit 0 high |
| 4 | Backend guard tests | **PASS** | Node 22 passed; Python audit 52 passed / 5 failed (signed artifacts absent in fresh clone) / 9 skipped |
| 5 | Local DB replay incl. 047 | **PASS** | PG17 replay 001–047 + suites + lifecycle assertions PASS |
| 6 | Live backend connectivity | **PARTIAL** | Probe login/SELECT 200, anon 42501; management API 401 |
| 7 | Live schema/RLS reconciliation | **BLOCKED** | Needs valid token/DB URL (OA-10) + backup (OA-11) |
| 8 | In-app deletion pathway | **PASS (code)** | Password + typed DELETE + retention disclosure + reference/status |
| 9 | Web deletion resource | **IMPLEMENTED, NOT DEPLOYED** | Page + endpoint code-complete; publish + verify (OA-02) |
| 10 | Signed APK/AAB for this source | **BLOCKED** | No signing key/artifacts in this environment (OA-08) |
| 11 | Physical devices / reviewer acct / screenshots | **BLOCKED** | OA-04/OA-05/OA-06 |
| 12 | Legal identity, domain, support, retention period | **BLOCKED** | OA-01/OA-17 (placeholders explicit, nothing invented) |
| 13 | Version consistency (source) | **PASS** | `pubspec.yaml` `2.10.1+25`; Play code-25 unused TBC (OA-08) |
| 14 | Target API 36 | **PASS (prior artifacts)** | Official req. from 31 Aug 2026; re-verify on rebuild (OA-08) |

## Exact next steps to READY

1. OA-18: confirm/recover lost local commits + signing material.
2. OA-10/OA-11: valid read-only access → reconcile live schema; verified backup.
3. OA-02: deploy 047 + functions + page (runbook §7); staging destructive run.
4. OA-01/OA-17: identity/domain/mailboxes + counsel retention terms; update links.
5. OA-08: rebuild + sign + verify artifacts (targetSdk 36, cert, checksums).
6. OA-04/OA-05/OA-06/OA-07: devices, reviewer account, screenshots, Child Safety.
7. Re-run gates on the final tree; reassess → READY WITH OWNER ACTIONS only
   when 1–6 evidence exists. Upload only on explicit owner authorisation.

## Final decision after live-backend readiness pass (2026-12-20T09:17:54+05:30)

> **BLOCKED — OWNER ACTION REQUIRED.** No closed-testing submission is
> authorised and no live backend change was made.

| Classification | Verdict | Evidence |
|---|---|---|
| IMPLEMENTED LOCALLY | **YES** | Migration 047, `account-deletion`, `account-deletion-web`, static deletion page and all nine reports tracked at `1b00343a`; local 001–047 replay and lifecycle assertions PASS (prior evidence) |
| DEPLOYMENT READY | **NO** | No credentials (OA-19), no backup/restore evidence (OA-20), no isolated staging project, no written deployment authorisation (OA-21), legal identity/retention/domain open (OA-01/OA-17) |
| DEPLOYED | **NO** | No migration timestamp, no function version deployed, no public deletion URL; §F not started |
| VERIFIED LIVE | **NO** | 2026-12-16 read-only probes only; management API 401; passkey 404 and `account-deletion` 500 unresolved; no live deletion test |
| BLOCKED — OWNER ACTION REQUIRED | **YES — final** | OA-01, OA-02, OA-04–OA-08, OA-10, OA-11, OA-17, OA-18, OA-19–OA-22 |

Unresolved items that specifically block closed testing: functional public
deletion URL (OA-02), legal operator identity/support/domain (OA-01), counsel
retention terms (OA-17), signed `2.10.1+25` artifacts (OA-08), physical devices
(OA-04), reviewer account (OA-05), current screenshots (OA-06), Child Safety
self-certification (OA-07), push configuration (OA-12), and Play data-safety
declarations (OA-14). Nothing above may be inferred from local tests.
