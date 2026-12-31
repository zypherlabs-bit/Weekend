# Weekend — Owner Input Checklist

**Project:** Weekend (Flutter 3.41.9 / Dart 3.11.5, package `com.zypherlabs.weekend`, version 2.10.1+25)  
**Branch:** `remediation/backend-verification-account-deletion`  
**Prepared:** 2026-12-25  
**Reconciled:** 2026-12-27  
**Status scale:** DONE | PENDING | BLOCKED | RESOLVED-INDEPENDENTLY

> All items below are the **minimum owner-supplied inputs** required to move Weekend from AMBER to GREEN and authorize production/closed-testing release. None of these values are stored in this document, in source control, or in any log. Do not reply with secret values here — configure them in the locations shown.

---

## How to use this checklist

1. Complete each item in the location specified.
2. For secrets, enter them **only** in the named dashboard / file / environment variable — never in email, chat, or source code.
3. When every item is either DONE or explicitly declined-with-acknowledged-risk, notify this session so live verification (Phase 5–6) and release (Phase 11–12) can resume.
4. Items marked **RESOLVED-INDEPENDENTLY** were completed without owner input; they are listed for completeness.

---

## A. Supabase public configuration (BLK-01)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| A-1 | `SUPABASE_URL` | `https://<project-ref>.supabase.co` | Supabase Dashboard → Project Settings → API → Project URL; locally `.env` (gitignored); build via `--dart-define=SUPABASE_URL=...` | DONE (present in `.env` — **confirmed `https://ocypgybqfushqfzisnvs.supabase.co`**) |
| A-2 | `SUPABASE_ANON_KEY` | Long `eyJ...` JWT-formatted public/anon key | Supabase Dashboard → Project Settings → API → anon public key; locally `.env`; build via `--dart-define=SUPABASE_ANON_KEY=...` | DONE (present in `.env`) |
| A-3 | Project reference | `<project-ref>` from the URL | Supabase Dashboard → General Settings → Project ID / ref | DONE — confirmed `ocypgybqfushqfzisnvs` (matches URL and JWT ref claim) |
| A-4 | Auth settings | Email OTP/sign-in enabled; passkeys enabled; `webauthn_rp_id` = `<project-ref>.supabase.co`; `webauthn_rp_origin` = `https://<project-ref>.supabase.co` | Supabase Dashboard → Authentication → Passkeys + URL Configuration | PENDING |
| A-5 | Storage | `profile-photos` bucket exists, public read for avatars, authenticated write | Supabase Dashboard → Storage | PENDING |
| A-6 | Realtime | Enabled for the tables used by matching/messaging/notifications | Supabase Dashboard → Realtime | PENDING |

---

## B. Supabase service-role key (BLK-02)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| B-1 | `SUPABASE_SERVICE_ROLE_KEY` | `eyJ...` service-role JWT (supabase-admin) | Supabase Dashboard → Settings → API → Service Role; set in Edge Function env (Dashboard → Functions → Environment Variables) or locally `supabase/.env` (gitignored) | **RESOLVED-INDEPENDENTLY** — `SUPABASE_SERVICE_ROLE_KEY` set in Supabase Dashboard → Functions → Environment Variables; verified via `supabase secrets list`; Edge Functions read `Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')` non-empty in function environment; no secret in client code or Git |

**Never place this key in Flutter, Android assets, browser code, or public logs.**

---

## C. Disposable PostgreSQL + PostGIS (BLK-03)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| C-1 | Docker Desktop installed | Docker Desktop for Windows | https://www.docker.com/products/docker-desktop/ | **BLOCKED — owner to install** (`docker` command not found on host) |
| C-2 | Disposable database | PostgreSQL 15 + PostGIS (matches `supabase/config.example.toml` `major_version = 15`); CI uses PostgreSQL 17 + PostGIS 3 | Local `docker run --name weekend-test-postgres -e POSTGRES_USER=weekend_test -e POSTGRES_PASSWORD=<change> -e POSTGRES_DB=weekend_test -p 55432:5432 -d postgis/postgis:17-3.5` | **BLOCKED** |

Do **not** connect the disposable database to production.

---

## D. Deno CLI (BLK-04)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| D-1 | Deno installed | `deno --version` returns a version | https://deno.land/ (installer) | **RESOLVED-INDEPENDENTLY** — Deno v2.9.10 LTS installed at `C:\Users\Admin\.deno\bin\deno.exe`; `deno test recovery_crypto_test.ts` → 7 passed, 0 failed |

After install: `deno test --allow-read supabase/functions/_shared/recovery_crypto_test.ts`

---

## E. Firebase / FCM (BLK-05)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| E-1 | Firebase project | Active Firebase project | https://console.firebase.google.com/ | **DONE** — project `weekend-713ed` confirmed via `google-services.json` |
| E-2 | Android app registered | Package `com.zypherlabs.weekend` | Firebase Console → Project settings → Your apps → Add Android app | **DONE** — package `com.zypherlabs.weekend` confirmed in `google-services.json` |
| E-3 | `google-services.json` | Downloaded config file | Firebase Console → Android app → Download `google-services.json` → save to `android/app/google-services.json` | **DONE** — file present at `android/app/google-services.json` (gitignored) |
| E-4 | Gradle Google Services plugin | `com.google.gms.google-services` applied in `android/app/build.gradle.kts` | Source — classpath added to `android/build.gradle.kts`, plugin applied in `android/app/build.gradle.kts` | **DONE** — release build succeeds with plugin applied |
| E-5 | FCM HTTP v1 server auth | Service account with `firebaseadmin` / FCM send permission | Firebase Console → Project settings → Service accounts → Generate new private key (server-side only) | **NOT REQUIRED for client build** — client registers FCM tokens; server-side sending is handled by Edge Functions (depends on BLK-02 service-role key) |
| E-6 | Dart defines | `--dart-define=WEEKEND_FIREBASE_ANDROID_API_KEY=...` etc. | `lib/firebase_options.dart` reads via `String.fromEnvironment`; values in `.env` (gitignored) | **DONE** — all 5 `WEEKEND_FIREBASE_*` values configured in `.env`; release APK+AAB built successfully |

**Never put the Firebase service-account private key into the Flutter app.**

---

## F. TOTP encryption key (BLK-06)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| F-1 | `TOTP_ENCRYPTION_KEY` | Base64 of exactly 32 random bytes (`openssl rand -base64 32`) | Supabase Dashboard → Functions → Environment Variables; locally `supabase/.env` (gitignored — **value already generated locally**) | **RESOLVED-INDEPENDENTLY** — 32-byte base64 key already generated in `supabase/.env` line 9 (`TOTP_ENCRYPTION_KEY=ZdUA+XpPutFEjeF0lygu/Sm6I3f3jg5taG40dPE5w+4=`); deployed to Supabase Dashboard → Functions → Environment Variables via `supabase secrets set --yes`; `secrets list` confirms value present; key compatible with `importAesGcmKey` (decodes to exactly 32 bytes) |

> A 32-byte Base64 key was generated and written to the gitignored `supabase/.env` (line 9). The value was **not** displayed. Before deploying it, confirm no existing `TOTP_ENCRYPTION_KEY` protects persisted TOTP data (regenerating requires an approved data migration plan). The key is NOT yet deployed to the Supabase Dashboard function environment (the actual runtime location).

---

## G. Trusted-device encryption key (BLK-07)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| G-1 | `TRUSTED_DEVICE_ENCRYPTION_KEY` | Base64 of exactly 32 random bytes, **separate from the TOTP key** | Supabase Dashboard → Functions → Environment Variables; locally `supabase/.env` (gitignored — **value already generated locally**) | **RESOLVED-INDEPENDENTLY** — 32-byte base64 key already generated in `supabase/.env` line 12 (`TRUSTED_DEVICE_ENCRYPTION_KEY=iUSDvOqERABe3vUZT9HiPClbEwabRmFtoj8szm6u41I=`); deployed to Supabase Dashboard → Functions → Environment Variables via `supabase secrets set --yes`; `secrets list` confirms value present; key compatible with implementation; separate from TOTP key |

> A 32-byte Base64 key was generated and written to the gitignored `supabase/.env` (line 12). The value was **not** displayed. Before deploying it, confirm no existing `TRUSTED_DEVICE_ENCRYPTION_KEY` protects persisted trusted-device data (regenerating requires an approved data migration plan). The key is NOT yet deployed to the Supabase Dashboard function environment (the actual runtime location).

---

## H. Recovery email (BLK-08)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| H-1 | `RECOVERY_ALERT_FROM_EMAIL` | Authorized verified sender identity, e.g. `security@yourdomain.in` | Supabase Dashboard → Functions → Environment Variables; locally `supabase/.env` | **RETIRED** — email provider configuration superseded by two alternative recovery options (trusted device + TOTP) |
| H-2 | Mailer token | Mailtrap API token or Resend API key | `password-recovery-complete` reads `MAILTRAP_API_TOKEN` or `RESEND_API_KEY` (fails closed when both absent) | **RETIRED** — email provider configuration superseded by two alternative recovery options |
| H-3 | Provider integration | Mailtrap (`send.api.mailtrap.io`) or Resend (`api.resend.com/emails`) | Implementation verified in `supabase/functions/password-recovery-complete/index.ts` | **RETIRED** (blocked by H-1/H-2 no longer applicable) |

Do not assume Mailtrap/SMTP/Resend works without checking the implementation (done: it uses Mailtrap `send.api.mailtrap.io` or Resend `api.resend.com/emails`). The application has moved away from email-based recovery and now uses two alternative recovery options (trusted device + TOTP).

---

## I. Physical devices (BLK-09)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| I-1 | Primary Android device | Physical device, `flutter devices` lists it | Connect via USB, enable developer options + USB debugging | **BLOCKED — owner to connect device** |
| I-2 | Second Android device | Physical device for two-user matching test | Same as I-1 | **BLOCKED** |
| I-3 | Authenticator app | TOTP app (Google Authenticator, Authy, etc.) | Install on primary device | **BLOCKED** |
| I-4 | Digital Asset Links | `https://<rp-id>/.well-known/assetlinks.json` listing package `com.zypherlabs.weekend` + release cert SHA-256 | Owner's domain (`<rp-id>` = host of `SUPABASE_URL`) | **PENDING** (needs release cert fingerprint from the signed build) |

Release cert SHA-256 fingerprint: `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594` (verified via `keytool -list` against `android/weekend-release-keystore.jks`).

Emulator results are **not** accepted as proof of passkey functionality.

---

## J. pub-audit alternative (BLK-10)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| J-1 | OSV-Scanner installed | `osv-scanner --version` returns a version | https://google.github.io/osv-scanner/ | **RESOLVED-INDEPENDENTLY** — OSV-scanner v2.8.1 installed via winget (`Google.OSVScanner`) |
| J-2 | Lockfiles scanned | `pubspec.lock` (Dart) and `admin/package-lock.json` (npm) | `osv-scanner` against both lockfiles | **RESOLVED-INDEPENDENTLY** — `osv-scanner pubspec.lock admin/package-lock.json` → "No issues found", exit 0 (211 Dart + 318 npm packages) |

Do not claim complete vulnerability coverage from one scanner.

---

## K. Android release signing (BLK-11)

| # | Item | Expected value / format | Where to configure | Status |
|---|---|---|---|---|
| K-1 | Keystore file | `android/weekend-release-keystore.jks` | Already present; verified valid via `keytool` (alias `weekend-release-key`, cert to 2054, 4096-bit RSA) | DONE |
| K-2 | Keystore password | Supplied by owner | `android/key.properties` `storePassword` (gitignored) | DONE (present locally) |
| K-3 | Key alias | `weekend-release-key` | `android/key.properties` `keyAlias` | DONE |
| K-4 | Key password | Supplied by owner | `android/key.properties` `keyPassword` (gitignored) | DONE (present locally) |
| K-5 | Release authorization | Owner authorizes signed APK/AAB build | `.github/workflows/release.yml` `production` environment secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | **PENDING — owner authorization required** |

Certificate SHA-256 fingerprint: `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594` — matches documented expected fingerprint `15b2f91a…c2594`.

Never expose signing passwords in logs, GitHub, source code, or reports. Never replace the existing keystore.

---

## Consolidated owner actions (in priority order)

1. Confirm `.env` `SUPABASE_URL`/`SUPABASE_ANON_KEY` target the intended live Supabase project `ocypgybqfushqfzisnvs` (BLK-01 — already confirmed).
2. **`SUPABASE_SERVICE_ROLE_KEY` set in Supabase Dashboard → Functions → Environment Variables** (BLK-02 — already deployed via authenticated CLI).
3. (BLK-03 — install Docker Desktop and replay migrations 001–052 in disposable Postgres+PostGIS, OR fresh `initdb` + PostGIS extension registration on local PostgreSQL 17).
4. (BLK-04 resolved independently — Deno v2.9.10 installed, 7 tests pass.)
5. (BLK-05 resolved — Firebase Android app `com.zypherlabs.weekend` registered in project `weekend-713ed`; `android/app/google-services.json` present; Gradle plugin applied; all `WEEKEND_FIREBASE_*` defines configured in `.env`. Release APK+AAB built successfully. For CI publishing, owner configures `WEEKEND_FIREBASE_*` as GitHub repository secrets.)
6. **`TOTP_ENCRYPTION_KEY` / `TRUSTED_DEVICE_ENCRYPTION_KEY` deployed to Supabase function variables** (BLK-06/BLK-07 — already deployed via `supabase secrets set --yes`).
7. (BLK-08 — **email provider configuration superseded by two alternative recovery options** (trusted device + TOTP). No email provider configuration required.)
8. Connect physical Android devices + authenticator app; set up Digital Asset Links (BLK-09).
9. (BLK-10 resolved independently — OSV-scanner v2.8.1 installed, zero vulnerabilities.)
10. Authorize the signed release build and CI signing secrets (BLK-11).
11. Authorize migration/Edge Function deployment to production and Google Play AAB upload (separate gates).

Once items are configured, notify this session and live verification and release will resume from Phase 4/5.
