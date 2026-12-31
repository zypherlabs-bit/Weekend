# Weekend — Android Build Verification

**Date:** 2026-12-20

## Build commands (reproduced from `.github/workflows/release.yml`)

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  -PSUPABASE_URL="$SUPABASE_URL" \
  -PPASSKEY_REQUIRE_RP_ID=true

flutter build appbundle --release \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  -PSUPABASE_URL="$SUPABASE_URL" \
  -PPASSKEY_REQUIRE_RP_ID=true
```

Credentials were read from the git-ignored `.env`; the anon key was never
printed.

## Artifact metadata

| Field | APK | AAB |
|---|---|---|
| Path | `release/Weekend-v2.10.1-build25.apk` | `release/Weekend-v2.10.1-build25.aab` |
| Package | `com.zypherlabs.weekend` | `com.zypherlabs.weekend` |
| versionCode | `25` | `25` |
| versionName | `2.10.1` | `2.10.1` |
| minSdk | `24` | `24` |
| targetSdk | `36` | `36` |
| compileSdk | `36` | `36` |
| Label | `Weekend` | `Weekend` |
| Size | 109,174,965 B (104.1 MB) | 87,454,141 B (83.4 MB) |
| SHA-256 | `793f3ae7…a4e302` | `eb208fad…1e96428` |

## Signing

- APK: APK Signature Scheme v2, 1 signer.
- DN: `CN=Weekend, OU=Weekend, O=ZypherLabs, L=Unknown, ST=Unknown, C=US`.
- SHA-256: `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594`
  (matches historical Play upload identity `15b2f91a…c2594`).
- AAB: `jarsigner -verify` → `jar verified.`
- Not the debug key.

## Binary verification

| Check | Result |
|---|---|
| Production URL embedded | **PASS** (`ocypgybqfushqfzisnvs` found) |
| Placeholder URL/key | **PASS** (absent) |
| Emulator loopback `10.0.2.2` | **PASS** (absent) |
| Guest-mode debug define | **PASS** (absent) |
| `service_role` key marker | **PASS** (absent) |

## Emulator verification

- Device: `Weekend_API36` (Android 16 / API 36).
- Install: `adb install -r` → **Success**.
- Launch: `MainActivity` foreground, no `FATAL EXCEPTION`, no Supabase/GoTrue/
  PostgREST errors in logcat; intro video audio focus requested.
- Full login journey: not automated (no UI-automation driver); backend auth
  verified via direct API probes.
- Physical device: **not available**.

## Notes

- `localhost` / `127.0.0.1` strings are present in the binary (library-internal
  loopback strings); the configured backend is production, verified by the
  presence of the production URL and absence of placeholder/loopback config.
- Passkey RP ID derives to the `*.supabase.co` host; serving `assetlinks.json`
  there is not possible without a custom domain, so Android Credential Manager
  passkeys cannot complete on this build (see KNOWN_ISSUES.md).
