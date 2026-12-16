# Google Play Closed-Testing Readiness — Weekend 2.10.1+25

## Scope
Final acceptance assessment for preparing a signed closed-testing candidate for
a **new personal Google Play Developer account**. This is not an authorisation
to upload, publish or request production access.

**Assessment date:** 2026-12-16
**Repository:** `release/closed-testing-preparation` @ `61e064bf09bd7e600288562ac3a4f5586f186c9f`

## Final status

> **BLOCKED — NOT READY FOR CLOSED TESTING**

Technical build readiness is **PASS**. Submission readiness is **not achieved**
because live-backend verification, physical-device testing, functional deletion
web resource, legal identity/contact details and store screenshots remain
owner-dependent or unverified. Per the acceptance rule, an unverified critical
requirement must not be reported as READY.

## Acceptance criteria (actual results)

| # | Criterion | Result | Evidence / gap |
|---|---|---|---|
| 1 | Flutter and Android release builds succeed | **PASS** | `build_apk_final.txt`, `build_aab_final.txt`, both exit 0 |
| 2 | Fresh APK and AAB generated | **PASS** | `play_store_submission/` artifacts, 2026-12-16 |
| 3 | APK and AAB signatures verified | **PASS** | `apksigner verify`, `keytool -printcert -jarfile`; cert `15B2F9…2594` |
| 4 | Version information consistent | **PASS** | pubspec `2.10.1+25`, manifest `versionCode=25`, notes/checksums aligned |
| 5 | No critical unresolved app security defect | **PASS (static)** | 65 Play-audit tests pass; secret scan clean; R8 on; cleartext off |
| 6 | No critical auth / data-access defect | **PASS (static) / BLOCKED (live)** | RLS + edge auth reviewed in code; live project not queried |
| 7 | Essential dating workflows pass | **PARTIAL** | 555 unit/widget tests pass; 36 staging integration tests skipped (no `WK_*` config); no live workflow run |
| 8 | Backend configuration verified | **PARTIAL** | Live host in APK/AAB and non-secret config verified; live RLS/data/config not verified |
| 9 | Google Play policy requirements reviewed | **PASS (review)** | `GOOGLE_PLAY_POLICY_CHECKLIST.md`, official sources cited |
| 10 | Privacy and account-deletion disclosures accurate | **BLOCKED** | Policies are on GitHub Pages with placeholder operator/contact; deletion page has no form endpoint (email fallback) |
| 11 | Store listing assets and metadata prepared | **PARTIAL** | Icon + feature graphic ready; phone screenshots NOT READY; support email unverified |
| 12 | No release artifact mismatch | **PASS** | APK/AAB both 2.10.1+25, single signing identity, checksummed |
| 13 | Remaining owner-only actions documented | **PASS** | `OWNER_ACTION_REQUIRED.md` |

## Checks performed
- Full read-only audit of Flutter, Android, Supabase (46 migrations + 10 edge
  functions), admin app, CI/CD, legal docs, release history and PR #7 state.
- Quality gates: format, analyze, 555 Flutter tests, admin typecheck + 13 tests
  + npm audit, 24 backend guard tests, 65 Play-audit tests.
- Artifact build and independent verification (see `BUILD_PROVENANCE_REPORT.md`).
- Official Google Play documentation reviewed for target API, account deletion,
  AAB/versioning, closed testing and child safety.

## Issues discovered
- Historical version mismatch: published `v2.10.0` assets were `2.9.3+23`.
- Formatting drift with a fail-open CI gate.
- Match-list could be dropped by a single malformed server timestamp.
- No in-app privacy / deletion / safety policy links.
- Stale `SECURITY.md` supported-version table.
- Owner-dependent: legal identity/contact, functional deletion web resource,
  screenshots, reviewer account, physical devices, Firebase/FCM config,
  live backend verification, child-safety self-certification.

## Fixes completed
All code/config defects above fixed in commit `61e064b`; see
`RELEASE_AUDIT_REPORT.md` and `SECURITY_AUDIT_REPORT.md`.

## Outstanding blockers
See `OWNER_ACTION_REQUIRED.md` items OA-01 … OA-14. The gating ones for closed
testing are OA-01 (legal identity/contact), OA-02 (deletion web endpoint),
OA-04 (physical devices), OA-05 (reviewer account), OA-06 (screenshots),
OA-07 (child-safety self-certification) and OA-08 (confirm code 25 unused).

## Exact next steps to reach READY
1. Complete OA-01, OA-02, OA-04, OA-05, OA-06, OA-07 and OA-08.
2. Re-run `flutter analyze`, `flutter test` and the Play-audit suite on the
   final tree; if any source changes, rebuild and re-sign the AAB.
3. Perform and record the physical-device matrix in
   `PHYSICAL_DEVICE_TEST_REPORT.md`.
4. Perform only safe read-only live-backend checks and record results in
   `BACKEND_VERIFICATION_REPORT.md`.
5. Reassess this document; only then change the status to
   **READY WITH OWNER ACTIONS** or **READY FOR CLOSED TESTING**.
6. Upload the AAB only after explicit owner authorisation. Production launch
   remains a separate approval decision.
