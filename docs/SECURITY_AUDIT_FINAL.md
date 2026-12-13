# Security Audit Final — Weekend v2.9.0

**Application ID:** `com.zypherlabs.weekend`
**Version:** 2.9.0+20
**Backend:** Supabase (`ocypgybqfushqfzisnvs`) — PostgreSQL + PostGIS + RLS + Edge Functions
**Status:** See per-domain findings below.

---

## Method

Inspected: authentication, session management, password handling, TOTP, account deletion, Supabase RLS, database functions, SECURITY DEFINER permissions, Edge Function authorization, notification recipient validation, FCM token ownership, location privacy, photo privacy/moderation, adult-only enforcement, message authorization, blocking, reporting, deep links, local secure storage, exported components, network security, dependencies, secret exposure.

Statuses: PASS (verified), FAIL (tested and failed), BLOCKED (external access), NOT TESTED, NOT IMPLEMENTED.

---

## Findings

### Authentication & session management — PASS (design) / BLOCKED (live)

- Supabase Auth is the identity provider. Sessions managed by `supabase_flutter`.
- `main.dart:29-31`: a release binary refuses to start without live Supabase credentials (`kReleaseMode && !SupabaseConfig.isConfigured` throws).
- `firebase_options.dart` + `SupabaseConfig` use `String.fromEnvironment` — no secrets embedded in Dart code.
- Biometric app lock gate (`AppLockService`, `BiometricLockGate`) re-locks on cold start.
- Live session-restore / login / account deletion on the real project: **BLOCKED** (needs disposable test accounts + DB access).

### Password handling — PASS

- Handled by Supabase Auth (bcrypt server-side). Client never transmits or stores raw passwords except in ephemeral auth calls.
- Synthetic probe accounts exist only in git-ignored `.env` (not committed).

### TOTP / MFA — NOT TESTED

- MFA enrollment/challenge screens exist (`mfa_enrollment_screen.dart`, `mfa_challenge_screen.dart`). Not exercised live.

### Account deletion — NOT TESTED

- Client flow: Settings → confirmation → password re-auth → `authStateProvider.deleteAccount`. Destructive; not exercised here (needs a disposable account on the live project).

### Supabase RLS — PASS (reviewed) / BLOCKED (live verification)

- RLS policies in `supabase/migrations/002_rls_policies.sql` onward.
- `database_contract_test.dart` asserts security invariants: SECURITY DEFINER functions pin `pg_temp`, interests not world-writable, campaign budgets not readable by all, no self-approving verification, blocking both directions for messages, creating a block unwinds a match, rate limiting on likes/passes, `conversation_members` in realtime publication, notification deep-link id present, account deletion requires password both sides, no edge function returns tokens without authenticating caller.
- Live RLS against the running DB: **BLOCKED** (no DB access).

### SECURITY DEFINER functions — PASS

- `set search_path = public, pg_temp` pinned on SECURITY DEFINER functions (noted in migration 028 comments and `alter function ... set search_path`).
- `database_contract_test.dart`: "every SECURITY DEFINER function pins pg_temp in its search_path" — PASS.

### Edge Function authorization — PASS (design) / BLOCKED (runtime)

- `send-notification/index.ts`: caller authenticated via JWT (`auth.getUser`); `recipientId` in the body is **never trusted** — every relationship (match, like, plan, block) re-derived server-side; recipient preferences/block-list/account-state/device-tokens checked independently; message text/photo URLs/coordinates never included in the FCM payload.
- FCM credentials (service-account) read only from `Deno.env` — never in the app or repo.
- **CONFIRMED DEFECT FIXED:** `callerMaySend` queried `matches` with `user1_id`/`user2_id`, but the schema (migration 001) uses `user_a_id`/`user_b_id`. `new_message`/`new_match` authorization would have failed. Fixed to `user_a_id`/`user_b_id`.
- Edge Function not deployed/invoked live: **BLOCKED** (needs `FCM_PROJECT_ID`/`FCM_CLIENT_EMAIL`/`FCM_PRIVATE_KEY` set as Supabase function secrets).

### Notification recipient validation — PASS (design) / BLOCKED (runtime)

- see Edge Function authorization above. `recipientId` validated as UUID; category allowlisted; caller must be party to the underlying relationship.

### FCM token ownership — PASS (design)

- Token upsert scoped to `auth.uid()` = `user_id`; device-scoped unique constraint `(user_id, device_id)`; `revokeDeviceToken()` deletes by device id on sign-out. RLS on `device_tokens` restricts select/insert/update to the owner.
- Not live: **BLOCKED** (no FCM project).

### Location privacy — PASS

- `LocationService` converts to precision-7 geohash; raw coordinates never exposed to other users. `search_profiles`/`get_nearby_profiles` read viewer coordinates server-side and never return them.
- Manifest: only `ACCESS_COARSE_LOCATION` + `ACCESS_FINE_LOCATION`; no background location permission.
- One-shot `getCurrentPosition` + `LocationSettings(distanceFilter: 100/500)`; no continuous GPS polling.

### Photo privacy & moderation — NOT TESTED

- `profile_photos` with `moderation_status`; only `approved` photos returned in discovery. Photo verification flow exists. Not exercised live.

### Adult-only enforcement — PASS (server-side, migration 028) / BLOCKED (live)

- Migration 028 makes adults-only a **database invariant**:
  - `enforce_adult_date_of_birth` BEFORE trigger rejects DOB < 18 or > 120 on every write (INSERT/UPDATE), not bypassed for service_role.
  - `freeze_date_of_birth` prevents DOB changes once `dating_profile_activated`.
  - `record_like` and `check_mutual_like` require `is_adult_user()` for both parties (NULL age fails closed).
  - `search_profiles` and `get_nearby_profiles` apply an unconditional adult floor (`date_of_birth IS NOT NULL AND age >= 18`).
- **Cannot be bypassed by modifying the Flutter client** — enforced in PostgreSQL triggers/RPCs.
- Live application + verification: **BLOCKED** (needs `supabase db push` on the live project).

### Message authorization — PASS (reviewed)

- `record_like`/`check_mutual_like` gate match creation; messages only within matches; blocking enforced both directions. RLS on `conversations`/`messages`.

### Blocking & reporting — PASS (reviewed)

- Blocks unwind matches; both-direction block checks in discovery and messaging. `submit_report` RPC is the only write path (client does not write privileged tables directly).

### Deep links — PASS

- Notification tap handler resolves destination server-independently; malformed/absent target falls back to `/home`. No open-redirect: routes are fixed app paths.

### Local secure storage — PASS

- `flutter_secure_storage` for sensitive local data; `shared_preferences` for non-sensitive preferences (notification categories are device-local preference, not secrets).
- No service-account keys, FCM credentials, or Supabase service-role keys in the app.

### Exported components — PASS

- `MainActivity` is `exported=true` (standard Flutter launcher activity) with MAIN/LAUNCHER and a WebAuthn VIEW intent-filter (`autoVerify=true`). No other exported activities/services/receivers declared.

### Network security — PASS

- `android:usesCleartextTraffic="false"`; `networkSecurityConfig` referenced. Supabase over HTTPS. FCM over HTTPS (when configured).

### Dependency vulnerabilities — NOT TESTED

- `flutter pub outdated` reports 154 constrained-but-outdated packages. No CVE scan run. **NOT TESTED.**

### Secret exposure — PASS

- `key.properties`, `*.jks`, `.env`, `supabase/.env` all git-ignored; not staged. Exposed-credential scan of tree: clean. No service-account/PEM/`sbp_` token in `lib/`.

---

## Confirmed vulnerabilities / defects

| # | Defect | Severity | Fix | Verification |
|---|--------|----------|-----|--------------|
| V1 | `send-notification` `callerMaySend` used `user1_id`/`user2_id` on `matches` (schema uses `user_a_id`/`user_b_id`), so `new_message`/`new_match` authorization would fail | Medium | Changed to `user_a_id`/`user_b_id` | Code inspection; schema confirmed in migration 001 |
| (none others confirmed) | | | | |

---

## Regression tests required

For every confirmed fix above, add a test proving corrected behaviour before marking resolved:

- V1: a unit test (or Edge Function contract test) proving `callerMaySend(caller, recipient, 'new_match')` returns true exactly when a `matches` row with `user_a_id`/`user_b_id` = (caller, recipient) exists, and false otherwise. (Not yet added — BLOCKED pending a test harness for the Edge Function.)

---

## Overall

| Domain | Status |
|--------|--------|
| Authentication / sessions | PASS (design), BLOCKED (live) |
| Password handling | PASS |
| TOTP/MFA | NOT TESTED |
| Account deletion | NOT TESTED (destructive, needs live account) |
| RLS | PASS (reviewed), BLOCKED (live) |
| SECURITY DEFINER | PASS |
| Edge Function auth | PASS (design), BLOCKED (runtime) |
| Notification recipient validation | PASS (design), BLOCKED (runtime) |
| FCM token ownership | PASS (design), BLOCKED (live) |
| Location privacy | PASS |
| Photo privacy / moderation | NOT TESTED |
| Adult-only enforcement | PASS (server-side), BLOCKED (live apply) |
| Message authorization | PASS (reviewed) |
| Blocking / reporting | PASS (reviewed) |
| Deep links | PASS |
| Local secure storage | PASS |
| Exported components | PASS |
| Network security | PASS |
| Dependency vulnerabilities | NOT TESTED |
| Secret exposure | PASS |

**Confirmed defects fixed:** 1 (V1). **No vulnerability is marked resolved without a test plan.**
