# Dependency vulnerability audit — 2026-12-14

**Scope:** admin npm tree, Flutter/Dart Pub packages, resolved Android Maven
runtime classpath, Edge Function imports.
**Method:** `npm audit` for npm; OSV.dev `querybatch` for Pub and Maven
coordinates resolved from `flutter pub deps --json` and
`gradlew app:dependencies --configuration releaseRuntimeClasspath`.

## 1. Admin npm

| State | Critical | High | Moderate | Total |
|---|---|---|---|---|
| Before | 2 | 2 | 2 | 6 |
| After | 0 | 0 | 0 | 0 |

Upgrades applied:

| Package | Before | After |
|---|---|---|
| `next` | 15.5.29 | 16.5.1 |
| `zod` | 3.24.x | 4.6.7 |
| `vitest` | 3.2.7 | 5.1.2 |

`npm run verify` (typecheck, 9 Vitest tests, Next production build) passes.
`npm audit --audit-level=high` is now a CI gate.

## 2. Flutter/Dart (Pub)

- Packages queried: **211**
- Known OSV vulnerabilities: **0**

The Dart 3.11.5 SDK still has no `dart pub audit`; OSV was queried directly.

## 3. Android Maven (resolved release runtime classpath)

- Resolved coordinates: **174**
- Before remediation: **1** finding
  - `com.google.guava:guava@33.3.1-android` — `GHSA-xxph-c9ww-hj94`
    (high, uncontrolled memory allocation during deserialization), pulled
    transitively by `androidx.media3:media3-common:1.9.2`.
- Fix: Gradle constraint pins `com.google.guava:guava:33.7.2-android`
  (first patched Android artifact).
- After remediation: **0** findings. Gradle resolves
  `33.3.1-android -> 33.7.2-android`.

Two other raw matches were requested-version false positives:
`play-services-basement` resolves to 18.9.0 (fixed in 18.0.2) and
`kotlin-stdlib` resolves to 2.2.20 (fixed in 1.6.0).

The signed v2.10.0 APK/AAB predate this Gradle change. They must be rebuilt and
re-verified before publication; they are not claimed as patched artifacts.

## 4. Edge Functions

- `@supabase/supabase-js@2.45.6` (9 functions) and `@2` (send-notification):
  no known OSV advisory.
- `deno.land/std@0.224.0` is a remote URL import and is not covered by OSV.
- No `deno.lock` exists, so deploys are not reproducible from a lockfile. This
  remains an **accepted, tracked exception** (owner: backend; revisit before
  next Edge Function deploy).

## 5. SBOM

`reports/release_v2.10/sbom.cdx.json` regenerated: **526 components**
(Dart + npm). Maven and Edge Function imports are covered by this report, not
by the SBOM generator.

## 6. Remaining security exceptions

| Exception | Rationale / mitigation | Owner | Expiry |
|---|---|---|---|
| Edge Functions use remote URL imports with no lockfile | Imports are version-pinned except `send-notification` (`@2`); function code is reviewed and deployed by the owner | backend | next Edge Function deploy |
| GitHub Actions use major-version tags | Upstream actions are maintained by GitHub/Supabase; pin to SHAs as hardening | maintainers | next workflow change |
| Signed artifacts predate the Guava constraint | Rebuild required before release; existing artifacts are not claimed as patched | release owner | before publication |
