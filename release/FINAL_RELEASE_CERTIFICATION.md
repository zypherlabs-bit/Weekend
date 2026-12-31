# Weekend — Final Production Release Certification

**Date:** 2026-12-21
**Branch:** `remediation/backend-verification-account-deletion`
**Application:** Weekend · package `com.zypherlabs.weekend`
**Version:** `2.10.1+25` (versionName `2.10.1`, versionCode `25`)
**Production backend:** `https://ocypgybqfushqfzisnvs.supabase.co`

## Overall status: GREEN — READY FOR GOOGLE PLAY CLOSED TESTING

The release is GREEN subject to the two owner-side Play Console actions noted
under "Conditions & caveats". No critical or high-severity blocker remains.

## What changed this session (all live-verified)

| Area | Finding | Resolution |
|---|---|---|
| Migrations | **039–048 were never applied** (the real root cause of RED; prior "048 APPLIED" was a false positive from RPC-signature probes) | Applied 039–048 in order; history count 37→47; key objects verified present |
| Storage bucket | "`profile-photos` missing" was a **false positive** (private bucket hidden from anon by design) | Bucket present since 2026-09-20, correctly configured; upload/insert/read verified |
| `send-notification` | Not deployed | Deployed; auth + authorization verified; foreground-only (no FCM) |
| `account-deletion-web` | Not deployed | Deployed `verify_jwt=false`; public, anti-enumeration, rate-limit verified |
| `account-deletion` | Deployed stale (pre-hardening) | Redeployed hardened source (v4) |

## Verification matrix

| # | Requirement | Result |
|---|---|---|
| 1 | Production backend connectivity | **PASS** (live) |
| 2 | Schema: migrations 001–048 (029 held) | **PASS** — 47 recorded, 039–048 verified |
| 3 | Security remediation (046), ban exclusion (042), active-bans view (041) | **PASS** — functions/views verified live |
| 4 | `profile-photos` upload | **PASS** (200) |
| 5 | `profile_photos` insert + read-back (approved) | **PASS** (201 / 200) |
| 6 | Photo order / primary | **PASS** (204 / 200) |
| 7 | `send-notification` auth (no token → 401) | **PASS** |
| 8 | `send-notification` authorization (non-matched → 403) | **PASS** |
| 9 | `account-deletion-web` public (`verify_jwt=false`) | **PASS** (GET → 405, not 401) |
| 10 | Account-deletion anti-enumeration (bad creds → generic 401) | **PASS** |
| 11 | Account-deletion e2e (request → confirm → completed) | **PASS** — auth deleted, `profile_photos` cleared, storage cleared, PII scrubbed, 7-event audit trail, idempotent re-confirm |
| 12 | Mutual match creation (A↔B) | **PASS** — `matched=true`, match + conversation created |
| 13 | First-message window (initiator-only opener) | **PASS** — non-initiator rejected, initiator accepted |
| 14 | Messaging bidirectional (send/receive) | **PASS** |
| 15 | Unmatch | **PASS** |
| 16 | Authenticated RPC sweep | **PASS** — 28 LIVE / 5 GUARDED / 1 DENIED / 0 FAULT |
| 17 | `dart format --set-exit-if-changed lib test` | **PASS** — 0 changed |
| 18 | `flutter analyze` | **PASS** — No issues found |
| 19 | `flutter test` | **PASS** — 571 passed / 36 skipped / 0 failed |
| 20 | 36 skipped tests explained | **PASS** — staging-only (staging declined by owner) |
| 21 | APK / AAB valid + signed (identity `15b2f91a…c2594`) | **PASS** — unchanged, checksums re-verified |
| 22 | APK emulator install/launch (API 36) | **PASS** (unchanged artifact; prior verified) |
| 23 | No service-role key / token in app | **PASS** |

## Artifacts (unchanged; no rebuild required)

- `release/Weekend-v2.10.1-build25.apk` — SHA-256 `793f3ae77de64fada32cd29d240b2a352980c1e5ef242176f433efd723a4e302`
- `release/Weekend-v2.10.1-build25.aab` — SHA-256 `eb208fad4f67651bb4fac16c0662a67fe5906d040110f2d3d4a7aa7631e96428`

Version code 25 confirmed unused by owner; no source/version change → artifacts retained.

## Deferred features (safely disabled, not advertised)

- **Remote push (FCM):** foreground-only by owner decision. `send-notification` is
  deployed and no-ops gracefully; it does not falsely claim delivery.
- **Passkeys:** deferred pending RP-domain decision. Native path stays disabled;
  existing password/OTP auth intact.

## Conditions & caveats (owner Play Console actions, non-blocking)

1. Set Play Data Safety "Device identifiers = No" (foreground-only push).
2. No Play upload or publication is authorized by this session.

## Known limitations (non-blocking)

- No physical-device test (emulator only); artifact is unchanged from a prior
  verified emulator run.
- Certificate pinning is not implemented (system trust anchors only).
- Full realtime websocket message-push was not re-exercised this session (prior
  `phx_join ok` evidence stands); in-app message send/receive verified via REST.
- 2-account block/report e2e not re-run; the underlying RPCs and guards were
  verified in the authenticated sweep.

## Conclusion

**GREEN.** All release-blocking production defects are resolved and live-verified.
The owner may proceed to upload v2.10.1+25 to Google Play closed testing after
completing the two Play Console actions above.
