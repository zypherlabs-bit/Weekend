# Security Audit Report — Weekend 2.10.1+25

## Scope
Application, backend, dependency and artifact security review of the Weekend
repository at `9fc0375`, plus verification of the freshly built 2.10.1+25
artifacts. No production data was read or modified. No secret value is
reproduced in this report.

## Checks performed
- Secret scan of tracked files, build logs and submission artifacts.
- Android manifest / network security config / signing verification.
- Flutter source review for hardcoded keys, debug endpoints, insecure HTTP,
  sensitive logging, upload validation and input sanitisation.
- Supabase RLS, storage policies, edge-function authorisation and grants review.
- Dependency audits: `npm audit`, Play-audit dependency tests, `flutter pub outdated`.
- Admin dashboard auth/session/headers review.

## Actual results (severity → component → result)

| Severity | Component | Finding | Status |
|---|---|---|---|
| Critical | App / signing | Release artifact signed with debug key would permanently consume package signing identity | **Mitigated**: build.gradle.kts fails closed unless `key.properties` is complete; verified artifacts use production cert `15B2F9…2594` |
| Critical | Secrets | Service-role key or signing password in source/artifacts | **PASS**: none found; `.env`, `key.properties`, `.jks` git-ignored and untracked; JWT-pattern scan clean |
| High | Transport | Cleartext traffic | **PASS**: `usesCleartextTraffic=false`, network security config denies cleartext globally, no user CA overrides |
| High | App | Sensitive debug logging | **PASS**: `debugPrint` logs error types/codes only; FCM token is hashed and never echoed |
| High | Backend | Unrestricted RLS / public private data | **PASS (code)**: 46 migrations, RLS on all sensitive tables, 046 scopes profile SELECT/storage reads; live state NOT VERIFIED |
| High | Backend | Edge functions trusting caller identity | **PASS (code)**: all active functions verify JWT and re-derive relationship server-side; 2 retired functions return HTTP 410 |
| High | Play | Privacy / deletion web resource functional | **BLOCKED**: pages reachable but operator/contact placeholders and deletion page has no form endpoint |
| Medium | App | Client MFA attempt limiter is in-process memory | **Documented limitation**: server-side Supabase limits still apply |
| Medium | Backend | Gemini edge functions have no per-caller rate limit | **Open**: requires owner-authorised production change |
| Medium | Backend | `spatial_ref_sys` RLS held (migration 029) | **Open**: vendor-owned table; risk limited to EPSG reference data |
| Medium | Backend | Deterministic referral codes, default-ALL grants, FL-12 HMAC keying | **Open**: documented residuals requiring owner decision |
| Medium | Supply chain | 133 Flutter packages have newer versions | **Reported, not asserted vulnerable**: pinned Dart SDK has no `dart pub audit`; npm audit = 0 |
| Low | Repo | Stale debug-signed APKs with release-sounding names | **Open**: do not publish or use as update baseline |
| Low | Repo | Unreferenced Kotlin `app/` leftovers | **Open**: dead code, not part of build |

## Evidence
- `apksigner verify --verbose`: `Verifies`, v2 scheme, 1 signer, cert SHA-256
  `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594`.
- `keytool -printcert -jarfile` on AAB: identical certificate.
- `aapt dump xmltree`: no `android:debuggable`; `allowBackup=0`,
  `usesCleartextTraffic=0`.
- Release R8: `isMinifyEnabled=true`, `isShrinkResources=true`, mapping files
  present in `build/app/outputs/mapping/release/`.
- `python -m pytest tools/play_store_audit -q`: 65 passed, 1 skipped
  (includes `test_secrets.py` and `test_signing.py`).
- `npm audit --audit-level=high`: 0 vulnerabilities.
- Node guard tests: 24 passed, including refusal to leak DB passwords and
  refusal to accept production targets in staging tooling.
- Supabase: `profile-photos` bucket is private, 10 MB, MIME-restricted;
  policies scope `(storage.foldername(name))[1] = auth.uid()::text` and, in
  migration 046, to the photo row owner. Message flood guard 20/min/sender;
  report 20/day; support tickets 5/24h.
- Admin: scrypt password hashing, TOTP with replay registry, 5-failure lockout,
  HS256 8h `__Host-` httpOnly/secure/SameSite=Strict cookies, security headers,
  GitHub URL allowlist to prevent stored XSS.

## Issues discovered
No critical exploitable defect was found in the reviewed static implementation.
The open items above are owner-dependent backend changes, documentation/
identity gaps, and repository hygiene.

## Fixes completed
- In-app verified policy links added (no parked domain, no fabricated content).
- Match timestamp parsing hardened against malformed server data.
- CI format gate made fail-closed; formatting drift removed.
- Fresh artifacts built from the established signing identity and verified.

## Outstanding blockers
OA-01, OA-02, OA-03, OA-10, OA-12, OA-13, OA-14 in `OWNER_ACTION_REQUIRED.md`.
Live-backend security posture is **NOT VERIFIED** because no authoritative
read-only access was authorised.

## Exact next steps
1. Obtain owner authorisation for read-only live RLS/storage/edge verification.
2. Implement owner-approved fixes for F6-R/F14-R/FL-12 and apply migration 028
   only after backup verification and written approval.
3. Configure Firebase/FCM and publish `assetlinks.json`.
4. Re-run the secret scan and Play-audit suite after any change.
