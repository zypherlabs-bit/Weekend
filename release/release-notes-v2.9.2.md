# Weekend v2.9.2 (prerelease) — for owner review

**NOT a certified Google Play release.** Decision B (Google Play production
readiness) is **NO-GO** pending staging integration testing, physical-device
testing, and owner approval. These artifacts are published as a clearly-labelled
prerelease for internal testing and owner review only. Do not submit to Google
Play without explicit owner authorization.

## Release identification

| Field | Value |
|-------|-------|
| App name | Weekend |
| Package ID | `com.zypherlabs.weekend` |
| Version name | `2.9.2` |
| Version code | `22` |
| Git branch | `release/weekend-production-go` |
| Git commit | `d90191cde0d3f2e33a796e2e18d3c167f2ee69bf` |
| Signing certificate SHA-256 | `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594` |

## Downloads

| File | Purpose | Size | SHA-256 |
|------|---------|------|---------|
| `Weekend-v2.9.2-release.aab` | Google Play submission artifact | 83.2 MB | `c7e8ff6592b87ad89d38ac0121640209bce3b5f7382009b1bf0acd80b7d4b8df` |
| `Weekend-v2.9.2-release.apk` | Direct-install artifact (universal) | 103.6 MB | `7111304ece8a352a80d350166586bb0b185882ff34ad7ac1636c324f70973c1f` |
| `SHA256SUMS.txt` | Checksums for AAB + APK | — | — |
| `RELEASE_MANIFEST.md` | Full release metadata | — | — |

## Signing

Signed with the **existing production release key** (not regenerated):
`CN=Weekend, OU=Weekend, O=ZypherLabs` — RSA-4096 — SHA-256:
`15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594`

This is the same certificate as previous Weekend releases. Not a
development-signed build.

## Version note

Version `2.9.2+22` is used because `2.9.1+21` is already published as GitHub
Release v2.9.1. Version codes are never reused.

## Verification

```
sha256sum -c SHA256SUMS.txt
```

## Decision status

| Decision | Result |
|----------|--------|
| Build and artifact readiness (Decision A) | **GO** |
| Google Play production readiness (Decision B) | **NO-GO** — pending owner actions |

See `docs/WEEKEND_FINAL_PRODUCTION_CERTIFICATION.md` for the complete
certification, blocker register, and outstanding owner actions.

## Install (APK)

1. Download `Weekend-v2.9.2-release.apk`.
2. Verify its SHA-256 against `SHA256SUMS.txt`.
3. Open it and confirm Android's "install from this source" prompt.
4. Launch Weekend and sign in, or create an account.

Requirements: Android 7.0+ (API 24), arm64-v8a / armeabi-v7a / x86_64.
