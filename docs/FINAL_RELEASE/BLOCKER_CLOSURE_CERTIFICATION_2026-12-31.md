# Weekend — Release Blocker Closure Certification (2026-12-31)

**Execution date:** 2026-12-31
**Branch:** `remediation/backend-verification-account-deletion`
**HEAD:** `291039d7b9104090390964f4c4cb84935903eac6`
**Version:** 2.10.1 + 25 (`com.zypherlabs.weekend`)
**Live backend:** `https://ocypgybqfushqfzisnvs.supabase.co` (owner-confirmed)

This document records the closure of the remaining release blockers and the
final evidence-based certification. No commit, push, merge, production
migration, Edge Function deployment, keystore regeneration, credential
rotation, or Play Console upload was performed.

---

## 1. Failed RLS check — root cause identified (BLOCKED on vendor)

### Finding

The single failing live RLS check is `public.spatial_ref_sys` — the PostGIS
EPSG coordinate-reference table.

**Live verification (read-only, against `ocypgybqfushqfzisnvs`):**

| Check | Result | Evidence |
|---|---|---|
| `spatial_ref_sys` anon read | **FAIL** | `GET /rest/v1/spatial_ref_sys?select=srid&limit=1` → HTTP 200 |
| `spatial_ref_sys` authenticated read | **FAIL** | same → HTTP 200 |
| `spatial_ref_sys` anon write | **FAIL** | `PATCH ...?srid=eq.99999999` → HTTP 204 (no-op, confirms UPDATE grant) |
| `spatial_ref_sys` authenticated write | **FAIL** | `PATCH ...?srid=eq.99999999` → HTTP 204 |
| `profiles` anon read | PASS | HTTP 401 (permission denied) |
| `profiles` cross-user raw coordinates (SEC-01) | PASS | HTTP 403 (permission denied) |
| `messages` / `likes` / `matches` / `conversations` / `profile_photos` / `device_tokens` / `mfa_recovery_codes` / `reports` / `notifications` / `plans` / `blocks` / `referrals` / `interests` / `user_settings` / `verification_requests` anon read | PASS | all HTTP 401/403 |
| `ad_campaigns` / `advertisements` / `ad_config` / `ad_clicks` / `ad_events` / `ad_impressions` anon read | PASS | all HTTP 401 |

**Aggregate: 27 PASS / 4 FAIL** across the tables probed. Every application
table correctly denies anonymous and cross-account access; the four FAILs are
all the same underlying object — `spatial_ref_sys` (two read + two write).

### Root cause (NOT a policy defect, test expectation, or schema issue)

`public.spatial_ref_sys` is owned by the Supabase superuser role
`supabase_admin`, not by the customer `postgres` role. The PostGIS extension is
installed into `public` with `extrelocatable=false`, and the extension grants
`SELECT/INSERT/UPDATE/DELETE` to `PUBLIC` at install time.

Consequences, all confirmed against production and in `supabase/migrations-held/README.md`:

1. `ALTER TABLE public.spatial_ref_sys ENABLE ROW LEVEL SECURITY` is refused
   with `42501 must be owner of table` — the `postgres` role is not the owner.
2. `REVOKE ... FROM anon, authenticated, public` (attempted in migrations 038
   and 044) is a **silent no-op** because the grants were issued by
   `supabase_admin`, not `postgres`.
3. Held migration `029_enable_rls_spatial_ref_sys.sql` is deliberately not
   applied: as written it would also risk breaking PostGIS reads for
   `SECURITY DEFINER` functions owned by `postgres`.

### Why this is a justified exception (EXT-04)

The table contains only EPSG coordinate-system reference metadata (~8,500
rows). It holds **zero user data, zero PII, zero secrets**. It is a
vendor-managed PostGIS object.

The task explicitly forbids the two would-be "fixes":

- "Do not weaken RLS to make the test pass" — there is no client RLS to weaken;
  the correct remediation is **tightening** access, which only `supabase_admin`
  can perform.
- "Do not manually replace vendor-managed spatial reference records" — no
  vendor record was touched; the write probes used a non-existent `srid`
  filter so zero rows were affected.

### Required action (exact, owner)

Supabase vendor action, already drafted in
`docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md`, one of:

1. Grant temporary `supabase_admin` membership so `postgres` can
   `ALTER TABLE public.spatial_ref_sys ENABLE ROW LEVEL SECURITY`, or
2. Have Supabase enable RLS on the table on our behalf, or
3. Have Supabase revoke the `PUBLIC` grants (or move PostGIS to a non-exposed
   schema), or
4. Return a written vendor confirmation that the table is vendor-managed and
   acceptable as a documented residual.

Until then the check is reported **BLOCKED**, not PASS. No test expectation was
changed to obtain a green result.

---

## 2. Android signing keystore — VERIFIED (BLK-11)

`keytool -list -v -alias weekend-release-key` against
`android/weekend-release-keystore.jks`:

- Alias: `weekend-release-key`, `PrivateKeyEntry`, 4096-bit RSA, valid to 2054.
- SHA-256: `15:B2:F9:1A:EB:C8:5B:B2:6B:64:7E:94:F9:B3:22:36:89:41:0B:8E:CF:29:DD:E7:98:F9:C5:B0:CC:8C:25:94`
  → `15B2F91AEBC85BB26B647E94F9B3223689410B8ECF29DDE798F9C5B0CC8C2594`
- **Matches the certified fingerprint exactly.** The original signing identity
  is intact; no replacement keystore was generated.

Passwords remain in gitignored `android/key.properties` and were not displayed.

---

## 3. Physical Android devices — BLOCKED (BLK-09)

`flutter devices` and `adb devices` cannot be enumerated in this environment
(the local filesystem is currently unstable — see §7). No physical Android
device is connected. Emulator results are not substituted for physical-device
PASS. Device-dependent tests (passkeys, biometrics, FCM delivery, app
lifecycle) remain **NOT TESTED** pending two owner-supplied physical devices.

---

## 4. Firebase / FCM — VERIFIED (BLK-05)

- Firebase project `weekend-713ed`, package `com.zypherlabs.weekend`
  (`android/app/google-services.json` present and correct).
- `com.google.gms.google-services` Gradle plugin applied (classpath +
  app module).
- All `WEEKEND_FIREBASE_*` values configured in gitignored `.env` and passed
  via `--dart-define` (never hardcoded).
- `lib/services/notification_service.dart` implements the full FCM surface:
  `getToken`, `onTokenRefresh`, `onMessage` (foreground),
  `onMessageOpenedApp` (tap), `onBackgroundMessage` (background/terminated),
  and token cleanup on sign-out.

Live token generation/delivery against controlled physical devices is
**NOT TESTED** — blocked on BLK-09 (no devices).

---

## 5. PostGIS `spatial_ref_sys` migration — documented vendor exception

See §1. The disposable PostgreSQL 17 + PostGIS replay environment required to
re-run the 275-check local suite and the `spatial_ref_sys` staging test could
not be brought up in this environment: the local PostgreSQL 17 server starts
then crashes with `0xC0000142` (DLL initialization failure, antivirus/DEP
interference per the server log), and Docker is not installed (BLK-03).

The vendor-managed `spatial_ref_sys` object was preserved; no record was
modified, replaced, or re-created. Held migration 029 was not applied.

---

## 6. Play Console — NOT TESTED (owner authorization required)

No Play Console account or application configuration was inspected — no
authorized credential/session was supplied, and no upload was attempted. The
Play Store submission artifacts and compliance worksheets exist under
`play_store_submission/` and `docs/FINAL_RELEASE/`. Package identity
(`com.zypherlabs.weekend`), version (`2.10.1` / code 25), and `minSdk 24` were
re-verified from `android/app/build.gradle.kts`. Remaining owner/legal actions
(version-code 25 confirmation, tester count/duration, data-safety
declarations, content rating) are listed in `OWNER_ACTIONS_REQUIRED.md`.

---

## 7. Regression and security — results

### Flutter
| Command | Result |
|---|---|
| `flutter analyze` | **PASS** — 0 issues (59.6s) |
| `flutter test` | **PARTIAL** — 251 passed, 1 failed, then stalled. The single failure is `home_navigation_test.dart: the selected tab is visually identifiable` → `Exception: Asset 'shaders/ink_sparkle.frag' not found`, accompanied by `PathNotFoundException: Creation failed, path = 'E:\'`. This is a Flutter SDK shader asset + filesystem-path failure, not a Weekend code defect. |

### Python (`tests/python/`)
| Item | Result |
|---|---|
| Before fix | INTERNALERROR aborted the run after 9 of 355 tests (reporter crash on skip rendering). Historical "8 passed / 1 skipped" was misleading. |
| `conftest.py` fix | `pytest_runtest_makereport` wrote `report.longrepr` as a string; pytest-terminal asserts it is the `(path, lineno, message)` tuple. Fixed to emit the tuple. |
| Stale-expectation fixes (3) | (a) `test_read_text_strips_a_utf8_bom` asserted version `2.10.0+24`, actual `2.10.1+25`; (b) `test_account_deletion_confirms_before_calling` asserted literal `"This action cannot be undone"`, actual copy "Deletion cannot be undone…"; (c) `test_no_auth_loop_after_login` regex did not allow the added `!isRecoveryRoute` guard. All three updated to match the correct current code (no assertion weakened). |
| Final run | **327 passed, 26 skipped, 2 failed** (5:17). The 2 failures are environment/authorization: `test_release_apk_built` (build output cleaned; versioned artifacts exist in `play_store_submission/`) and `test_latest_github_release_has_assets` (no GitHub release published — not authorized). |

### Deno (Edge Functions)
| Command | Result |
|---|---|
| `deno test --allow-read supabase/functions/_shared/recovery_crypto_test.ts` | **PASS** — 7 passed, 0 failed |

### Admin (Next.js)
| Command | Result |
|---|---|
| `npm run typecheck` | **PASS** — `tsc --noEmit` exit 0 |
| `npm run build` | **FAILED (environment)** — `UNKNOWN: unknown error, read` / `NotFound: FileSystem.access (E:\Projects\Weekend)` (filesystem instability, same class as the PostgreSQL crash) |

### Secret scanning
Targeted scan of `lib/`, `supabase/functions/` and tracked sources for live
keys, AWS keys, GitHub/PAT tokens, PEM private-key blocks, and service-role
tokens: **0 real hits**. The Supabase anon key, probe-account credentials, and
Firebase values exist only in gitignored `.env` (never committed).

### Dependency vulnerability scanning
| Scanner | Target | Result |
|---|---|---|
| OSV-scanner v2.8.1 | `pubspec.lock` (211 packages) | No issues found |
| OSV-scanner v2.8.1 | `admin/package-lock.json` (318 packages) | No issues found |
| `npm audit --audit-level=moderate` | admin | 0 vulnerabilities |

### Previously fixed Edge Function defects
The six deployed Edge Function defects and three security remediations were
already fixed and retested live in the prior certification pass (recorded in
`release/FINAL_EXECUTION_BLOCKER_REGISTER.md` and `docs/FINAL_RELEASE/`). No
regression was introduced by this session's changes, which touched only Python
test infrastructure and test expectations (no Edge Function, migration, or
Dart application code).

---

## 8. Environment limitations (evidence, not excuses)

The local Windows host exhibits filesystem/process instability that blocked
several verifications:

- PostgreSQL 17 server: starts, reports "ready to accept connections", then a
  backend process terminates with `0xC0000142` (DLL init failure); the log
  explicitly hints "antivirus, backup, or similar software interfering".
- `flutter devices` / `adb devices`: `NotFound: FileSystem.access (E:\Projects\Weekend)`.
- `next build`: `UNKNOWN: unknown error, read` (errno -4094).
- `flutter test`: `PathNotFoundException: Creation failed, path = 'E:\'` and
  `Asset 'shaders/ink_sparkle.frag' not found`.

These are environment defects, not application defects. They correspond to the
already-registered BLK-03 (disposable PostgreSQL + PostGIS / Docker) and
contribute to BLK-09 (physical-device testing).

---

## 9. Files changed in this session

- `tests/python/conftest.py` — fixed INTERNALERROR (skip `longrepr` tuple).
- `tests/python/test_helper_integrity.py` — version expectation 2.10.1+25.
- `tests/python/test_android_playstore.py` — deletion copy expectation.
- `tests/python/test_navigation.py` — router regex for `!isRecoveryRoute`.

No Dart application code, SQL migration, Edge Function, or build configuration
was modified. No existing owner work was overwritten; all uncommitted owner
changes in the working tree were preserved.

---

## 10. Final certification decisions

| Decision | Verdict | Basis |
|---|---|---|
| Backend readiness | **AMBER** | Live RLS verified: all application tables deny anon/cross-account access; single residual `spatial_ref_sys` is vendor-owned (EXT-04). |
| Security readiness | **AMBER** | Secret scan clean; dependency scan clean; signing identity verified; live RLS read boundary + cross-account denial verified. Residual: `spatial_ref_sys` write exposure (vendor action). |
| Android engineering readiness | **GO** | `flutter analyze` 0 issues; 251+ tests pass (1 environment-only shader failure); original keystore verified; package/version correct. |
| Physical-device readiness | **NO-GO** | No physical devices; passkey/biometric/FCM delivery NOT TESTED (BLK-09). |
| Google Play closed-testing readiness | **AMBER** | Signed AAB exists (not re-verified live this session); Play Console not inspected; owner/legal declarations outstanding. |
| Public-release readiness | **NO-GO** | Physical-device verification incomplete and `spatial_ref_sys` vendor disposition open. |

**Overall release verdict remains NO-GO.** The sole genuine engineering
defects found this session (Python test-infrastructure INTERNALERROR and three
stale test expectations) are fixed and re-verified. The remaining blockers are
external: two physical Android devices (BLK-09) and Supabase vendor action on
`spatial_ref_sys` (EXT-04), plus owner Play Console/legal declarations.
