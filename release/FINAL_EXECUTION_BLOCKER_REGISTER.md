# Weekend — Final Execution Blocker Register

**Date:** 2026-12-21 (updated after production remediation)
**Branch:** `remediation/backend-verification-account-deletion`
**Production backend:** `https://ocypgybqfushqfzisnvs.supabase.co`

## Status summary

| # | Blocker | Severity | Status |
|---|---|---|---|
| B1 | `profile-photos` bucket "missing" | Critical | **RESOLVED — was a false positive.** Bucket exists (private, 10 MB, JPEG/PNG/WebP, created 2026-09-20); the prior "NoSuchBucket" was the Storage service's anti-enumeration response to the anon key. Verified functional: authenticated upload 200, `profile_photos` insert 201, read-back approved, order/primary OK. |
| B2 | `send-notification` not deployed | High | **RESOLVED.** Deployed (v1); requires auth (401 without token); authorization verified (403 for non-matched recipient); no FCM per foreground-only decision. |
| B3 | `account-deletion-web` not deployed | High | **RESOLVED.** Deployed (v1) with `verify_jwt=false`; public (405 on GET proves JWT not required); anti-enumeration 401 verified; rate-limit RPC live. |
| B5 | Management API token invalid | Medium | **RESOLVED.** Owner rotated; `supabase projects list` returns the target project. |
| B6 | FCM / push | Medium | **RESOLVED — foreground-only** (owner decision). No FCM creds requested. |
| B7 | Passkeys | Low | **RESOLVED — deferred** (owner decision). Native path stays disabled. |
| B10 | Migration 047 missing | High | **RESOLVED.** Migrations **039–048** were all missing; applied + verified (see PRODUCTION_SCHEMA_VERIFICATION.md). |
| B8 | Account-deletion e2e | High | **BLOCKED — awaiting disposable account.** |
| B9 | Play Console version code 25 | Medium | **BLOCKED — owner confirmation.** |

## Root cause of the prior RED state (corrected)

The prior certification was RED for three reasons, two of which were wrong:

1. **"Bucket missing" was a false positive.** The bucket has existed since 2026-09-20.
   It is private, so anon/authenticated probes correctly cannot enumerate it.
2. **The real critical gap — missed by prior reports — was that migrations 039–048
   were never applied to production.** The prior "048 APPLIED" conclusion was
   derived from RPC-signature probes that matched functions created by migrations
   ≤038. Direct `schema_migrations` inspection proved only 001–028/030–038 were
   applied. This left the "master security remediation" (046), discovery ban
   exclusion (042), active-bans-only view (041), photo read scope (045), deletion
   lifecycle (047) and match-race fixes (048) absent. **Now applied and verified.**
3. The two Edge Functions were genuinely not deployed. **Now deployed and verified.**

## Remaining blockers (owner action)

### B8 — Account-deletion end-to-end test (HIGH)

Requires **one disposable, owner-authorized production account** (confirmed email
+ password) to exercise the full `request` → `confirm` → `status` lifecycle.
Deletion is irreversible; only a specifically authorized synthetic account may be
used.

### B9 — Google Play version code 25 (MEDIUM)

Owner to confirm version code `25` has never been uploaded to any Play track.

## Non-blockers (recorded for completeness)

- **36 skipped Flutter tests** = staging-only integration suites; staging was
  declined by the owner, so they remain SKIPPED (`NOT_EXECUTED`) by design.
- **Retired passkey Edge Functions** must not be deployed (intentionally `410`).
- **No rebuild required:** the v2.10.1+25 artifacts already contain the current
  source (verified by binary string search); no source/version change was made.
