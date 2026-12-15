# Phase K Final Report

**Project:** Weekend Dating Application
**Date:** 2026-12-13
**Release candidate:** v2.10.0+24 (`com.zypherlabs.weekend`)
**Branch:** `fix/phase-k-final-production-readiness` (stacked on the preserved frontend work)
**Verdict:** **NO-GO — BLOCKED**

---

## A. Executive summary

### Completed in Phase K

- Re-verified the whole Phase J baseline independently.
- **Reproduced both live defects again** on 2026-12-13:
  - SEC-01: account A read account B's raw profile coordinates (HTTP 200).
  - F-022: `submit_report` against an active target returned `Profile unavailable`.
- Confirmed Supabase access is still unavailable: both stored Management API
  tokens return HTTP 401; the direct database host does not resolve.
- **Replayed the complete real migration chain** (001–038) on a disposable
  PostgreSQL 17.11 + PostGIS database with a Supabase-compatible bootstrap, then
  applied 039–042 and ran the whole assertion matrix against it
  (`supabase/test/local/run_local_real_schema.ps1`, 195 checks):
  - pre-fix REST probes reproduce SEC-01 and F-022;
  - post-fix REST probes show coordinates denied (403), public columns readable,
    and an active report accepted;
  - a two-identity RLS matrix covers profiles, likes, passes, matches,
    conversations, messages, photos, plans, settings, notifications, device
    tokens and interests (68 checks);
  - discovery excludes blocked, deleted, inactive and banned accounts and
    restores an account when its ban elapses;
  - block/unmatch unwind matches, conversations, messages, likes and passes;
  - account deletion removes the SQL-owned rows and the `auth.users` cascade
    removes the rest.
- **Found two further real-schema defects** and fixed them as forward
  migrations:
  - **041:** `auth_user_state` kept expired temporary bans forever, so an
    expired-ban account could never be reported or discovered again.
  - **042:** `get_nearby_profiles` never consulted account state, so an active
    banned account stayed in the nearby deck; `record_like` accepted banned
    targets.
- Proved 039–042 are idempotent (applied twice).
- Recorded SHA-256 checksums for 039–042.
- Regression gates: `flutter analyze` clean; **543 passed / 36 skipped /
  0 failed**; admin typecheck, 9/9 tests and production build pass.

### Deployment status

**Not deployed.** No staging project exists; migrations 039–042 are applied to
no live environment. No production approval was requested because staging has
not passed.

### Security status

SEC-01 and F-022 remain **open in the live project**. The fixes are locally
proven against the real schema but not deployed or live-verified. 041/042 are
not covered by the existing production approval.

### Release decision

**NO-GO.** The GO gates (live SEC-01/F-022 verification, staging integration,
account deletion through the Edge Function, critical RLS on staging,
physical-device disposition) are not met.

---

## B. Migration evidence

| Item | 039 | 040 | 041 | 042 |
|---|---|---|---|---|
| File | `039_profile_coordinate_column_grants.sql` | `040_submit_report_target_eligibility.sql` | `041_auth_user_state_active_bans_only.sql` | `042_discovery_ban_exclusion.sql` |
| SHA-256 | `1b5e4876…e9a238` | `b0252c45…f448cb` | `476eca41…a5d5ae` | `44a1be3c…de1636` |
| Real-schema replay | PASS | PASS | PASS | PASS |
| Idempotent re-apply | PASS | PASS | PASS | PASS |
| Staging result | **BLOCKED** (no staging project) | **BLOCKED** | **BLOCKED** | **BLOCKED** |
| Production result | **NOT EXECUTED** (no approval, no access) | **NOT EXECUTED** | **NOT EXECUTED** (no approval) | **NOT EXECUTED** (no approval) |

Full checksums and review: `reports/phase_k/MIGRATION_REVIEW.md`.

---

## C. Security verification

- **SEC-01:** live FAIL reproduced; local PASS after 039, both over PostgREST and
  in SQL. Raw coordinates are denied to unrelated users; `SELECT *`,
  `WHERE latitude` and `ORDER BY longitude` are denied; public columns, owner
  update and discovery RPCs keep working.
- **F-022:** live FAIL reproduced; local PASS after 040. Valid active targets are
  accepted; invalid targets rejected; duplicates absorbed; per-reporter rate
  limit and report privacy enforced.
- **041:** expired temporary bans no longer exclude an account; active bans and
  deleted accounts are still excluded.
- **042:** banned accounts are absent from nearby discovery and search, cannot
  be liked, and return when the ban expires. Deleted accounts stay out.
- **RLS:** local real-schema matrix PASS (68 checks) for owner, cross-account
  and anon access. Live/staging re-verification **BLOCKED**.
- **Safety:** blocking, unmatching and visibility proven locally on the real
  schema. Live re-verification **BLOCKED**.
- **Account deletion:** the SQL RPC and the `auth.users` cascade are proven
  locally; the Edge Function + GoTrue Admin API HTTP path is **BLOCKED**
  without a disposable staging account.
- **Authentication (AUTH-01):** **BLOCKED** (no staging Auth, no email domain).

Residual local observation (not a new exposure): `authenticated` still holds
Supabase's default table-level UPDATE on `profiles`. RLS confines it to the
owner's row and the trigger protects `verification_status`, `trust_score` and
`profile_completion`, but other own-row columns (`is_active`, `deleted_at`, …)
remain writable by their owner. Recorded in the suite rather than claimed fixed.

---

## D. Testing

| Area | Result |
|---|---|
| Flutter analyze | PASS (clean) |
| Flutter tests | PASS — 543 passed, 36 skipped, 0 failed |
| Dart format check | 50 files would be reformatted (pre-existing; nothing modified) |
| Admin | PASS — typecheck, 9/9 tests, production build |
| Local real-schema suite (PostgreSQL 17.11 + PostGIS + PostgREST) | PASS — 195/195 checks |
| Android release build | PASS — `flutter build apk --release` produced a 103.9 MB signed APK (Gradle 554 s) |
| Physical Android device | **NOT TESTED** — no device attached |
| Backend staging integration | **BLOCKED** |
| Live post-deploy verification | **NOT EXECUTED** |
| Edge Function account deletion over HTTP | **BLOCKED** |

---

## E. Outstanding risks

| Issue | Severity | Owner action | Impact | Completion evidence |
|---|---|---|---|---|
| Raw coordinates readable cross-account (SEC-01) | **Critical** | Rotate Supabase token; approve staging then production deploy | Privacy/location exposure | Live probe shows coordinates denied after 039 |
| Reporting rejects every active target (F-022) | **High** | Same | Safety reports cannot be filed | Live probe accepts a valid report after 040 |
| No valid Supabase credential | Blocker | Rotate token / reset DB password, store locally | No staging, deployment or backup verification | Authenticated `supabase projects list` succeeds |
| No staging project / C-D accounts | Blocker | Provision and approve paid resource | Integration, RLS, deletion tests cannot run | Staging suites PASS |
| No email domain (AUTH-01) | High | Provide domain/SMTP | Email auth untested | Registration → verify → login PASS |
| No physical Android device | Medium | Connect hardware | Physical journeys unverified | Signed checklist with screenshots |
| 039/040 not deployed to production | **Critical** | Explicit production approval + credentials | Both defects remain live | Post-deploy probes recorded |
| 041/042 not approved for production | Medium | Separate approval after review | Expired-ban exclusion and banned-user discovery leak remain live | Post-deploy probes recorded |
| Table-level UPDATE on profiles | Low | Consider a future least-privilege migration | Owner can write own non-granted columns | New migration + harness |
| 50 files not `dart format`-clean | Low | Run `dart format` deliberately | Style only | Format check exits 0 |

No secret, token or password appears in this report or the evidence package.

---

## F. Final decision

```text
NO-GO — BLOCKED
```

The release is not production-ready. The two live security defects are still
present, staging has never run, account deletion over the Edge Function and
physical-device checks are unverified, and no valid deployment credential
exists. Work can resume immediately once the owner provides a rotated Supabase
access token and approves the staging project; migrations 039–042 are reviewed,
checksummed and proven against the real schema locally.
