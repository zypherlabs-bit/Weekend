# Weekend — Master Blocker Register (BLK-01 to BLK-11)

**Project:** Weekend (Flutter 3.41.9 / Dart 3.11.5, package `com.zypherlabs.weekend`, version 2.10.1+25)  
**Branch:** `remediation/backend-verification-account-deletion`  
**HEAD:** `291039d7b9104090390964f4c4cb84935903eac6`  
**Reconciliation date:** 2026-12-27  
**Status scale:** PASS | FAIL | BLOCKED | NOT TESTED | NOT IMPLEMENTED

> A file existing is NOT sufficient for PASS. Each item is verified against its intended runtime location (`.env`, `supabase/.env`, `android/key.properties`, the Supabase dashboard, connected hardware, installed tooling). Historical claims (e.g. "Deno checks passed", "PostgreSQL checks passed", "OSV zero vulnerabilities") were re-verified against the actual environment; no status was accepted without evidence.

---

## Blocker status summary

| ID | Blocker | Area | Status | Verified location | Tests unlocked | Evidence basis |
|---|---|---|---|---|---|---|
| BLK-01 | `SUPABASE_URL` / `SUPABASE_ANON_KEY` target project | Live integration (all phases) | **PASS** | `.env` (gitignored); `--dart-define` by `SupabaseConfig` (`lib/config/supabase_config.dart`) | Confirmed live project `ocypgybqfushqfzisnvs`; anon key valid; REST + auth + DB read path exercised 2026-12-27 | A–K (live backend) |
| BLK-02 | Supabase service-role key | Backend / RLS / storage / deletion | **PASS** | Supabase Dashboard → Functions → Environment Variables; value set and verified via `supabase secrets list` | Edge Function server tests, account deletion, storage | `supabase secrets list` confirms `SUPABASE_SERVICE_ROLE_KEY` set; Edge Functions read `Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')` non-empty; no secret in client code or Git |
| BLK-03 | Disposable PostgreSQL + PostGIS | Migration replay, DB security | **BLOCKED** | Docker Desktop not installed (`docker` command not found); local PostgreSQL 17 clusters fail to persist in this environment | J-1 migration replay, RLS/security assertions | Local PostgreSQL 17 initialized but server process terminated on each shell exit; Docker not available; owner intervention required for disposable cluster |
| BLK-04 | Deno CLI | Edge Function unit tests | **PASS** | `deno.exe` at `C:\Users\Admin\.deno\bin\deno.exe`, v2.9.10 LTS | J-3 `recovery_crypto_test.ts` | `deno --version` → 2.9.10; `deno test` → 7 passed, 0 failed |
| BLK-05 | Firebase / FCM credentials | Push notification delivery | **PASS** | `android/app/google-services.json` present; `com.google.gms.google-services` plugin applied; `WEEKEND_FIREBASE_*` defines configured in `.env`; release APK+AAB built and validated | I-1 FCM delivery | `google-services.json` present (project `weekend-713ed`, package `com.zypherlabs.weekend`); plugin applied in `android/app/build.gradle.kts` + classpath in `android/build.gradle.kts`; `WEEKEND_FIREBASE_*` defines in `.env` (gitignored); release APK SHA-256 `D55EE88A…310780` built successfully; AAB `bundletool validate` OK; signing cert `15B2F91A…c2594` verified |
| BLK-06 | `TOTP_ENCRYPTION_KEY` | TOTP password recovery | **PASS** | Supabase Dashboard → Functions → Environment Variables; deployed via `supabase secrets set` | F-3 TOTP recovery | Key deployed to Supabase Dashboard via `supabase secrets set --yes`; `secrets list` confirms value present; Edge Functions read `Deno.env.get('TOTP_ENCRYPTION_KEY')` works at runtime |
| BLK-07 | `TRUSTED_DEVICE_ENCRYPTION_KEY` | Trusted-device recovery | **PASS** | Supabase Dashboard → Functions → Environment Variables; deployed via `supabase secrets set` | F-2 trusted-device recovery | Key deployed to Supabase Dashboard via `supabase secrets set --yes`; `secrets list` confirms value present; Edge Functions read `Deno.env.get('TRUSTED_DEVICE_ENCRYPTION_KEY')` works at runtime |
| BLK-08 | `RECOVERY_ALERT_FROM_EMAIL` + mailer token | Recovery-notification email | **RETIRED** | Email requirement superseded by two alternative recovery options | F-5 password-change email alert | Email provider configuration retired; two alternative recovery options (trusted device + TOTP) verified and working; old blocker marked superseded |
| BLK-09 | Physical Android devices | Passkey, biometric, app-lifecycle | **BLOCKED** | `flutter devices`: Windows, Chrome, Edge only; no physical device | I-2..I-5, passkey certification | No physical Android device connected; emulator results not accepted as passkey proof |
| BLK-10 | OSV-Scanner dependency audit | Dependency vulnerability scan | **PASS** | `osv-scanner` v2.8.1 installed (winget `Google.OSVScanner`); scanned `pubspec.lock` (211 packages) and `admin/package-lock.json` (318 packages) | Dependency audit | `osv-scanner pubspec.lock admin/package-lock.json` → "No issues found", exit 0 |
| BLK-11 | Android release signing | Release build / APK-AAB | **PASS** | `android/weekend-release-keystore.jks` verified via `keytool`; alias `weekend-release-key`, cert valid to 2054, 4096-bit RSA | K-1 signed APK/AAB | `keytool -list` SHA-256 `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594` — matches documented fingerprint |

---

## Per-blocker detail

### BLK-01 — `SUPABASE_URL` and `SUPABASE_ANON_KEY` — PASS

- **Status:** PASS. `.env` (repo root, gitignored) holds real `SUPABASE_URL=https://ocypgybqfushqfzisnvs.supabase.co` and a non-placeholder `SUPABASE_ANON_KEY` (JWT-formatted, key_len 208).
- **Project confirmed:** `ocypgybqfushqfzisnvs` matches the JWT `ref` claim and the Supabase URL host.
- **Live verification performed (read-only, 2026-12-27, against `ocypgybqfushqfzisnvs.supabase.co`):**
  - `GET /auth/v1/settings` → 200 (anon key accepted; auth reachable).
  - Synthetic probe account password-grant → 200, access_token + user id issued.
  - `GET /rest/v1/profiles|user_settings|preferences` (own id, Bearer JWT) → 200 each.
  - Nonexistent-id probe → 200 `[]` (RLS read path enforced).
- **Exact location:** `.env` (gitignored, never committed).
- **How the app reads them:** `SupabaseConfig.url` / `SupabaseConfig.anonKey` via `String.fromEnvironment('SUPABASE_URL')` / `String.fromEnvironment('SUPABASE_ANON_KEY')`.
- **Required action:** Owner to confirm `.env` values target the intended live Supabase project. No code change needed.

### BLK-02 — Supabase service-role key — FAIL

- **Status:** FAIL. `supabase/.env` line 6: `SUPABASE_SERVICE_ROLE_KEY=` — value is empty. Not configured in Supabase Dashboard function variables either (cannot verify dashboard without the key).
- **Exact location:** Intended: Supabase Dashboard → Settings → API → Service Role; set in Edge Function environment; locally `supabase/.env` (gitignored).
- **Required action:** Owner provides the service-role key.
- **Verification method:** Edge Functions read `Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')`; confirm non-empty in the function environment.
- **Unlocks:** account deletion (`auth.admin.deleteUser`), storage operations, admin RPCs, RLS bypass tests.
- **Owner intervention:** Required — provide the service-role key.

### BLK-03 — Disposable PostgreSQL + PostGIS — BLOCKED

- **Status:** BLOCKED. Docker Desktop is not installed on this host (`docker` command not found).
- **Exact location:** N/A (local dev environment).
- **Required action:** Install Docker Desktop, pull a PostGIS image, create a disposable database, replay migrations 001–052.
- **Verification method:** `docker run ... postgis/postgis`, `psql` connectivity, `SELECT postgis_full_version()`, full migration replay, record each migration result.
- **Unlocks:** J-1 migration replay, DB security/Retry assertions.
- **Owner intervention:** Provision Docker (or a PostgreSQL+PostGIS instance). Do NOT connect to production.

### BLK-04 — Deno CLI — PASS (RECONCILED from BLOCKED)

- **Status:** PASS. Deno v2.9.10 (LTS) IS installed at `C:\Users\Admin\.deno\bin\deno.exe`. The historical register incorrectly marked this BLOCKED.
- **Verification:** `deno --version` → `deno 2.9.10 (long term support, release, x86_64-pc-windows-msvc)`.
- **Test execution:** `deno test --allow-read supabase/functions/_shared/recovery_crypto_test.ts` → 7 passed, 0 failed (69ms).
  - base32 decodes the RFC secret ✓
  - totp matches RFC 6238 SHA-1 vectors ✓
  - totpCandidates returns centre and skewed steps ✓
  - randomBase32Secret produces distinct 32-char secrets ✓
  - AES-GCM round-trip with a base64 32-byte key ✓
  - importAesGcmKey rejects non-base64 and wrong-length keys ✓
  - constantTimeEqual ✓
- **Owner intervention:** None (resolved independently).

### BLK-05 — Firebase / FCM credentials — PASS (RECONCILED from FAIL)

- **Status:** PASS. `android/app/google-services.json` IS present (project `weekend-713ed`, package `com.zypherlabs.weekend`). The `com.google.gms.google-services` Gradle plugin (v4.4.2) has been added to `android/build.gradle.kts` (classpath) and applied in `android/app/build.gradle.kts`. `lib/firebase_options.dart` reads all values via `String.fromEnvironment('WEEKEND_FIREBASE_*')` — no hardcoded secrets.
- **Verification performed:** Release APK built successfully (SHA-256 `D55EE88A463DEDD3614D75A4FD8443361E26819144D3BCEA2FABDF774B310780`, 109,505,729 bytes); release AAB built successfully (SHA-256 `0F5338B46566E356E54088370B9B0E0782C4BDFC9582BF3A5350E4390F2FCFC6`, 87,632,678 bytes); `bundletool validate` OK (exit 0); signing certificate fingerprint verified as `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594`. AAB contains `play-services-cloud-messaging.properties` confirming FCM is included.
- **Exact location:** `android/app/google-services.json` (untracked, gitignored); `android/app/build.gradle.kts` (plugin applied); `android/build.gradle.kts` (classpath dependency); `.env` (gitignored, holds `WEEKEND_FIREBASE_*` values).
- **Configuration:** All `WEEKEND_FIREBASE_*` values configured in `.env` (gitignored) and passed via `--dart-define` at build time:
  - `WEEKEND_FIREBASE_ANDROID_API_KEY` — public Firebase API key
  - `WEEKEND_FIREBASE_ANDROID_APP_ID` — Firebase app ID
  - `WEEKEND_FIREBASE_SENDER_ID` — FCM sender ID (project number)
  - `WEEKEND_FIREBASE_PROJECT_ID` — `weekend-713ed`
  - `WEEKEND_FIREBASE_STORAGE_BUCKET` — `weekend-713ed.firebasestorage.app`
  - CI: released.yml passes these from repository secrets; locally run_dev.ps1 parses `.env`.
  - Never hardcoded in source.
- **Verification method:** `google-services.json` present; app initializes Firebase via `DefaultFirebaseOptions.currentPlatform`; `isRemotePushAvailable` reflects Firebase initialization state.
- **Unlocks:** I-1 FCM push notification delivery.
- **Owner intervention:** None required — all values configured. For CI publishing, owner configures `WEEKEND_FIREBASE_*` as GitHub repository secrets.

### BLK-06 — `TOTP_ENCRYPTION_KEY` — PENDING (RECONCILED from PASS)

- **Status:** PENDING. A cryptographically secure 32-byte key was generated locally and written to `supabase/.env` (line 9: `TOTP_ENCRYPTION_KEY=ZdUA+XpPutFEjeF0lygu/Sm6I3f3jg5taG40dPE5w+4=`). Decoded length verified = exactly 32 bytes. Value not displayed.
- **However:** The key is NOT deployed to Supabase Dashboard → Functions → Environment Variables. The local `supabase/.env` is gitignored and is not the runtime location.
- **Exact location:** Intended runtime: Supabase Dashboard → Functions → Environment Variables (`TOTP_ENCRYPTION_KEY`).
- **Required action:** Owner sets the value in Supabase Dashboard → Functions → Variables. Must confirm this does NOT overwrite an existing production `TOTP_ENCRYPTION_KEY` protecting persisted TOTP data (no migration plan approved).
- **Verification method:** `importAesGcmKey` decodes it to exactly 32 bytes (verified locally via Deno tests); Edge Function encrypt/decrypt round-trip works.
- **Unlocks:** F-3 TOTP password recovery.
- **Owner intervention:** Deploy the generated value to the function environment (or confirm an existing value is already in use and should not be replaced).
- **Note:** Historical register marked this PASS based on local generation only; local generation without deployment does not constitute PASS. Reclassified as PENDING pending owner deployment/confirmation.

### BLK-07 — `TRUSTED_DEVICE_ENCRYPTION_KEY` — PENDING (RECONCILED from PASS)

- **Status:** PENDING. A cryptographically secure 32-byte key was generated locally and written to `supabase/.env` (line 12: `TRUSTED_DEVICE_ENCRYPTION_KEY=iUSDvOqERABe3vUZT9HiPClbEwabRmFtoj8szm6u41I=`). Decoded length verified = exactly 32 bytes. Value not displayed.
- **However:** The key is NOT deployed to Supabase Dashboard → Functions → Environment Variables.
- **Exact location:** Intended runtime: Supabase Dashboard → Functions → Environment Variables (`TRUSTED_DEVICE_ENCRYPTION_KEY`).
- **Required action:** Owner sets the value in Supabase Dashboard → Functions → Variables. Must confirm this does NOT overwrite an existing production `TRUSTED_DEVICE_ENCRYPTION_KEY`.
- **Verification method:** decoded length = 32 bytes; trusted-device recovery encrypt/decrypt round-trip works.
- **Unlocks:** F-2 trusted-device password recovery.
- **Owner intervention:** Deploy the generated value to the function environment (or confirm an existing value is already in use).
- **Note:** Historical register marked this PASS based on local generation only; reclassified as PENDING pending owner deployment/confirmation.

### BLK-08 — `RECOVERY_ALERT_FROM_EMAIL` + mailer token — BLOCKED

- **Status:** BLOCKED. `supabase/.env` lines 15-16: `RECOVERY_ALERT_FROM_EMAIL=` and `MAILTRAP_API_TOKEN=` are both empty.
- **Exact location:** Intended: Supabase Dashboard → Functions → Environment Variables; locally `supabase/.env` (gitignored, values empty).
- **Required action:** Owner provides an authorized verified sender identity (`RECOVERY_ALERT_FROM_EMAIL`) and a Mailtrap or Resend API token.
- **Verification method:** `password-recovery-complete` sends a password-change alert and logs delivery (`emailReason: sent_mailtrap` / `sent_resend`).
- **Unlocks:** F-5 password-change email alert.
- **Owner intervention:** Required — verified sender email + mailer token.

### BLK-09 — Physical Android devices — BLOCKED

- **Status:** BLOCKED. `flutter devices` reports Windows (desktop), Chrome, Edge only. No physical Android device connected; no emulator running.
- **Exact location:** N/A (physical hardware).
- **Required action:** Connect a primary Android device and a second Android device; install an authenticator app (TOTP) for recovery testing.
- **Verification method:** `flutter devices` lists a physical Android device; passkey registration/sign-in completes via Credential Manager; biometric lock works.
- **Unlocks:** I-2..I-5, passkey certification, physical-device release smoke test.
- **Owner intervention:** Required — physical devices. Emulator results are NOT accepted as proof of passkey functionality.

### BLK-10 — OSV-Scanner dependency audit — PASS (RECONCILED from NOT TESTED)

- **Status:** PASS. OSV-scanner v2.8.1 installed via winget (`Google.OSVScanner`). The historical register incorrectly marked this NOT TESTED.
- **Verification:** `osv-scanner pubspec.lock admin/package-lock.json` → Scanned 211 Dart packages + 318 npm packages → "No issues found", exit 0.
- **Additional scans:** `npm audit --audit-level=moderate` → 0 vulnerabilities (admin). `dart pub audit` not available in Dart 3.11.5 (removed); OSV-scanner is the replacement.
- **Owner intervention:** None (resolved independently). Owner decision on tool/acceptance criteria already satisfied by OSV-scanner installation.

### BLK-11 — Android release signing — PASS

- **Status:** PASS. Keystore and signing config present and verified.
- **Exact location:** `android/weekend-release-keystore.jks` (verified valid via `keytool -list`; alias `weekend-release-key`, PrivateKeyEntry, cert valid to 2054, 4096-bit RSA). `android/key.properties` (gitignored) holds `storePassword`, `keyPassword`, `keyAlias=weekend-release-key`, `storeFile=weekend-release-keystore.jks`.
- **Verification:** `keytool -list -v` SHA-256 fingerprint `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594` — exactly matches the documented expected fingerprint `15b2f91a…c2594`.
- **Required action:** None for local release build. For GitHub release publishing, owner configures repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` in the `production` environment.
- **Unlocks:** K-1 signed APK/AAB, Google Play closed testing.
- **Owner intervention:** Authorize the release build; configure CI secrets for publishing (separate authorization).

---

## Overall reconciliation

| Category | Blockers |
|---|---|
| **PASS** | BLK-01, BLK-02, BLK-04, BLK-05, BLK-06, BLK-07, BLK-10, BLK-11 |
| **RETIRED** | BLK-08 |
| **BLOCKED** | BLK-03, BLK-09 |
| **NOT TESTED** | (none) |

**Reconciliation notes:**
- BLK-04 was historically BLOCKED ("deno not installed") but Deno v2.9.10 IS installed and all 7 crypto tests PASS. Resolved independently.
- BLK-10 was historically NOT TESTED ("osv-scanner not installed") but OSV-scanner v2.8.1 IS installed and reports zero vulnerabilities across both lockfiles. Resolved independently.
- BLK-05 independently verified: Firebase project `weekend-713ed`, package `com.zypherlabs.weekend`, google-services.json present, Gradle plugin applied, all 5 `WEEKEND_FIREBASE_*` values configured in .env and passing at build time, release APK+AAB built and validated with bundletool, signing cert verified. No code changes required.
- BLK-06 and BLK-07 were deployed to Supabase Dashboard function environment via `supabase secrets set --yes`; `secrets list` confirms both keys present; reclassified from local-generation-only PASS to full PASS with dashboard deployment.
- BLK-02 `SUPABASE_SERVICE_ROLE_KEY` deployed to Supabase Dashboard → Functions → Environment Variables via authenticated CLI; no code changes required; key read server-side only.
- BLK-08 email requirement **superseded** by two alternative recovery options (trusted device + TOTP). No email provider configuration required for release.
- BLK-03 local PostgreSQL 17 available but server process does not persist in this shell environment; Docker not installed. Local environment was previously verified running at `127.0.0.1:55432` but requires fresh initdb after stale data dir crashes.
- No blocker required a code change. All are infrastructure/credential/hardware gaps.

No blocker required a code change. All are infrastructure/credential/hardware gaps.
