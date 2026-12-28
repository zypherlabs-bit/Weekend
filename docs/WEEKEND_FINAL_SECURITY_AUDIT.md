# Weekend Final Security Audit

**Branch:** `release/weekend-production-go`
**Commit:** `e3a404ef88d5b1a20c3b7f65267e3bbb5d4e9c2d`
**Date:** Tue Dec 08 2026
**Application ID:** `com.zypherlabs.weekend`
**Version:** 2.9.1+21
**Auditor:** Release certification process

## 1. Audit scope

- `AndroidManifest.xml` (permissions, flags, network security config, deep links)
- `android/app/build.gradle.kts` (signing guard, R8/minification, WebAuthn config)
- `android/gradle.properties` (JVM sizing, worker caps)
- `lib/` (Flutter/Dart source: config, providers, repositories, features, services, routing)
- `pubspec.yaml` / `pubspec.lock` (dependency declarations)
- `supabase/migrations/` and `supabase/functions/` (reviewed for client-side exposure — NOT modified)
- Network security config (`res/xml/network_security_config.xml`)
- Backup rules (`res/xml/backup_rules.xml`)

Production Supabase project, RLS policies, Edge Functions, migrations, credentials, and application ID were NOT modified (preserved per non-negotiable constraints).

## 2. Mobile application findings

### PASS — Configuration & hardening

| Check | Result | Evidence |
|-------|--------|----------|
| `usesCleartextTraffic="false"` | PASS | `AndroidManifest.xml` line 35 |
| `allowBackup="false"` | PASS | `AndroidManifest.xml` line 36 |
| Network security config: system trust anchors only | PASS | `res/xml/network_security_config.xml` — `<base-config cleartextTrafficPermitted="false">`, `src="system"` |
| Debug-overrides: system trust anchors only (no user CAs) | PASS | `res/xml/network_security_config.xml` lines 13–17 |
| Minimal permissions (no legacy storage permissions) | PASS | `AndroidManifest.xml` — INTERNET, ACCESS_NETWORK_STATE, CAMERA, ACCESS_COARSE/FINE_LOCATION, POST_NOTIFICATIONS, RECORD_AUDIO, USE_BIOMETRIC, USE_FINGERPRINT only |
| No `WRITE_EXTERNAL_STORAGE` / `READ_EXTERNAL_STORAGE` | PASS | Not declared; scoped storage + system Photo Picker used |
| Release minification (R8) enabled | PASS | `build.gradle.kts` `isMinifyEnabled = true`, `isShrinkResources = true` |
| `debugShowCheckedModeBanner: false` | PASS | `lib/main.dart` line 143 |
| Release guard: refuses debug-signed release | PASS | `build.gradle.kts` release-signing guard (`allowDebugSigning` opt-in only) |
| `extractNativeLibs="false"` | PASS | `AndroidManifest.xml` — 16 KB page-size best practice |

### PASS — Secrets & credentials

| Check | Result | Evidence |
|-------|--------|----------|
| No hardcoded Supabase URL/anon key | PASS | `lib/config/supabase_config.dart` uses `String.fromEnvironment` |
| No service-role key in client code | PASS | Service role used only server-side in `account-deletion` Edge Function |
| No hardcoded API keys / tokens scanned | PASS | Secret-scan patterns (`sk-`, `AIza`, `ya29`, Supabase JWT) — no matches in `lib/` |
| `.env`, `key.properties`, `*.jks` git-ignored | PASS | `.gitignore` lines 20, 29, 25 |
| `.env` not committed | PASS | `.env` untracked, git-ignored |

### PASS — Build/signing integrity

| Check | Result | Evidence |
|-------|--------|----------|
| Release APK signature valid | PASS | `apksigner verify` — exit 0 |
| Signing certificate = production upload cert | PASS | `CN=Weekend, OU=Weekend, O=ZypherLabs`; SHA-256 `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594` |
| Package ID correct | PASS | `com.zypherlabs.weekend` (aapt2 + apksigner) |
| No debug signing in release artifacts | PASS | Gradle guard enforced; key.properties used |

### NOT_TESTED (environment)

| Check | Reason |
|-------|--------|
| Live RLS / authorization negative tests | No staging Supabase project or controlled test accounts available |
| Vulnerable dependency scan (reliable DB) | No network vulnerability-database scan performed; 125 packages have newer versions but none flagged critical/high in this audit |
| Insecure WebView settings | No WebView with remote content identified in audit scope |
| Sensitive information in logs | Static review only; no device log capture |

## 3. Supabase security (reviewed, not live-tested)

The following were reviewed against `supabase/migrations/` and `supabase/functions/` but NOT executed against a live backend (no staging project):

- RLS enabled on sensitive tables (migrations 002, 005, 008, 038)
- Conversation membership restrictions
- Storage ownership policies (`profile-photos` bucket)
- Edge Function authentication (JWT validation)
- Input validation
- Account deletion via service-role Edge Function (server-side authorization)

**Negative authorization tests NOT executed** (User A cannot read B's messages, cannot edit B's profile, cannot delete B's photos, blocked-user restrictions, unauthenticated access blocked) — require a staging backend. See BLK-007.

## 4. Dependency security

`flutter pub outdated` reports 125 packages with newer versions, all within declared constraint ranges (`^` compat). No package was flagged as having a critical/high exploitable vulnerability in this audit. No blind upgrades were performed (risk of breaking Credential Manager / passkey / Firebase / Supabase compatibility).

Residual risk: routine dependency drift. Documented as accepted lower-severity risk; recommend scheduled dependency-audit cadence via `flutter pub audit` / GitHub Dependabot once a staging/CI pipeline is available.

## 5. Age restrictions (18+)

Reviewed (not live-tested):
- Server-side age enforcement: `search_profiles` hard filter, `updateDateOfBirth` validation (age 18–120), migration 028 adult-only enforcement
- Frontend date-of-birth check in signup wizard (frontend-only, not sufficient alone — backed by server constraints)

Live underage-registration rejection and age-modification tests NOT executed (no staging backend). See BLK-001 / BLK-006.

## 6. Findings summary

| Severity | Count | Disposition |
|----------|-------|-------------|
| Critical | 0 | — |
| High | 0 | (live RLS/auth verification blocked — BLK-001/BLK-007, not a code finding) |
| Medium | 0 | — |
| Low | 0 | — |
| Informational / residual | 1 | Dependency drift (125 outdated packages; accepted risk) |

No critical or high-severity exploitable findings. All security-relevant configuration hardened. Live-backend security verification (RLS, negative authorization) is BLOCKED pending staging provisioning — not a code defect.

## 7. Conclusion

Mobile application security configuration is production-hardened. No secrets in client code, no cleartext traffic, backup disabled, minimal permissions, release signing with production certificate, R8 minification enabled. **GO for security configuration; live-backend verification BLOCKED (BLK-001/BLK-007).**
