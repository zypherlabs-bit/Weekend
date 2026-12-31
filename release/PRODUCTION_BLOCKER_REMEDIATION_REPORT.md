# Weekend — Production Blocker Remediation Report

**Date:** 2026-12-20
**Production project:** `ocypgybqfushqfzisnvs` (ref confirmed; no credentials exposed)

## Summary

Every blocker was inspected to completion. Source code for the two required
Edge Functions and the storage bucket definition is **complete and correct**;
the passkey functions are **intentionally retired**; and the FCM/push path is
**complete but unconfigured**. All remaining steps are production changes that
require a valid Management API token plus explicit owner approval — which this
session does not possess.

| # | Blocker | Investigation result | Remaining action | Owner |
|---|---|---|---|---|
| B1 | `profile-photos` bucket missing | Code expects bucket `profile-photos`; migration 004 defines it exactly; upload via `client.storage.from('profile-photos')`, download via `get-photo-urls` signed URLs | Create the bucket (§2 of OWNER_DECISIONS_REQUIRED.md) | Owner |
| B2 | `send-notification` not deployed | Source complete (465 lines): server-side authz, recipient filtering, FCM HTTP v1, graceful no-op without FCM creds | Deploy + FCM creds decision | Owner |
| B3 | `account-deletion-web` not deployed | Source complete (399 lines): verify_jwt=false, server-side password re-auth, hashed single-use tokens, fail-closed storage walk | Deploy with `verify_jwt=false` | Owner |
| B4 | `passkey-register`/`passkey-authenticate` not deployed | **Resolved — NOT a defect.** Both are hard-retired (410 Gone); app uses native `client.auth.passkey.*` | Delete from deployed project (cleanup); passkey RP-domain decision | Owner |
| B5 | Management API token 401 | Re-confirmed `Invalid access token` | Rotate token | Owner |

## What was NOT done (and why)

- **No storage bucket created** — no valid Management API token and no owner
  approval for a production resource change.
- **No Edge Function deployed** — same reason.
- **No account deleted** — irreversible; no disposable account was authorised.
- **No migration applied, no RLS/policy changed, no production data touched.**
- **Nothing committed, pushed, or merged.**

## Quality gates (re-run this session, no source changed)

| Gate | Result |
|---|---|
| `dart format --set-exit-if-changed lib test` | **PASS** — 0 changed |
| `flutter analyze` | **PASS** — No issues found (154s) |
| `flutter test` | **PASS** — 571 passed / 36 skipped / 0 failed |

## Artifacts (unchanged, checksums re-verified)

- `release/Weekend-v2.10.1-build25.apk` — SHA-256 `793f3ae77de64fada32cd29d240b2a352980c1e5ef242176f433efd723a4e302` ✓ matches
- `release/Weekend-v2.10.1-build25.aab` — SHA-256 `eb208fad4f67651bb4fac16c0662a67fe5906d040110f2d3d4a7aa7631e96428` ✓ matches

No application source, release-config, or version change was required, so no
rebuild was performed.
