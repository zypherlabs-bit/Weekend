# Weekend — Integration Test Report (Phase D)

**Date:** 2026-12-13 · **Backend:** configured Supabase project (`ocypgybqfushqfzisnvs`)
via owner-provided `.env` + synthetic probe accounts A (`weekend.probe.agent@…`) and
B (`weekend.probe.candidate@…`). **Harness:** `test/integration/staging_harness.dart`.

> Scope honesty: the harness docs require a *separate staging* project and disposable
> A/B/C/D accounts. This session had only the two pre-existing synthetic probe accounts
> on the configured project (created by `tool/create_probe_account.py` for live probing).
> No production user data was touched; all mutations were between synthetic probes or
> seed/demo rows. C/D provisioning was **BLOCKED**: the Management API token in `.env`
> returns `401 Invalid access token` and no `%TEMP%\sbp_token.txt` exists, and
> self-signup cannot confirm addresses (`mailer_autoconfirm=false`). Suites needing
> C/D therefore fail at sign-in and are classified BLOCKED below — not passed, not hidden.

## 0. Pre-existing harness defects found and fixed (test-only changes)

| ID | Finding | Fix |
|----|---------|-----|
| F-019 | Every staging suite crashed on host `flutter test` with `MissingPluginException` (shared_preferences) inside `Supabase.initialize` — suites had never been executable as written | `SharedPreferences.setMockInitialValues({})` in `initStagingBackend` (`staging_harness.dart`) |
| F-020 | AUTH-01 used `@example.invalid` (GoTrue: `email_address_invalid`); changed to `@example.com` — still rejected (GoTrue MX validation, see AUTH-01) | Test domain corrected; execution still BLOCKED (owner mailer/domain) |
| — | MSG/LIKES setUpAll used `StagingRuntime.id('B')` before B had ever signed in (`Bad state: Staging B has not signed in yet`) | SetUp now learns B's id first (sign-in → sign-out) in both files |
| — | MSG-01 assumed A could send the opening message; server initiation rule rejects it (`P0001 Waiting for their opening message`) | Test now follows the contract: designated opener B sends first, A replies; both directions asserted |
| — | MSG-03 asserted `stream.first` contains a later insert (relied on old nested-listen latency) | Now awaits `firstWhere(contains marker)` (correct Realtime semantics) |

## 1. Results by suite

Run commands (defines from `.env`; C/D dummy values where noted):
`flutter test test/integration/<file> --dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=… --dart-define=WK_A_* --dart-define=WK_B_* --dart-define=WK_C_* --dart-define=WK_D_*`

### Authentication (`staging_auth_integration_test.dart`) — 5 PASS, 1 BLOCKED
| ID | Result | Evidence |
|----|--------|----------|
| AUTH-01 signup accepted | **BLOCKED** | `email_address_invalid` for example.com (GoTrue MX check). Needs owner test domain with MX + mailer config. Earlier attempts also hit signup rate-limit (429). |
| AUTH-02 correct credentials → real uid | PASS | `[STAGING-EVIDENCE] AUTH-02 staging A signed in, uid present` |
| AUTH-03 wrong password rejected | PASS | GoTrue rejects bad password |
| AUTH-04 session restore uid stable | PASS | uid `636658c5-…` |
| AUTH-05 sign-out clears session | PASS | session null after sign-out |
| AUTH-06 MFA factors endpoint honest | PASS | `verified=0` (no factor enrolled; endpoint answers) |

### Discovery (`staging_discovery_integration_test.dart`) — 4 PASS
DISCOVERY-01 nearby RPC privacy-safe rows (11 rows, no raw coords) · 02 hard age filter
server-side · 03 impossible filter → honest empty · 04 distinct offset pages. All PASS.

### Profile (`staging_profile_integration_test.dart`) — 3 PASS, 1 FAIL (backend)
| ID | Result | Evidence |
|----|--------|----------|
| PROFILE-01 own profile readable | PASS | row read by uid |
| PROFILE-02 bio/city/intent persist | PASS | marker bio `staging-bio-…` persisted + re-read (also visible on-device) |
| PROFILE-03 raw coords not selectable | **FAIL — SEC-01** | `select latitude,longitude` returned `12.9716, 77.5946`. Independent REST probe confirmed **cross-account**: A reads B's coords and B reads A's (HTTP 200 + values); anon correctly denied (401). Migration 006 intended to revoke this — live project has drifted. App code does not select these columns (grep: only writes/RPC params), so a revoke migration is app-compatible. **Owner action: apply column-grant revocation migration; do not ship until verified.** |
| PROFILE-04 public columns under grants | PASS | B public cols readable as A |

### Likes & matches (`staging_likes_matches_integration_test.dart`) — 4 PASS, 1 FAIL (test state)
| ID | Result | Evidence |
|----|--------|----------|
| LIKES-01 A→B recorded | PASS | `LikeOutcome.matched` (pair pre-matched from earlier runs) |
| LIKES-02 B sees incoming like | FAIL (test design) | Like already consumed into a match by prior runs, so it no longer appears in received-likes. Suite is not re-runnable against persistent state without resetting the pair. App behavior correct. |
| LIKES-03 mutual like → match both sides | PASS | `matchId=c38fabf4-… visible to both`, conversationId non-empty |
| LIKES-04 duplicate like absorbed | PASS | exactly one match row for pair |
| LIKES-05 unmatch removes for both | PASS | `unmatchMatch=true`, absent for A and B afterwards |

### Messaging & Realtime (`staging_messaging_realtime_integration_test.dart`) — 3 PASS, 1 BLOCKED
| ID | Result | Evidence |
|----|--------|----------|
| MSG-01 opener + reply persist both ways | PASS | B→A marker received by A via new paginated `loadMessages`; A→B reply received by B |
| MSG-02 chronological ordering | PASS | 3 messages, non-decreasing server timestamps |
| MSG-03 Realtime delivery | PASS | live insert delivered through rewritten bounded `subscribeToMessages` (initial page + channel merge) |
| MSG-04 non-participant reads nothing | **BLOCKED** | C account does not exist (`invalid_credentials` on dummy C). RLS denial itself unproven this sprint — owner must provision C. |

Chat pagination verification beyond MSG: `test/chat_pagination_test.dart` (10 tests: merge
dedupe/order, cursor oldest, row mapping, seam prepend, arrivals-during-pagination) +
device rendering of the Load-older bar (`11_conversation.png`). Live >50-message scroll
was NOT exercised (probe conversation had <50 messages).

### Safety / RLS-negative / Account deletion — BLOCKED (6 FAIL at sign-in, 0 executed)
SAFETY-01..04, RLS-A-to-B, RLS-B-to-A and the deletion suite's setUp all fail because
accounts C/D do not exist and cannot be provisioned this session (Management token 401,
see header). Partial safety coverage was obtained on-device instead (Journey F):
block/unblock cycle verified live incl. backend dissolution semantics; report verified
**failing server-side for every normal user** (F-022 below). Deletion dialog verified
view-and-cancel only; the deletion RPC/Edge workflow was NOT executed.

## 2. New backend findings (inherited, not frontend-caused)

### F-022 — `submit_report` RPC always rejects reports on active users (P0 safety)
`supabase/migrations/026_dating_platform_completion.sql:1179-1184` requires the reported
user to exist in `auth_user_state`, but that view (`022_advanced_search.sql:121-124`)
contains **only deleted/banned** users. Every other call site uses the view correctly
(`exists(... deleted_at is not null)` → unavailable). Live proof: reports A→B and A→hz
both fail `400 P0001 Profile unavailable`; on-device report shows the honest error
snackbar and writes nothing. **Reporting is 100% broken for normal accounts.**
Recommended owner migration (not applied by this sprint):
```sql
if not exists (select 1 from public.profiles p where p.id = p_reported_id)
   or exists (select 1 from public.auth_user_state s where s.user_id = p_reported_id) then
  raise exception 'Profile unavailable';
end if;
```

### SEC-01 — Raw latitude/longitude readable cross-account (P0 privacy)
See PROFILE-03 above. Migration 006 (`grant select (... no lat/lng ...)`) did not take
effect on the live project (table-level SELECT presumably still granted). Recommended:
`revoke select on profiles from authenticated` + column grants excluding lat/lng, then
re-run PROFILE-03. Note in-app copy ("Your exact coordinates are never shared",
Permissions/Location screens) is currently false at the API level.

## 3. What the 36 skipped tests now are

Default `flutter test` (no defines) still reports 36 skipped — by design (harness
registers NOT_EXECUTED skips). With defines this sprint executed 25 of 36:
18 PASS · 2 FAIL (PROFILE-03 backend privacy; LIKES-02 test-state) · 1 BLOCKED-by-config
(AUTH-01) · MSG-04 + SAFETY×4 + RLS×2 + deletion-setUp BLOCKED (missing C/D).
Remaining unexecuted: none silently — every skipped/blocked case is enumerated above.

---

# Phase J update (2026-12-13) — backend remediation verification

## What was executed this phase

| Check | Kind | Result | Evidence |
|---|---|---|---|
| SEC-01 cross-account coordinate read (A→B) | Live REST, read-only | **FAIL (still exposed)** | `tool/phase_j/probe_sec01.ps1`: HTTP 200, coordinates returned; public-column control HTTP 200 |
| F-022 active-target report eligibility | Live REST, no write possible (invalid category) | **FAIL (still inverted)** | `tool/phase_j/probe_f022.ps1`: HTTP 400 `Profile unavailable` |
| SEC-01 remediation SQL | Local PostgreSQL 17 harness, roles + RLS + grants | **PASS** | `supabase/test/phase_j/phase_j_harness.sql`, transcript `reports/phase-j/sql_harness_evidence.txt` |
| F-022 remediation SQL (active/deleted/banned/unknown/self/null/invalid category/duplicate/unauth/rate limit/RLS read) | Local PostgreSQL 17 harness | **PASS** | same transcript |
| Guest entry regression | Flutter widget test | **PASS** | `test/onboarding_guest_entry_test.dart` |
| Flutter regression | Host | **PASS** | `flutter analyze` clean; 543 passed / 36 skipped / 0 failed |
| Admin regression | Host | **PASS** | typecheck clean; 9/9 vitest; `next build` succeeds |
| Android release artifact | Build | **PASS** | rebuilt this phase (see certification report) |
| Device smoke (launch + onboarding render) | Emulator `sdk_gphone64_x86_64` (Android, emulator) | **PASS (smoke only)** | `adb` install/launch, UI hierarchy `reports/phase-j/device_smoke_window.xml` |
| Full physical-device journeys | Real hardware | **NOT_TESTED** | no physical device attached; emulator only |
| C/D staging suites (MSG-04, SAFETY×4, RLS×2, deletion) | Live staging | **BLOCKED** | no staging project, no C/D accounts, Management token 401 |
| AUTH-01 signup | Live staging | **BLOCKED** | valid test mail domain / mailer configuration missing |
| PROFILE-03 post-fix | Live staging | **BLOCKED** | migration 039 not deployable (owner credential/approval) |
| SAFETY-02 post-fix | Live staging | **BLOCKED** | migration 040 not deployable (owner credential/approval) |
| LIKES-02 | Live staging | **BLOCKED (test fix ready)** | pair-reset added to setUpAll; not executable without staging |

## Why the remaining items are BLOCKED (not silently skipped)

- Management API tokens available in this environment both return `401`.
- The stored pooler database password is rejected (`password authentication failed`).
- No staging Supabase project exists; C and D accounts cannot be provisioned.
- Applying 039/040 to the configured project is a production schema change and
  requires explicit owner approval, which this session does not have.

## Classification summary

- **PASS:** local SQL remediation evidence, Flutter/admin regression, guest entry
  regression, emulator launch smoke.
- **FAIL:** live SEC-01 and live F-022 (both expected until migrations are deployed).
- **BLOCKED:** staging integration, account deletion, physical-device journeys,
  post-fix live verification.
- **NOT_TESTED:** real-hardware performance and platform interactions.

No test is counted as passed because it compiled or because a local harness
reproduced its logic. Live PASS remains contingent on deploying 039/040 to a
staging backend and re-running the named suites.

## Phase K update (2026-12-13)

- Flutter: `flutter analyze` clean; full suite **543 passed / 36 skipped / 0 failed**.
- Admin: typecheck PASS, 9/9 unit tests PASS, production build PASS.
- Local SQL harness: Phase J re-run plus Phase K addendum (both directions,
  `SELECT *`, WHERE/ORDER BY, anon, cross-account writes, non-granted column,
  SECURITY DEFINER RPC, reverse report, duplicate-across-category, rate-limit
  isolation, rejected-target no-write) — all PASS.
- Android: release APK/AAB verified (2.10.0+24, `com.zypherlabs.weekend`,
  signed); installed and launched on the emulator.
- **BLOCKED:** staging integration (PROFILE-03, SAFETY-02, MSG-04, full RLS,
  AUTH-01, account deletion) and physical-device journeys. No staging project,
  no C/D accounts, no valid Supabase credential, no physical device.
- `dart format --output=none --set-exit-if-changed lib test` reports 50 files
  that would be reformatted (pre-existing; no file was modified).
