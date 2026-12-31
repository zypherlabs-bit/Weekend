# Weekend — Owner Actions Required

**Execution date:** 2026-12-27  
**Branch:** `remediation/backend-verification-account-deletion`  
**HEAD:** `291039d7b9104090390964f4c4cb84935903eac6`

The following owner inputs/actions are required to close the remaining blockers and resume live verification, physical-device testing, and release certification. No secret values should be sent in chat — configure each in the location shown.

## Blocker summary

| ID | Blocker | Status | Required owner action |
|---|---|---|---|
| BLK-01 | `SUPABASE_URL` / `SUPABASE_ANON_KEY` target | **CONFIRMED** | Confirmed: `ocypgybqfushqfzisnvs` is the intended live project. No further action. |
| BLK-02 | `SUPABASE_SERVICE_ROLE_KEY` | PENDING | Provide the service-role key (Supabase Dashboard → Settings → API → Service Role). Set it in Edge Function environment variables (or `supabase/.env` locally). Never place in Flutter/client bundles. |
| BLK-03 | Docker Desktop + disposable Postgres+PostGIS | PENDING | Install Docker Desktop; run a disposable PostgreSQL 15 + PostGIS database; replay migrations 001–052; re-run the 275-check DB security/RLS suite and 16 PostgREST probes. Do not connect to production. |
| BLK-04 | Deno CLI | RESOLVED-INDEPENDENTLY | Deno v2.9.10 LTS installed (`C:\Users\Admin\.deno\bin\deno.exe`); `deno test recovery_crypto_test.ts` → 7 passed, 0 failed. No owner action needed. |
| BLK-05 | Firebase / FCM | PENDING | Register package `com.zypherlabs.weekend` in a Firebase project; download `android/app/google-services.json`; supply `WEEKEND_FIREBASE_ANDROID_API_KEY`/`_APP_ID`/`_SENDER_ID`/`_PROJECT_ID`/`_STORAGE_BUCKET` dart-defines for release builds. Server-side: FCM service account with FCM send permission. Never put the service-account private key in the Flutter app. |
| BLK-06 | `TOTP_ENCRYPTION_KEY` | PENDING (deploy or confirm) | A 32-byte Base64 key was generated locally in `supabase/.env`. Deploy it to Supabase Dashboard → Functions → Environment Variables, OR confirm an existing production `TOTP_ENCRYPTION_KEY` is already in use and must not be replaced (no approved migration plan). |
| BLK-07 | `TRUSTED_DEVICE_ENCRYPTION_KEY` | PENDING (deploy or confirm) | A 32-byte Base64 key was generated locally in `supabase/.env` (separate from TOTP key). Deploy to function variables, OR confirm an existing production key is in use and must not be replaced. |
| BLK-08 | `RECOVERY_ALERT_FROM_EMAIL` + mailer token | PENDING | Provide a verified sender email (`RECOVERY_ALERT_FROM_EMAIL`) and a Mailtrap API token or Resend API key. `password-recovery-complete` fails closed (503) when both are absent. Do not introduce a new email provider without authorization. |
| BLK-09 | Two physical Android devices | PENDING | Connect two physical Android devices with USB debugging enabled. Supported Android versions; passkey-capable accounts; authenticator app (TOTP) installed; device logs inspectable. Emulator results are not accepted for passkey certification. |
| BLK-10 | OSV-Scanner dependency audit | RESOLVED-INDEPENDENTLY | OSV-scanner v2.8.1 installed (winget `Google.OSVScanner`); `osv-scanner pubspec.lock admin/package-lock.json` → "No issues found", exit 0 (211 Dart + 318 npm packages). `npm audit` → 0 vulnerabilities. No owner action needed. |

## Digital Asset Links (for passkeys)

After the signed release build, the release certificate SHA-256 is `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594`. Serve the assetlinks entry at `https://<rp-id>/.well-known/assetlinks.json` where `<rp-id>` is the host of `SUPABASE_URL`:

`[{"relation":["delegate_permission/common.handle_all_urls"],"target":{"namespace":"android_app","package_name":"com.zypherlabs.weekend","sha256_cert_fingerprints":["15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594"]}}]`

## Product limitation (documented, not a blocker to close)

Trusted-device approval recovery is **not implemented**. It was previously reported as missing and is deliberately not marked PASS. Either implement it as a separately scoped, owner-approved, tested feature, or document it as a remaining product limitation in the release notes.

## Authorization gates (separate, not granted here)

1. Production migrations and Edge Function deployment — owner authorization required.
2. Git commit and push — owner authorization required. No commit/push was performed in this session.
3. Google Play AAB upload and submission — owner authorization required. The signed AAB is available locally but has not been uploaded.

## Next session

Once the above inputs are configured, resume live verification (Phase 4–6), physical-device smoke testing (Phase 10), Play closed-testing handoff (Phase 11), final documentation (Phase 12), and re-run the GO/NO-GO gate review (Phase 13), then request commit/push authorization (Phase 14).
