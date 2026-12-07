# Weekend Release Blocker Register

**Branch:** `release/weekend-production-go`
**Commit:** `e3a404ef88d5b1a20c3b7f65267e3bbb5d4e9c2d`
**Date:** Tue Dec 08 2026
**Application ID:** `com.zypherlabs.weekend`
**Version:** 2.9.1+21

## Register format

| ID | Severity | Description | Root cause | Files affected | Fix implemented | Regression test | Verification evidence | Remaining risk | Status |
|----|----------|-------------|------------|----------------|-----------------|-----------------|----------------------|----------------|--------|

Severity: Critical / High / Medium / Low.
Status: OPEN / FIXED / VERIFIED / BLOCKED / NOT_TESTED.

---

## 1. Blocker register (authoritative)

| ID | Severity | Description | Root cause | Files affected | Fix implemented | Regression test | Verification evidence | Remaining risk | Status |
|----|----------|-------------|------------|----------------|-----------------|-----------------|----------------------|----------------|--------|
| BLK-001 | High | No staging Supabase project → backend integration tests (4.A–4.H) not executed against a live backend | No non-production Supabase project provisioned; no controlled staging test accounts | — | None (requires owner-provisioned staging) | Staging integration suite | Not executed | Live backend behaviour (RLS, auth, likes, matches, chat, photo upload, account deletion) unverified | BLOCKED |
| BLK-002 | High | No physical Android devices → physical-device verification not executed | No physical devices available in this environment | — | None (requires device access) | Device test suite | Not executed | Device-specific behaviour (install, launch, swipe, photo upload, background/resume) unverified on real hardware | BLOCKED |
| BLK-003 | Medium | Performance and stability not measured | No physical devices or profiling instrumentation | — | None | Performance suite | Not measured | Cold startup, memory, ANRs, crashes, battery unverified | BLOCKED |
| BLK-004 | Medium | `test/discover_deck_test.dart` not executable in this Windows environment | dartdevc/flutter_test SDK-resolution quirk (load-dependent, intermittent) | `test/discover_deck_test.dart` | None (test retained, not weakened) | `flutter test` (full suite) | 438 passed / 1 blocked; `flutter analyze lib` clean | Discover-deck widget behaviour covered only by alternative evidence (analyze + filter/schema tests) | BLOCKED (environment, not code defect) |
| BLK-005 | High | Public privacy policy URL not yet revalidated after parked-domain migration | Policy pages moved to GitHub Pages; rendered content and HTTPS accessibility need owner/final confirmation | `docs/` policy pages | Owner to confirm public privacy URL renders actual policy on mobile | — | Not revalidated in this session | Play Store listing requires a genuine, accessible privacy policy | BLOCKED (owner review) |
| BLK-006 | High | Account deletion not verified on a disposable staging account | No staging environment / accounts available | `lib/repositories/auth_repository.dart`, `supabase/functions/account-deletion` | None | Account-deletion test | Not executed | Secure deletion, data retention, storage handling unverified end-to-end | BLOCKED |
| BLK-007 | High | Live RLS / authorization negative tests not executed | No staging backend | `supabase/migrations/`, RLS policies | None | RLS negative-authorization suite | Not executed | Cross-user data access (read B's messages, edit B's profile) unverified on live backend | BLOCKED |
| BLK-008 | Medium | Play Console declarations not drafted/submitted | Requires owner approval; not submitted without authorization | — | None | — | Not drafted | Store listing completeness unverified | BLOCKED (owner approval) |
| BLK-009 | Low | 16 KB page-size compatibility not validated on-device | No 16 KB page-size physical device available | `AndroidManifest.xml` (`extractNativeLibs="false"`) | Configuration set correctly | — | `extractNativeLibs="false"` confirmed in manifest; 3 ABIs present | 16 KB behaviour on Android 15+ devices unverified | NOT_TESTED (device) |
| BLK-010 | Low | Dependency advisories (125 packages have newer versions) | Routine dependency drift; none flagged critical/high exploitable in this audit | `pubspec.yaml`, `pubspec.lock` | None (no blind upgrades) | `flutter analyze` clean | No critical/high exploitable findings recorded | Residual lower-severity advisories documented as accepted risk | DOCUMENTED |

---

## 2. Gates that remain OPEN (prevent Decision B GO)

- Staging backend integration (BLK-001)
- Physical-device verification (BLK-002)
- Performance/stability measurement (BLK-003)
- Public privacy policy final confirmation (BLK-005)
- Account deletion on staging (BLK-006)
- Live RLS negative-authorization tests (BLK-007)
- Play Console declarations + owner approval (BLK-008)

## 3. Gates VERIFIED (Decision A — Build readiness)

- Release build succeeds (APK + AAB) — VERIFIED
- AAB signed with production certificate — VERIFIED
- APK signed with production certificate — VERIFIED
- Package ID `com.zypherlabs.weekend` — VERIFIED (aapt2 + apksigner)
- Version 2.9.1+21 — VERIFIED
- Certificate fingerprint `15b2f91a...2594` matches approved upload certificate — VERIFIED
- Artifacts pass validation (bundletool validate, apksigner verify, aapt2 dump) — VERIFIED
- SHA-256 checksums generated — VERIFIED
- APK installs/launches — NOT_TESTED (no device)
- `flutter analyze lib` clean — VERIFIED
- `flutter test` 438 pass / 1 block — VERIFIED

---

**Prepared by:** Release certification process
**Review required:** Owner must review all BLOCKED items before Decision B GO.
