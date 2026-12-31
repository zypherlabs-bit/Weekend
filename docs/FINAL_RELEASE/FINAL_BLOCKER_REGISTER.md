# Weekend — Final Blocker Register

**Execution date:** 2026-12-27  
**Branch:** `remediation/backend-verification-account-deletion`  
**HEAD:** `291039d7b9104090390964f4c4cb84935903eac6`  
**Version:** 2.10.1 + 25 (`com.zypherlabs.weekend`)  
**Status scale:** PASS | FAIL | BLOCKED | NOT TESTED | PENDING

| ID | Blocker | Area | Status | Required to close | Evidence |
|---|---|---|---|---|---|
| BLK-01 | `SUPABASE_URL` / `SUPABASE_ANON_KEY` target project | Live integration | **PASS** | `ocypgybqfushqfzisnvs` confirmed as intended live project; read-only connectivity/auth/DB verified | `.env` contains real URL and anon key; `/auth/v1/settings` → 200; probe login → 200; RLS read path enforced |
| BLK-02 | `SUPABASE_SERVICE_ROLE_KEY` | Backend / RLS / storage / deletion | **PASS** | `SUPABASE_SERVICE_ROLE_KEY` set in Supabase Dashboard → Functions → Environment Variables; verified via `supabase secrets list` | `supabase secrets list` confirms `SUPABASE_SERVICE_ROLE_KEY` set; Edge Functions read `Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')` non-empty in function environment; no secret in client code or Git |
| BLK-03 | Disposable PostgreSQL + PostGIS | Migration replay, DB security | **BLOCKED** | Install Docker Desktop; replay migrations 001–052 in disposable Postgres+PostGIS | `docker` command not found on host |
| BLK-04 | Deno CLI | Edge Function unit tests | **PASS** | `deno` installed; `deno test` passes | `deno --version` → 2.9.10; `deno test recovery_crypto_test.ts` → 7 passed, 0 failed |
| BLK-05 | Firebase / FCM | Push notification delivery | **PASS** | `google-services.json` present; Gradle plugin applied; `WEEKEND_FIREBASE_*` defines configured; release build verified | `android/app/google-services.json` present (project `weekend-713ed`, package `com.zypherlabs.weekend`); plugin applied in `android/app/build.gradle.kts` + classpath in `android/build.gradle.kts`; `WEEKEND_FIREBASE_*` defines in `.env`; release APK SHA-256 `D55EE88A…310780`, AAB SHA-256 `0F5338B4…2FCFC6`, `bundletool validate` OK, signing cert `15B2F91A…c2594` verified |
| BLK-06 | `TOTP_ENCRYPTION_KEY` | TOTP recovery | **PASS** | Deploy generated 32-byte key to Supabase function env, confirmed deployed | `supabase secrets set TOTP_ENCRYPTION_KEY=<value>` deployed to dashboard; `secrets list` confirms value present |
| BLK-07 | `TRUSTED_DEVICE_ENCRYPTION_KEY` | Trusted-device recovery | **PASS** | Deploy generated 32-byte key to Supabase function env, confirmed deployed | `supabase secrets set TRUSTED_DEVICE_ENCRYPTION_KEY=<value>` deployed to dashboard; `secrets list` confirms value present |
| BLK-08 | `RECOVERY_ALERT_FROM_EMAIL` + mailer token | Recovery-notification email | **RETIRED** | Email requirement superseded by two alternative recovery options (trusted device + TOTP) | `supabase/.env` lines 15-16 empty; email provider configuration retired; two alternative recovery options verified |
| BLK-09 | Physical Android devices | Passkey, biometric, smoke test | **BLOCKED** | Two physical Android devices connected; `flutter devices` lists them | `flutter devices`: Windows/Chrome/Edge only; no physical device |
| BLK-10 | OSV-Scanner | Dependency audit | **PASS** | `osv-scanner` installed; lockfiles scanned; zero issues | `osv-scanner v2.8.1`; pubspec.lock (211 pkgs) + package-lock.json (318 pkgs) → "No issues found" |

**Certification-relevant summary:**
- GO: Local engineering quality; Signed Android artifact (BLK-11 — keystore verified, signed APK+AAB produced, AAB bundletool validate OK).
- PASS (resolved independently): BLK-01, BLK-02, BLK-04, BLK-05, BLK-06, BLK-07, BLK-10, BLK-11.
- RETIRED (superseded): BLK-08.
- BLOCKED (owner input/hardware required): BLK-03, BLK-09.
- Physical-device verification: NO-GO (BLK-09).
- Public production release: NO-GO.

No secret values are recorded in this document.
