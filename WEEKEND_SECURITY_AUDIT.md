# Weekend — Security Audit (Phase D)

**Date:** 2026-12-13 · Scope: Flutter client, Android native layer, Supabase contracts
as exercised from the client, admin app surface. Backend files were **not** modified
this sprint (`git status -- supabase/` empty throughout). Findings are labelled
**inherited** (pre-existing in baseline) or **new** (introduced/found this sprint).

## Critical (release blockers)

### SEC-01 (inherited, backend) — Raw coordinates readable cross-account — **FAIL**
`profiles.latitude/longitude` are SELECT-able by any authenticated user for any user.
Evidence: PROFILE-03 FAIL + independent REST probe (A→B and B→A both HTTP 200 with
values; anon correctly 401). Migration 006 intended column-level revocation but the
live project retained a table-level grant. Impact: precise location disclosure for
every user to every other user — directly contradicting in-app copy ("Your exact
coordinates are never shared", Permissions/Location screens). Remediation (owner):
revoke table SELECT, grant column SELECT excluding lat/lng, re-run PROFILE-03.
App impact: none found (app never selects these columns; grep-verified).

### F-022 (inherited, backend) — Reporting non-functional for all active users — **FAIL**
`submit_report` (migration 026) requires the target to exist in `auth_user_state`,
a view containing **only deleted/banned** users (022). All other call sites use the
view correctly; this one is inverted. Proven live via REST (A→B, A→hz →
`400 P0001 Profile unavailable`) and on-device (honest error snackbar, no write).
Safety-critical: harassment/scam reporting silently does nothing server-side while
the UI now (correctly) refuses to claim success. Remediation (owner): one-condition
migration fix specified in WEEKEND_INTEGRATION_TEST_REPORT.md §2; re-run SAFETY-02.

## High

### F-024 (inherited config + frontend) — Guest mode dead + silent — **FAIL**
Live project: anonymous sign-ins disabled (`422 anonymous_provider_disabled`, REST
proven). "Explore as Guest" appeared broken (no feedback). Frontend now surfaces the
provider error via snackbar (needs visual re-verification post-rebuild); product
decision required: enable anonymous auth in Supabase dashboard **or** remove the
guest entry point. Until then Journey A guest leg is BLOCKED.

## Medium

### F-019/F-020 + harness fixes (new, test-only) — **FIXED**
Staging harness could never execute on host (MissingPluginException); fixed with
mock storage. No production code involved; assertions unchanged.

## Verified sound (no findings)

- **Secrets:** no `service_role`, JWTs, `sk-` keys, or literal API keys anywhere in
  `lib/` (grep). Supabase URL/anon key via `String.fromEnvironment` only
  (`lib/config/supabase_config.dart`). No DeepSeek key/code in Flutter (grep empty).
- **RLS:** untouched this sprint; anon denied on profiles coords (401); MSG-04-style
  non-participant isolation designed-in (execution BLOCKED on missing account C —
  not counted as pass). Discovery RPCs return privacy-safe rows (DISCOVERY-01).
- **FLAG_SECURE:** release builds keep full capture protection
  (`MainActivity` debuggable gate; release APK verified non-debuggable via aapt2).
  Debug exemption is build-type-scoped and cannot ship in release (aapt2-verified).
- **Impeller debug override:** `src/debug/AndroidManifest.xml` only; release APK
  keeps platform-default Impeller (manifest source-set scoping).
- **Input/upload:** photo picker is the system Photo Picker (no broad storage
  permission); upload completed to Storage via existing repository paths (Journey D).
  File validation server-side unchanged (not weakened).
- **Session handling:** logout clears session (AUTH-05 PASS); wrong-password and
  sign-out paths honest. Account deletion requires password re-confirmation
  (dialog verified); execution BLOCKED (no disposable account) — NOT counted pass.
- **Sensitive logging:** no tokens/passwords printed by this sprint's tooling
  (login verification compared in-process, lengths/indexes only). Pre-existing
  `debugPrint` in repositories does not log credentials (spot-checked).
- **Admin:** typecheck clean, 9/9 unit tests, production build succeeds; no
  service-role key in client bundle areas inspected (`.env.local` is server-side,
  not audited line-by-line — NOT_TESTED for admin authz deep review).

## Inherited vs new summary

| ID | Origin | Severity | Status |
|----|--------|----------|--------|
| SEC-01 raw coords | inherited (backend drift) | Critical | OPEN — owner migration |
| F-022 submit_report inverted | inherited (backend) | Critical (safety feature dead) | OPEN — owner migration |
| F-024 guest disabled + silent | inherited config + frontend | High | Frontend FIXED; backend decision OPEN |
| F-019 harness plugin crash | inherited (test infra) | Medium | FIXED |
| F-023 forgot-password unreachable | inherited (router) | High (auth recovery dead) | FIXED + device-verified |

**Verdict:** frontend security posture PASS for executed scope; **overall NO-GO**
while SEC-01 and F-022 remain open (both backend, both owner-actionable with
one-migration fixes specified).

---

# Phase J update (2026-12-13) — backend security remediation

Scope: `supabase/migrations/039_*`, `040_*`, local SQL harness under
`supabase/test/phase_j/`, read-only live probes under `tool/phase_j/`, and the
frontend guest-entry decision. No production schema was changed (no valid
owner credential exists in this environment; see §"Credential state").

## SEC-01 (raw cross-account coordinates) — root cause proven, fix written, live FAIL

**Definitive root cause (new):** migration
`023_hard_filters_and_photo_minimum.sql:70` contains

```sql
grant select, update (display_name, ... ) on public.profiles to authenticated;
```

A PostgreSQL column list binds only to the privilege immediately before it.
That statement therefore granted **table-level SELECT** (all columns, including
`latitude`/`longitude`) plus column-scoped UPDATE. It silently re-opened the
exposure that migration 006 had closed. The RLS policy
(`profiles are visible to authenticated users`, `using (auth.uid() is not null)`)
then allows every authenticated user to read every profile row.

**Remediation:** `supabase/migrations/039_profile_coordinate_column_grants.sql`
- revokes table-level and per-column SELECT on `latitude`/`longitude` from
  `anon`, `authenticated` and `PUBLIC`;
- re-grants the same least-privilege column allow-list as migration 038,
  without coordinates;
- keeps column-scoped UPDATE on `latitude`/`longitude` (a user must still be
  able to write their own location; RLS restricts it to their own row);
- fails the migration if table-level SELECT or coordinate SELECT survives,
  if a required public column was over-revoked, or if any public view exposes
  a `latitude`/`longitude` column.

**Local SQL evidence** (`supabase/test/phase_j/phase_j_harness.sql`, real
PostgreSQL 17 roles/RLS/grants, two identities A and B; full transcript in
`reports/phase-j/sql_harness_evidence.txt`):
- BEFORE: `SEC-01 BEFORE: VULNERABLE - A read B coordinates (non-null lat=t, lon=t)`
- AFTER: `PASS - A cannot SELECT B latitude/longitude`
- AFTER: `PASS - public columns readable (id=…, name=Account B, city=Mumbai)`
- AFTER: own location update affected 1 row; cross-account update affected 0 rows
- AFTER: anon denied profiles access

**Live REST evidence** (`tool/phase_j/probe_sec01.ps1`, read-only, synthetic
probe accounts from the git-ignored `.env`):
`A reads B coordinates (cross-account): HTTP 200; coordinates-returned=True`
(control public-column read also HTTP 200). The live project is therefore
**still exposed** because migration 039 has not been deployed.

**Status: FAIL (live) / BLOCKED (deployment).** PASS requires 039 applied on a
live backend and the probe returning 401/403. Direct catalog introspection of
the live grants is BLOCKED (no working DB credential); the REST behaviour above
is the effective-grant evidence.

**Residual, accepted by design:** discovery returns a rounded distance
(0.1 km) and city/locality, which is the minimum needed for nearby search.
Repeated distance queries from moved positions remain a coarse trilateration
surface inherent to distance-based discovery; it is not exact-coordinate
disclosure and is not changed by 039.

**Alternate-path audit (static, all migrations):**
- Only one public view exists (`auth_user_state`, 022) and it exposes
  `user_id/deleted_at/banned_until` only.
- Every discovery/search/match RPC returns `distance_km` / a privacy-safe
  distance label; no function return type exposes `latitude`/`longitude`.
- `plans` and `favorite_places` carry venue coordinates for those features;
  their RLS is separate from profile location and they are not a path to a
  user's stored position.
- The Flutter client never selects profile coordinates (all
  `.from('profiles').select(...)` calls use explicit column lists) and the
  location write does not request a representation, so 039 is app-compatible.

## F-022 (submit_report rejects active targets) — root cause confirmed, fix written, live FAIL

**Root cause confirmed:** `026_dating_platform_completion.sql:1179-1184`
requires the target to exist in `public.auth_user_state`, which by design
(022) contains only deleted/banned users. The predicate is inverted.

**Remediation:** `supabase/migrations/040_submit_report_target_eligibility.sql`
requires a live profile row (`deleted_at is null`) and rejects membership in
the deleted/banned registry. Self-report rejection, category allow-list,
20/day rate limit, duplicate absorption and the authenticated-only grant are
unchanged. Blocked targets remain reportable (blocking is mutual visibility
control, not a reason to suppress a safety report); deactivated-but-not-deleted
targets remain reportable.

**Local SQL evidence** (same harness):
- BEFORE: `reproduced - active target rejected -> Profile unavailable`
- AFTER: active target accepted; duplicate stored 1 row; deleted, banned,
  unknown, self, null and invalid-category targets all rejected; inactive but
  live target accepted; unauthenticated rejected; rate limit enforced
  (`Too many reports submitted`); target B sees 0 of A's reports under RLS.

**Live REST evidence** (`tool/phase_j/probe_f022.ps1`, invalid category so no
row can be written in either state):
`HTTP 400; server message: Profile unavailable` — the live function still
rejects an active target before category validation.

**Status: FAIL (live) / BLOCKED (deployment).** PASS requires 040 applied on a
live backend and SAFETY-02 re-run.

## F-024 (guest entry) — frontend entry removed from default builds; backend BLOCKED

Anonymous sign-in remains disabled on the live project
(`anonymous_provider_disabled`) and cannot be enabled without owner access.
The onboarding guest button is now compiled out unless
`--dart-define=GUEST_MODE_ENABLED=true` is explicitly supplied
(`lib/config/feature_flags.dart`), so no non-functional entry point ships.
Regression test: `test/onboarding_guest_entry_test.dart` (default flag false;
`Explore as Guest` absent; Sign in / Next remain). Enabling guest mode still
requires an approved backend configuration change plus abuse protection and
anonymous-permission verification.

## LIKES-02 (test-state, not a product defect)

Confirmed a test-design issue: a match left over from a previous run consumes
the one-sided like, so it no longer appears in received-likes. `setUpAll` in
`test/integration/staging_likes_matches_integration_test.dart` now resets the
A/B pair (unmatch + pass withdrawal) before the suite. Execution against a
staging backend is BLOCKED (no C/D or staging project).

## Credential state (owner action required)

| Credential | Result | Exact action |
|---|---|---|
| `SUPABASE_ACCESS_TOKEN` in `.env` | Management API `401` | Issue a fresh owner token and update `.env` |
| `$AccessToken` in `supabase_setup.ps1` | Management API `401` | Same rotation |
| Pooler DB password | `password authentication failed for user "postgres.…"` | Rotate/reset the database password or provide a working connection string |
| Staging project + C/D accounts | absent | Provision per `docs/WEEKEND_STAGING_SETUP.md` |

No token, password or key is printed or committed by this phase.

## Phase J security verdict

**NO-GO.** The two critical backend findings have reviewed, self-verifying
migrations and reproducible local SQL evidence, but neither is deployed or
live-verified. No new critical exposure was found in the static alternate-path
audit; the guest dead-button issue is removed from default builds.

## Phase K security update (2026-12-13)

**NO-GO (unchanged).**

- SEC-01 and F-022 were reproduced live again on 2026-12-13; neither fix is
  deployed.
- Alternate-path audit: no RPC returns raw coordinates (static scan of all
  migrations plus live calls to `search_profiles` and `get_nearby_profiles` as
  a signed-in probe account: HTTP 200, no coordinate fields). The PostgREST
  OpenAPI description is not exposed to the anon key (HTTP 401).
- Client audit: no `.from('profiles')` call site selects coordinates; the only
  coordinate reference is the owner-scoped location UPDATE, which 039 preserves.
- Local harness: SEC-01 denied in both directions (`SELECT *`, WHERE, ORDER BY,
  anon, cross-account writes 0 rows); F-022 matrix all PASS.
- No credential, token or password is printed or committed. Evidence:
  `reports/phase_k/evidence/`.
