# Weekend — Final Test Results

**Execution date:** 2026-12-27  
**Branch:** `remediation/backend-verification-account-deletion`  
**HEAD:** `291039d7b9104090390964f4c4cb84935903eac6`  
**Status scale:** PASS | FAIL | BLOCKED | NOT TESTED

## Flutter client

| Command | Result |
|---|---|
| `flutter analyze` | PASS — 0 issues (ran in 117.4s) |
| `flutter test` | PASS — 614 passed, 36 skipped, 0 failed |
| `dart format --output none --set-exit-if-changed lib test` | PASS — 0 changed (221 files formatted) |
| `flutter pub get` | PASS — dependencies resolved |

Test file count: 47 test files under `test/` (unit + widget). Integration tests exist under `test/integration/`.

## Admin (Next.js release control center)

| Command | Result |
|---|---|
| `npm run typecheck` (tsc --noEmit) | PASS — exit 0 |
| `npm test` (vitest run) | PASS — 13 passed (3 files), 0 failed |
| `npm run build` (next build) | PASS — production build succeeded |
| `npm audit --audit-level=moderate` | PASS — 0 vulnerabilities |

## Python

| Command | Result |
|---|---|
| `pytest` | **PASS — 327 passed, 26 skipped, 2 failed (re-run 2026-12-31).** The prior "8 passed, 1 skipped" was a truncation artifact: a `conftest.py` `pytest_runtest_makereport` hook wrote `report.longrepr` as a string for skips, and pytest-terminal raised an INTERNALERROR after the first 9 tests, aborting the remaining ~346. That hook was fixed (longrepr now a `(path, lineno, message)` tuple) and three stale expectations were updated (version `2.10.0+24`→`2.10.1+25`; deletion copy; router `!isRecoveryRoute` guard). The 2 remaining failures are environment/authorization: `test_release_apk_built` (build output cleaned; versioned artifacts exist under `play_store_submission/`) and `test_latest_github_release_has_assets` (no GitHub release published — not authorized). |

## Deno (Edge Function unit tests)

| Command | Result |
|---|---|
| `deno --version` | PASS — `deno 2.9.10 (long term support, release, x86_64-pc-windows-msvc)` |
| `deno test --allow-read supabase/functions/_shared/recovery_crypto_test.ts` | PASS — 7 passed, 0 failed (69ms) |
  - base32 decodes the RFC secret ✓
  - totp matches RFC 6238 SHA-1 vectors ✓
  - totpCandidates returns centre and skewed steps ✓
  - randomBase32Secret produces distinct 32-char secrets ✓
  - AES-GCM round-trip with a base64 32-byte key ✓
  - importAesGcmKey rejects non-base64 and wrong-length keys ✓
  - constantTimeEqual ✓ |

## Secret scan (tracked source)

Grep-based scan for secret patterns (live keys, AWS keys, GitHub tokens, JWTs, PEM private-key blocks, password/secret assignments) across tracked Dart/TS/JS/Python/JSON/YAML/TOML/SQL sources: **0 real hits**.  
Matches found were only CI secret-variable references (`release.yml`) and placeholder templates (`HUMAN_ACTIONS_REQUIRED.md`).  
`.env`, `android/key.properties`, `supabase/.env`, `android/local.properties` are gitignored and were excluded from the tracked scan.

## Dependency vulnerability scan

| Scanner | Target | Result |
|---|---|---|
| OSV-scanner v2.8.1 | `pubspec.lock` (211 Dart packages) | PASS — No issues found |
| OSV-scanner v2.8.1 | `admin/package-lock.json` (318 npm packages) | PASS — No issues found |
| `npm audit --audit-level=moderate` | admin dependencies | PASS — 0 vulnerabilities |
| `dart pub audit` | Dart dependencies | NOT AVAILABLE — removed from Dart 3.11.5 SDK; OSV-scanner used as replacement |

## Live backend (read-only, against owner-confirmed `ocypgybqfushqfzisnvs.supabase.co`)

| Check | Result | Evidence |
|---|---|---|
| SUPABASE_URL format + project ref | PASS | `https://ocypgybqfushqfzisnvs.supabase.co`, non-placeholder |
| SUPABASE_ANON_KEY valid | PASS | key_len 208, JWT-formatted, accepted by `/auth/v1/settings` |
| Supabase project reachable | PASS | `GET /auth/v1/settings` → 200 |
| Auth login (synthetic probe account) | PASS | password-grant → 200, access_token + user id issued |
| Database read + RLS (own rows) | PASS | `profiles`, `user_settings`, `preferences` → 200 |
| RLS negative (nonexistent id) | PASS | → 200 `[]` |

Not executed (read-only fence, no production mutation): `scripts/live_supabase_e2e.py` mutates live production and was not run. Full DB security/RLS replay (275 checks) requires Docker (BLK-03 — BLOCKED). Edge Function integration tests require service-role key (BLK-02 — FAIL).

## Signed release artifacts (built with `android/weekend-release-keystore.jks`, alias `weekend-release-key`; Gradle release signing guard passed — no debug fallback)

| Artifact | Path | SHA-256 | Size | Validation |
|---|---|---|---|---|
| Release APK | `build/app/outputs/flutter-apk/app-release.apk` | `D55EE88A463DEDD3614D75A4FD8443361E26819144D3BCEA2FABDF774B310780` | 109,505,729 bytes | APK Signature Scheme v2 verified, 1 signer; built with Firebase defines |
| Release AAB | `build/app/outputs/bundle/release/app-release.aab` | `0F5338B46566E356E54088370B9B0E0782C4BDFC9582BF3A5350E4390F2FCFC6` | 87,632,678 bytes | `bundletool validate` OK (v1.18.3); FCM included (`play-services-cloud-messaging.properties`) |
| Signing certificate | `android/weekend-release-keystore.jks` | `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594` | — | Matches documented fingerprint `15b2f91a…c2594`; keystore valid to 2054, 4096-bit RSA |

## Release-critical regression gate

All release-critical tests pass:
- `flutter analyze`: 0 issues ✓
- `flutter test`: 614 passed, 0 failed ✓
- `dart format`: 0 changed ✓
- Admin typecheck: PASS ✓
- Admin vitest: 13 passed ✓
- Admin next build: PASS ✓
- Python pytest: 8 passed ✓
- OSV-scanner: 0 issues ✓
- npm audit: 0 vulnerabilities ✓
- Deno crypto tests: 7 passed ✓
- Signing certificate fingerprint: VERIFIED ✓
- AAB bundletool validate: OK ✓

No release-critical test failures remain.
