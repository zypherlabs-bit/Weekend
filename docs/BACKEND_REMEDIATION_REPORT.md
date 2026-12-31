# Backend Remediation Report — Weekend 2.10.1+25

**Date:** 2026-12-20 · **Branch:** `remediation/backend-verification-account-deletion`
**Status: IMPLEMENTED LOCALLY — NOT DEPLOYED.** No production migration, RLS
change or data modification was performed.

## Defects fixed in this branch

| # | Defect | Fix |
|---|---|---|
| R-01 | Mobile `account-deletion` warned-and-continued on storage list/remove failures, then deleted the auth user and reported success — orphaning private files while claiming completion | Fail-closed, paginated (1000/page, depth ≤6, cap 5000) recursive walk; any failure marks the lifecycle `failed` (`storage_failed`) and returns failure; retry re-walks idempotently (`supabase/functions/account-deletion/index.ts`) |
| R-02 | No auditable deletion lifecycle; a request/response could not be tracked by reference; repeated confirm could re-execute | Migration **047**: `deletion_requests`/`deletion_audit`/`deletion_rate_limits`, hashed single-use confirm tokens, atomic consume, safe failure reasons, identifier scrubbing on completion, service-role-only RPCs, admin queue view |
| R-03 | Public deletion page was informational only (no functional endpoint); Play requires a functional web resource | New `account-deletion-web` Edge Function (server-side password verification, generic anti-enumeration responses, rate limiting, lifecycle) + functional form page (`docs/pages/delete-account.html`, `deletion-config.js`) |
| R-04 | Mobile deletion UI explained little, had no explicit typed confirmation, showed no reference/status, and local cleanup only dropped the push row | Dialog now lists what is deleted + limited-retention exception, requires password + typed `DELETE` + acknowledgement checkbox, shows reference/status on failure and reference on success; provider signs out locally and clears secure storage + image caches (memory + disk) |
| R-05 | `AuthRepository.deleteAccount` discarded error-body reference/status (functions client throws `FunctionException` for non-2xx) | Typed `AccountDeletionResult`/`AccountDeletionException`; parser unit-tested; provider retains `lastDeletionReference/Status/Message` across the auth-state reset |
| R-06 | Completed lifecycle requests scrubbed the status-token digest, breaking later status checks and idempotent re-confirm | 047 retains only the hashed status token (random digest, not personal data); user id/email digest still scrubbed |
| R-07 | In-app legal/deletion links missing on this base (Play requires findability) | Recreated `lib/config/legal_links.dart` (verified GitHub Pages only, never parked domain) + Settings `_LegalLinks` + regression tests |
| R-08 | Version drift on reconstructed base (`2.10.0+24`) | Restored `2.10.1+25` in `pubspec.yaml` |
| R-09 | Formatting drift failed `dart format --set-exit-if-changed` (54 files) | Reformatted; gate now passes (0 changed) |
| R-10 | `flutter_cache_manager` used transitively only | Promoted to direct dependency (`^3.4.2`, already-locked version) for disk image-cache clearing |

## Migration 047 — impact, compatibility, rollback

- **Additive only:** three new tables, seven new functions, one view. No
  existing table/policy/object altered. RLS enabled, zero client policies;
  EXECUTE granted to `service_role` only (anon/authenticated revoked).
- **Local proof:** clean replay 001–047 PASS; reapply PASS; lifecycle
  assertions PASS (`ACCOUNT_DELETION_TEST_REPORT.md`).
- **Compatibility:** current released app calls `account-deletion` with
  `{userId, password, reason}` — unchanged contract; response gains
  `reference`/`status` fields (older clients ignore them). If 047 is not yet
  applied, the new mobile function logs and continues the established direct
  deletion (reference = null) — degrade, never break. New web endpoint is
  additive. No client change required for old app versions.
- **Rollback:** functions can be redeployed from the previous commit; the
  047 objects are inert without callers and may be left in place, or dropped
  (`drop view/function/table … cascade`) in the same change window. No data
  migration to undo.
- **Deployment order is mandatory:** backup verified → apply 047 → deploy
  `account-deletion` + `account-deletion-web` → publish page → verify.
  Exact steps: `PRODUCTION_DEPLOYMENT_RUNBOOK.md` §7.

## Web endpoint rate-limit subject

`request` limited per (IP, email-hash); `confirm`/`status` per (IP,
reference-hash); 8/hour sliding window, hashed keys only, advisory-lock
serialised (`check_deletion_rate_limit`).

## Residual risks — disposition (not fixed here; need owner-approved live changes)

| ID | Item | Disposition |
|---|---|---|
| F6-R | `get_nearby_profiles` banned-caller check missing | Triage with OA-13; candidate follow-up migration |
| F9-R | Deterministic referral codes | Triage OA-13 |
| F12 | Default-ALL grants on some objects | Triage OA-13 |
| F14-R | No per-caller rate limits on Gemini functions | Triage OA-13 |
| FL-12 | HMAC keyed with public anon key | Triage OA-13 |
| D1 | No Play Integrity | Owner decision OA-13 |
| — | Mobile/web deletion requires password proof only (no AAL2 step-up for MFA accounts) | Acceptable baseline (fresh password + throwaway session killed); AAL2 step-up recommended as hardening after deployment |
| — | `CORS *` on functions (pre-existing) | Endpoints are not cookie-authenticated and require credentials/tokens; restrict origins when a canonical web origin exists (OA-01) |

## Verification evidence (this branch)

- `flutter analyze` — clean. `dart format --set-exit-if-changed lib test` — pass.
- `flutter test` — **561 passed, 36 skipped** (staging suites need `WK_*`).
- Admin: typecheck clean, **13 vitest passed**, production build OK,
  `npm audit --audit-level=high` 0.
- Node guards: **22 passed**. Python Play-audit: 52 passed, 9 skipped,
  **5 failed (artifact absence in fresh clone — signed APK/AAB + manifest
  dump are owner-machine artifacts; see readiness doc)**.
- Local PostgreSQL clean replay 001–047 + suites + 047 assertions: **PASS**.
- Live read-only probes + config consistency: `BACKEND_VERIFICATION_REPORT.md`.
