# Weekend — External Blocker Closure & Physical Device Certification (2026-12-31)

**Execution date:** 2026-12-31
**Branch:** `remediation/backend-verification-account-deletion`
**HEAD:** `291039d7b9104090390964f4c4cb84935903eac6`
**Version:** 2.10.1 + 25 (`com.zypherlabs.weekend`)

This session closes the external blockers and prepares physical-device
certification without undoing the 2026-12-31 engineering certification. No
commit, push, merge, deploy, keystore regeneration, or Play upload was
performed.

---

## 1. Certified work preserved

- `tests/python/conftest.py`, `test_helper_integrity.py`,
  `test_android_playstore.py`, `test_navigation.py` — all prior fixes intact
  (verified via `git status`; only these four test files plus the docs remain
  modified/added relative to HEAD).
- Signing keystore re-verified: `keytool` SHA-256 `15B2F91A…C2594` unchanged.
- No keystore regeneration, no `git reset`, no RLS weakening, no user-data
  modification.

---

## 2. Physical-device certification

### 2.1 Device detection (BLK-09 materially improved)

`flutter devices` and `adb devices` — which failed in the prior session under
concurrent-process contention — succeed in isolation:

| Item | Result |
|---|---|
| `flutter devices` | PASS — Windows, Chrome, Edge, plus **one physical Android device** |
| Physical device | **Infinix X6525**, Android 13 (API 33), model `Infinix_X6525` |
| Connection | wireless ADB (`adb-11015313C9060533-SDM7FH._adb-tls-connect._tcp`) |
| `adb devices -l` | `device` (authorized, online) |

### 2.2 Release artifact verification

| Item | Result | Evidence |
|---|---|---|
| Release APK signing cert | PASS | `apksigner verify --print-certs` → SHA-256 `15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594` (v2 scheme, 1 signer) |
| Release APK checksum | PASS | `0504da62…f7fed5` matches `play_store_submission/SHA256SUMS.txt` |
| Release AAB checksum | PASS | `c35dcfc1…fcdb31` matches `SHA256SUMS.txt` |
| APK installation | PASS | `adb install -r` → `Success` |
| App launch | PASS | `MainActivity` running, PID 3923, package `com.zypherlabs.weekend` |

### 2.3 Two-device cross-account tests — NOT TESTED

The task requires **two** physical devices for cross-account flows (mutual
match, real-time messaging, image messaging). Only **one** device (Infinix
X6525) is connected. Those flows are **NOT TESTED**, not simulated.

### 2.4 Single-device tests — prepared, NOT executed

The following single-device flows require live sign-in against the production
backend and two synthetic accounts; they were not executed here to avoid
uncontrolled production account creation/deletion. They are prepared for owner
execution:

- Registration / login / logout with synthetic accounts
- Passkey registration and authentication (Credential Manager)
- Biometric app-lock
- TOTP enrollment and verification
- Password reset
- Recovery-code generation + single-use validation
- Trusted-device registration and revocation
- Profile creation/editing, photo upload
- Location permission, nearby discovery
- Push notification foreground / background / terminated-state handling
- Account deletion

**Exact test instructions** are in
`play_store_submission/CLOSED_TESTING_INSTRUCTIONS.md` and
`play_store_submission/APP_ACCESS_INSTRUCTIONS.md`. Synthetic accounts in
gitignored `.env` (`PROBE_EMAIL`, `PROBE_B_EMAIL`, `DEL_EMAIL`) are the only
accounts to use; never a real customer account.

---

## 3. Supabase `spatial_ref_sys` — technical investigation

Safe, read-only investigation of the vendor-owned PostGIS table. No ownership
change, no drop/recreate, no record modification, no RLS weakening.

### 3.1 Effective privileges (live probe, `ocypgybqfushqfzisnvs`)

| Role | SELECT | UPDATE | Evidence |
|---|---|---|---|
| `anon` | granted | granted | `GET …/spatial_ref_sys` → 200; `PATCH …?srid=eq.99999999` → 204 (no-op) |
| `authenticated` | granted | granted | same → 200 / 204 |

### 3.2 Ownership and extension state (from migration evidence)

- **Owner:** `supabase_admin` (PostGIS extension installed in `public` with
  `extrelocatable=false`).
- **Customer `postgres` role:** not owner, not a member of `supabase_admin`, not
  superuser.
- **`ALTER TABLE … ENABLE ROW LEVEL SECURITY`** → refused `42501 must be owner`.
- **`REVOKE … FROM anon, authenticated, public`** (migrations 038/044) → silent
  no-op (grants issued by `supabase_admin`).
- **Held migration 029** (`ENABLE ROW LEVEL SECURITY`, no policies) is not
  applied and must not be applied as written (would also risk PostGIS reads for
  `SECURITY DEFINER` functions owned by `postgres`).

### 3.3 Supported remediation

Only the three vendor-supported paths in
`docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md` are valid: (1) temporary
`supabase_admin` membership to apply migration 029; (2) vendor-applied RLS
enablement; or (3) written vendor confirmation of the supported security
boundary plus formal owner acceptance of the residual.

### 3.4 Vendor response

**Not received in this session.** No vendor-applied fix exists to retest. The
read/write exposure for `spatial_ref_sys` (EPSG metadata only, zero user data)
remains **BLOCKED on EXT-04**. No supported fix was fabricated.

---

## 4. Local test infrastructure restoration

### 4.1 Root-cause separation

| Failure | Root cause | Resolution |
|---|---|---|
| PostgreSQL backend crash `0xC0000142` | **Persistent environment defect** (DLL init failure in backend processes; log hints "antivirus, backup, or similar software"). Reproduced with a **fresh cluster** in a separate directory (`C:\Users\Admin\AppData\Local\Temp\kilo\pgdata`), so it is not a stale-data-dir or missing-PostGIS issue. | Not fixable without disabling security software (forbidden). BLK-03 remains BLOCKED. |
| `next build` filesystem read errors | **Transient contention** (a background `flutter test` was running). | RESOLVED — `npm run build` succeeds in isolation (full route map generated). |
| `flutter devices` access errors | **Transient contention** | RESOLVED — succeeds in isolation and detects the physical device. |

### 4.2 Infrastructure state

- **PostGIS 3.7.0** IS available in the disposable toolchain
  (`C:\Users\Admin\AppData\Local\Temp\opencode\pgsql17\share\extension\postgis.control`)
  — the system `C:\Program Files\PostgreSQL\17` install has **no** PostGIS.
- `initdb`/`pg_ctl`/`psql` (17.11) and `postgrest.exe` are present in the
  disposable toolchain.
- The previous `C:\Program Files\PostgreSQL\17\data` directory was **not
  touched** (preserved per instructions).

### 4.3 Rerun results (this session)

| Suite | Result |
|---|---|
| `flutter analyze` | PASS — 0 issues |
| Python `pytest` (full) | **327 passed, 26 skipped, 2 failed** (the 2 failures are environment/authorization: cleaned build path + unpublished GitHub release) |
| Deno crypto tests | PASS — 7 passed, 0 failed |
| Admin `npm run typecheck` | PASS |
| Admin `npm run build` | **PASS** (was environment-failed in prior session) |
| OSV-scanner (`pubspec.lock`, `admin/package-lock.json`) | 0 issues |
| `npm audit` | 0 vulnerabilities |
| Disposable PostGIS migration replay | **NOT TESTED** — blocked on `0xC0000142` |
| Full `flutter test` | PARTIAL — 251 passed, 1 environment-only failure (`ink_sparkle.frag` shader + broken `E:\` path) |

---

## 5. Final certification decisions (updated)

| Decision | Verdict | Change from prior |
|---|---|---|
| Backend readiness | **AMBER** | unchanged — `spatial_ref_sys` residual (EXT-04) |
| Security readiness | **AMBER** | unchanged — vendor residual; signing/secret/dependency clean |
| Android engineering readiness | **GO** | unchanged |
| Physical-device readiness | **AMBER** (was NO-GO) | one physical device detected; release APK installed + launched; two-device flows still NOT TESTED |
| Google Play closed-testing readiness | **AMBER** | release AAB/APK verified; owner/legal declarations outstanding (see checklist) |
| Public-release readiness | **NO-GO** | unchanged — two-device testing and `spatial_ref_sys` vendor disposition outstanding |

**Overall release verdict: NO-GO.** Engineering is GO/AMBER; the remaining
blockers are external: a **second physical device** (BLK-09), **Supabase vendor
action** on `spatial_ref_sys` (EXT-04), a host whose **antivirus/DEP blocks
PostgreSQL backend processes** (BLK-03), and **owner Play Console/legal
declarations**.

---

## 6. Files added/changed this session

- `docs/FINAL_RELEASE/PLAY_CONSOLE_READINESS_CHECKLIST_2026-12-31.md` (new)
- `docs/FINAL_RELEASE/EXTERNAL_BLOCKER_CLOSURE_2026-12-31.md` (this file, new)

No Dart application code, SQL migration, Edge Function, or build configuration
was modified. Prior certified test fixes remain intact. All uncommitted owner
work was preserved.
