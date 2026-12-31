# Weekend — Security Audit

**Execution date:** 2026-12-27  
**Branch:** `remediation/backend-verification-account-deletion`  
**HEAD:** `291039d7b9104090390964f4c4cb84935903eac6`  
**Target:** owner-confirmed Supabase project `ocypgybqfushqfzisnvs` (read-only)

## Scope
Application-level security review: authentication/authorization, RLS coverage, privilege boundaries, SECURITY DEFINER safety, injection/XSS/CSRF/IDOR, rate limiting, file upload, secrets, logging, deletion completeness, dependencies, Android permissions, release config.

## Findings

| Severity | ID | Finding | Status / remediation |
|---|---|---|---|
| Low | S-01 | Secret scan on tracked source: 0 real hits. `.env`, `key.properties`, `supabase/.env`, `local.properties` gitignored. | PASS — no secrets in tracked source |
| Low | S-02 | Release signing identity verified against original keystore (`15b2f91a…c2594`); no debug fallback; Gradle signing guard enforced. | PASS |
| Low | S-03 | Release-mode `SupabaseConfig.assertLiveConfigured()` rejects placeholder/loopback config. | PASS |
| Low | S-04 | Read-only RLS read boundary verified (own rows only; nonexistent id → `[]`). | PASS (partial) |
| Medium | S-05 | Full DB security/RLS replay (275 checks) and PostgREST probes not re-executed (Docker not installed, BLK-03). | BLOCKED — historical 275/275 not re-verified |
| Medium | S-06 | Edge Function authorization probes, storage/write tests, realtime, deletion not executed (service-role key not provided, BLK-02). | BLOCKED |
| Low | S-07 | Dependency vulnerability scan performed via OSV-scanner v2.8.1 against `pubspec.lock` (211 Dart packages) and `admin/package-lock.json` (318 npm packages): 0 issues found. `dart pub audit` unavailable in Dart 3.11.5 (removed); OSV-scanner used as replacement. | PASS |
| Medium | S-08 | Firebase/FCM not configured (`google-services.json` absent); remote push unverified (BLK-05). App degrades to local/Realtime-only notifications. | PENDING |
| Low | S-09 | Trusted-device approval recovery not implemented (documented product limitation, not marked PASS). | DOCUMENTED LIMITATION |

## Certification statement

No critical or high-severity security findings were identified in the checks that *could* be executed. Secret scan (tracked source): 0 real hits. OSV-scanner dependency audit: 0 issues across Dart and npm lockfiles. Deno crypto tests: 7 passed. RLS read boundary verified: PASS. Signing identity verified: PASS. However, the application cannot be certified fully secure because the full database security replay, Edge Function authorization audit, storage/write tests, realtime authorization, and physical-device negative-authz testing were not executed (blocked on BLK-02/BLK-03/BLK-09). Clean dependency/secret scans alone do not establish security.

No production RLS policies, Auth settings, or data were changed. No secrets were exposed.
