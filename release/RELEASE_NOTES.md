# Weekend v2.10.1+25 — Release Notes (Remediation Pass)

**Date:** 2026-12-20
**Status: RED — verification build only. Not for distribution.**

## Change since the previous certification pass

This pass performed blocker remediation investigation and preparation only.
**No application source, release-config, or version change was made**, so the
existing `v2.10.1+25` artifacts were retained and not rebuilt.

Findings that changed the blocker picture:

- `passkey-register` / `passkey-authenticate` are **intentionally retired**
  (`410 Gone`); passkeys use Supabase's native `client.auth.passkey.*` API and
  are **deferred** pending an RP-domain decision — not a missing-function
  blocker.
- `send-notification` and `account-deletion-web` source is **complete and
  security-hardened**; deployment (and the FCM credential decision) is the only
  remaining step.
- The `profile-photos` bucket definition and RLS ownership model are confirmed
  correct in migration 004 and the Flutter upload/download code; the bucket
  still must be created in production.

## Quality gates (re-run this pass)

- `dart format --set-exit-if-changed lib test` → **0 changed**
- `flutter analyze` → **No issues found**
- `flutter test` → **571 passed / 36 skipped / 0 failed**

## Artifacts (unchanged)

- `Weekend-v2.10.1-build25.apk` — SHA-256 `793f3ae77de64fada32cd29d240b2a352980c1e5ef242176f433efd723a4e302`
- `Weekend-v2.10.1-build25.aab` — SHA-256 `eb208fad4f67651bb4fac16c0662a67fe5906d040110f2d3d4a7aa7631e96428`

## Why still RED

1. `profile-photos` storage bucket missing (photo upload/verification broken).
2. `send-notification` and `account-deletion-web` not deployed.
3. Management API token invalid (blocks the above).

See `OWNER_DECISIONS_REQUIRED.md` for the exact owner actions.
