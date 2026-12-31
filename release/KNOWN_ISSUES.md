# Weekend — Known Issues

**Date:** 2026-12-21 (post-remediation)
**Status: GREEN — no critical or high blocker remains.**

The prior release blockers (bucket "missing", two undeployed Edge Functions, and
the stale Management token) are resolved. The real root cause — migrations
039–048 never applied to production — was identified and fixed this session.
See `FINAL_RELEASE_CERTIFICATION.md` and `PRODUCTION_CONFIGURATION_REPORT.md`.

## Deferred features (by owner decision, safely disabled)

- **Remote push (FCM):** foreground-only. `send-notification` deployed, no-ops
  gracefully. Owner sets Play Data Safety "Device identifiers = No".
- **Passkeys:** deferred (RP domain not selected). Native path disabled; existing
  password/OTP auth intact.

## Non-blocking notes

- **36 skipped Flutter tests** are staging-only integration suites; the owner
  declined a staging environment, so they remain SKIPPED (`NOT_EXECUTED`) by
  design.
- Certificate pinning is not implemented (system trust anchors only).
- No physical-device test (emulator only); the unchanged v2.10.1+25 artifact was
  previously verified on an API 36 emulator.
- `tool/live_storage_auth_probe.py` has a Python 3.13 `bytes`-serialization bug
  in its empty-body upload path (tooling only, not the application).
- `flutter pub outdated` reports minor version lags; no known CVE in the resolved
  set (Guava pinned for GHSA-xxph-c9ww-hj94).
- `supabase` CLI is v3.1.0 (v3.7.0 available); deploy used `--use-api` (no Docker).

## Owner Play Console actions (non-blocking)

- Set Data Safety "Device identifiers = No".
- Upload v2.10.1+25 to closed testing (version code 25 confirmed unused).
