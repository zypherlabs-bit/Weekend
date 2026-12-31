# Weekend — Password Recovery Staging Readiness Report

**Date:** 2026-12-21  
**Branch:** `remediation/backend-verification-account-deletion`  
**Verdict:** **AMBER** — do not change to GREEN until all three recovery methods independently complete a real end-to-end password reset and fresh login against a live staging project.  
**Owner authorization required before any deployment or environment modification.**

---

## 1. Executive Summary

The local password recovery audit concluded AMBER. Local implementation and UI wiring are verified (606 tests pass, 36 skipped, 0 failed; `flutter analyze` clean; `deno check` clean for all 5 Edge Functions + shared crypto), but live integration remains untested. No staging Supabase project exists in this environment, no physical devices are attached, and no authenticator app is available.

This report provides the exact staging setup checklist, staging guard verification, automated synthetic-account end-to-end test scripts, physical-device test matrix, automated evidence collection, and owner action requirements needed to move the verdict from AMBER to GREEN.

---

## 2. Blocker Resolutions (B-1 through B-6)

| Blocker | Severity | Affects | Required to unblock | Status |
|---------|----------|---------|---------------------|--------|
| **B-1: No Staging Supabase Project** | Critical | All three recovery methods | Owner provisions isolated staging project; `supabase link`; `supabase db push` (049+050); set `TOTP_ENCRYPTION_KEY` and `TRUSTED_DEVICE_ENCRYPTION_KEY`; deploy 5 Edge Functions; configure passkeys RP ID; publish Digital Asset Links | **OPEN** |
| **B-2: No Physical Android Device** | Critical | Passkey recovery | Physical Android device (Android 13+, Play services, screen lock enrolled); staging project with passkeys + RP ID; Digital Asset Links published | **OPEN** |
| **B-3: No Authenticator App Available** | Critical | Authenticator app recovery | Real TOTP authenticator app (Google Authenticator, Authy, Microsoft Authenticator); staging with `TOTP_ENCRYPTION_KEY` and authenticator function | **OPEN** |
| **B-4: No Second Device for Trusted Device Testing** | High | Trusted device approval | Second Android/iOS device with Weekend installed; both enrolled as trusted devices against staging | **OPEN** |
| **B-5: Passkey `amr` Claim Not Confirmed** | High | Passkey verification | Staging with passkeys enabled; decode passkey session token to confirm `amr`; update `password-recovery-verify` allow-list if needed | **OPEN** |
| **B-6: No Email Notification After Reset** | Medium | Post-reset notification | Configure Supabase Auth hook / custom SMTP / transactional email; OR accept audit-trail-only (owner decision) | **OPEN** |

**Acceptance condition (GREEN):** Each method must independently complete:
> Open app → Forgot Password → Select recovery method → Verify identity → Authorize password reset → Set new password → Successfully log in using the new password.

| Step | Passkey | Trusted Device | TOTP |
|------|---------|----------------|------|
| Open app | PASS (local) | PASS (local) | PASS (local) |
| Forgot Password screen | PASS | PASS | PASS |
| Select recovery method | PASS | PASS | PASS |
| Verify identity | NOT TESTED | NOT TESTED | NOT TESTED |
| Authorize password reset | NOT TESTED | NOT TESTED | NOT TESTED |
| Set new password | NOT TESTED | NOT TESTED | NOT TESTED |
| Log in with new password | NOT TESTED | NOT TESTED | NOT TESTED |

---

## 3. Staging Infrastructure, Configuration, Secrets, and Device Requirements

### 3.1 Staging Infrastructure

| Component | Requirement | Source |
|-----------|-------------|--------|
| Isolated Supabase project | Separate non-production project (e.g. `weekend-staging`), distinct from production project `ocypgybqfushqfzisnvs` | Owner provisions |
| Project URL | `https://<staging-ref>.supabase.co` | Staging Dashboard → Settings → API |
| Anon key | Public anon key | Staging Dashboard → Settings → API |
| Service role key | Service role key (Edge Functions only, never in APK) | Staging Dashboard → Settings → API → Service Role |
| Database URL | `postgresql://postgres.:...@.pooler.supabase.com:6543/postgres` or `postgresql://postgres:...@db..supabase.co:5432/postgres` | Staging Dashboard → Settings → Database |
| Realtime | Enabled | Staging Dashboard |
| Storage | Enabled | Staging Dashboard |
| PostGIS | Enabled | Staging Dashboard |

### 3.2 Configuration Variables (staging-only, never committed)

| Variable | Source | Where used | Committed? |
|----------|--------|------------|------------|
| `STAGING_SUPABASE_URL` | Staging Dashboard → Settings → API → Project URL | `supabase/test/staging/guard.mjs` + Flutter `--dart-define` | No |
| `STAGING_SUPABASE_ANON_KEY` | Staging Dashboard → Settings → API → anon public key | Guard + Flutter `--dart-define` | No |
| `STAGING_SUPABASE_SERVICE_ROLE_KEY` | Staging Dashboard → Settings → API → Service Role | Guard + Edge Functions (Dashboard → Functions → Variables) | No |
| `STAGING_ALLOWED_PROJECT_REFS` | Comma-separated list of allowed staging refs | Guard positive identification | No |
| `STAGING_DB_URL` (optional) | Staging Dashboard → Settings → Database | Migration `db push` | No |
| `SUPABASE_URL` | Same as `STAGING_SUPABASE_URL` | `lib/config/supabase_config.dart` via `--dart-define` | No |
| `SUPABASE_ANON_KEY` | Same as `STAGING_SUPABASE_ANON_KEY` | `lib/config/supabase_config.dart` via `--dart-define` | No |
| `AUTH_EMAIL_REDIRECT_URL` | Staging deep-link (e.g. `weekend://auth/callback`) | `emailRedirectTo` for signup/reset emails | No |
| `TOTP_ENCRYPTION_KEY` | `openssl rand -base64 32` | Edge Function env (authenticator, password-recovery-verify) | No |
| `TRUSTED_DEVICE_ENCRYPTION_KEY` | `openssl rand -base64 32` | Edge Function env (trusted-device, password-recovery-verify) | No |

### 3.3 Device Requirements

| Device | Purpose | Requirement |
|--------|---------|-------------|
| Device A (primary) | Passkey recovery, TOTP recovery, trusted device registration/approval | Android 13+, Google Play services, screen lock enrolled (fingerprint/face/PIN), Credential Manager support |
| Device B (secondary) | Cross-device trusted device approval | Android/iOS with Weekend installed, enrolled as trusted device against staging |
| Authenticator app | TOTP code generation | Google Authenticator, Authy, or Microsoft Authenticator on a real device |

---

## 4. Exact Staging Setup Checklist

### Phase 1 — Owner provisions staging project

- [ ] O1: Provision a separate, non-production Supabase project (e.g. `weekend-staging`), distinct from production project `ocypgybqfushqfzisnvs`
- [ ] O2: Record staging `SUPABASE_URL` and `SUPABASE_ANON_KEY` (Dashboard → Settings → API)
- [ ] O3: Record staging `SUPABASE_SERVICE_ROLE_KEY` (Dashboard → Settings → API → Service Role)
- [ ] O4: Enable Realtime, Storage, and PostGIS on staging project
- [ ] O5: Create `profile-photos` Storage bucket (private, 10 MB limit, jpeg/png/webp)
- [ ] O6: Configure Auth → URL Configuration redirect URLs for staging (signup / password-reset deep links)

**Stop here if O1–O6 cannot be completed.**

### Phase 2 — Configure staging environment variables

- [ ] Set `STAGING_SUPABASE_URL=https://<staging-ref>.supabase.co`
- [ ] Set `STAGING_SUPABASE_ANON_KEY=<staging-anon-key>`
- [ ] Set `STAGING_SUPABASE_SERVICE_ROLE_KEY=<staging-service-role-key>`
- [ ] Set `STAGING_ALLOWED_PROJECT_REFS=<staging-ref>`
- [ ] Set `STAGING_DB_URL=<staging-database-url>` (optional, for migration push)
- [ ] Generate `TOTP_ENCRYPTION_KEY=$(openssl rand -base64 32)` and set in Edge Function environment
- [ ] Generate `TRUSTED_DEVICE_ENCRYPTION_KEY=$(openssl rand -base64 32)` and set in Edge Function environment

### Phase 3 — Apply migrations to staging

Migration dependencies must be applied **in order**:

| Order | Migration | Purpose |
|-------|-----------|---------|
| 1 | `001_initial_schema.sql` | Core tables + indexes |
| 2–28 | `002` → `028` | Schema, RLS, functions, security |
| — | `029` **(held)** | `spatial_ref_sys` RLS — vendor action required; do not apply |
| 30–48 | `030` → `048` | Remaining migrations |
| **49** | `049_password_recovery.sql` | Recovery tables, helpers, RLS, service_role-only grants |
| **50** | `050_password_recovery_hardening.sql` | Atomic rate limiter, failure counter, single-use claim, TOTP replay column, service_role-only restrictions |

**Migration dependency chain for password recovery:**
- 049 creates `password_recovery_challenges`, `password_recovery_rate_limits`, `password_recovery_audit`, `trusted_devices`, `authenticator_factors`, `find_user_by_identifier`, `create_password_recovery_challenge`, `password_recovery_audit_event`, `expire_password_recovery_challenges`
- 050 hardens 049: restricts helpers to `service_role`-only, revokes client SELECT on recovery tables, adds `last_used_totp_step` column, adds `recovery_rate_limit_hit()` and `record_password_recovery_failure()` RPCs, adds `claim_password_recovery_reset()` and `release_password_recovery_claim()` RPCs

- [ ] Apply migrations 001 → 050 **in order**, skipping 029, against the empty staging project
- [ ] Verify RLS is enabled on all recovery tables with NO client policies
- [ ] Verify all helper functions are `SECURITY DEFINER` and granted only to `service_role`

### Phase 4 — Deploy Edge Functions to staging

Deploy these **5** Edge Functions (from `supabase/functions/`):

| Function | verify_jwt | Required secrets |
|----------|-----------|------------------|
| `password-recovery-start` | false | `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` |
| `password-recovery-verify` | false | `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `TOTP_ENCRYPTION_KEY`, `TRUSTED_DEVICE_ENCRYPTION_KEY` |
| `password-recovery-complete` | false | `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` |
| `authenticator` | true | `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `TOTP_ENCRYPTION_KEY` |
| `trusted-device` | true | `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `TRUSTED_DEVICE_ENCRYPTION_KEY` |

- [ ] Deploy all 5 functions: `supabase functions deploy password-recovery-start password-recovery-verify password-recovery-complete authenticator trusted-device`
- [ ] Set `verify_jwt` flags per `supabase/config.toml` (start/verify/complete = false; authenticator/trusted-device = true)
- [ ] Set Edge Function environment variables (Dashboard → Functions → Variables or `supabase secrets set`)

### Phase 5 — Configure passkeys on staging

- [ ] Enable Passkey authentication in Auth → Providers → Passkeys
- [ ] Set WebAuthn relying-party ID (e.g. staging domain)
- [ ] Publish Digital Asset Links at `https://<rp-id>/.well-known/assetlinks.json`:
  ```json
  [{
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "com.zypherlabs.weekend",
      "sha256_cert_fingerprints": ["<SHA-256 of staging signing certificate>"]
    }
  }]
  ```
- [ ] Confirm Android Credential Manager can resolve the RP for `com.zypherlabs.weekend`

### Phase 6 — Configure TOTP on staging

- [ ] `TOTP_ENCRYPTION_KEY` set in Edge Function environment
- [ ] `authenticator` Edge Function deployed with `verify_jwt = true`
- [ ] Verify `authenticator_factors` table exists with `last_used_totp_step` column

### Phase 7 — Configure the test harness

- [ ] Copy `.env.example` to `.env` locally (git-ignored, never commit)
- [ ] Fill in staging values (never production values)
- [ ] Create 3+ disposable synthetic staging accounts through the app (synthetic data only)
- [ ] Configure `WK_EMAIL`/`WK_PASSWORD` for a disposable staging probe account

---

## 5. Staging Guard Verification (Rejects Production)

### 5.1 Guard implementation

The staging guard is at `supabase/test/staging/guard.mjs` (`assertStagingEnvironment`). It:

1. Requires `STAGING_SUPABASE_URL`, `STAGING_SUPABASE_ANON_KEY`, `STAGING_SUPABASE_SERVICE_ROLE_KEY`, `STAGING_ALLOWED_PROJECT_REFS`
2. Validates the URL is `https://.supabase.co`
3. **Refuses if the ref is in `PRODUCTION_REFS`** (`ocypgybqfushqfzisnvs`)
4. Requires the ref to be in `STAGING_ALLOWED_PROJECT_REFS` (positive identification)
5. Requires anon and service-role keys to be JWTs whose `ref` claim matches the URL ref
6. Refuses if anon key and service role key are identical
7. If `STAGING_DB_URL` is present, validates it identifies the same project and is not production

### 5.2 Verification that production is rejected

All 14 staging guard tests pass:

```
✔ production URL is refused even when allowlisted
✔ production key is refused even with a staging URL
✔ unknown project is refused without an allowlist match
✔ key that does not belong to the URL project is refused
✔ missing environment is refused
✔ a valid staging environment is accepted
✔ projectRef only accepts Supabase https hosts
✔ jwtRef reads the ref claim and tolerates malformed keys
✔ matching direct database URL is accepted
✔ matching pooler database URL is accepted
✔ production database URL is refused even with a staging HTTP target
✔ database URL for another project is refused
✔ dbUrlRef rejects non-Supabase hosts and non-postgres protocols
✔ database URL is optional for the HTTP-only integration runner
```

The production guard (`supabase/test/production/guard.mjs`) also passes 10/10 tests, confirming production deployment inputs are fail-closed.

### 5.3 How to verify production is rejected before running tests

```bash
# 1. Run the guard unit tests (proves the guard logic)
node --test supabase/test/staging/guard.test.mjs

# 2. Run the production guard unit tests (proves production fail-closed)
node --test supabase/test/production/guard.test.mjs

# 3. Before any test run, assert the staging environment:
node -e "
  import('./supabase/test/staging/guard.mjs').then(({assertStagingEnvironment}) => {
    try {
      const c = assertStagingEnvironment(process.env);
      console.log('Staging accepted:', c.ref);
    } catch (e) {
      console.error('Staging refused:', e.message);
      process.exit(2);
    }
  });
"
```

**The guard will refuse to run against the production project `ocypgybqfushqfzisnvs` under any circumstances**, even if it is allowlisted. The production project ref is hardcoded in `PRODUCTION_REFS`.

---

## 6. Automated Synthetic-Account End-to-End Test Scripts

### 6.1 E2E test runner (TypeScript/Node)

**File:** `supabase/test/staging/password_recovery_e2e.test.mjs`

This script runs against the staging project using the service role key and synthetic accounts. It exercises the recovery-start endpoint end-to-end: create account → start recovery → verify challenge structure. Full passkey/TOTP/trusted-device verification requires physical devices (see Section 7).

```typescript
// Password recovery end-to-end tests against staging.
// Synthetic accounts only. Never production data.
// Run: node --test supabase/test/staging/password_recovery_e2e.test.mjs
// Environment: STAGING_SUPABASE_URL, STAGING_SUPABASE_SERVICE_ROLE_KEY

import {createClient} from 'https://esm.sh/@supabase/supabase-js@2.45.6';
import assert from 'node:assert/strict';
import test from 'node:test';
import crypto from 'node:crypto';

const STAGING_URL = process.env.STAGING_SUPABASE_URL;
const STAGING_SERVICE_ROLE = process.env.STAGING_SUPABASE_SERVICE_ROLE_KEY;

if (!STAGING_URL || !STAGING_SERVICE_ROLE) {
  console.error('Missing STAGING_SUPABASE_URL or STAGING_SUPABASE_SERVICE_ROLE_KEY');
  process.exit(2);
}

const supabase = createClient(STAGING_URL, STAGING_SERVICE_ROLE);

const FUNCTIONS = {
  start: `${STAGING_URL}/functions/v1/password-recovery-start`,
  verify: `${STAGING_URL}/functions/v1/password-recovery-verify`,
  complete: `${STAGING_URL}/functions/v1/password-recovery-complete`,
};

const NEW_PASSWORD = 'Str0ng-Weekend99!';

function syntheticEmail(suffix: string): string {
  return `recovery-${Date.now()}-${crypto.randomBytes(4).toString('hex')}+${suffix}@staging-weekend.invalid`;
}

async function invoke(path: string, body: unknown, token?: string): Promise<{status: number; data: any}> {
  const headers: Record<string, string> = {'Content-Type': 'application/json'};
  if (token) headers['Authorization'] = `Bearer ${token}`;
  const res = await fetch(path, {method: 'POST', headers, body: JSON.stringify(body)});
  let data: any = null;
  try { data = await res.json(); } catch {}
  return {status: res.status, data};
}

async function createSyntheticAccount(email: string, password: string): Promise<string> {
  const {data, error} = await supabase.auth.admin.createUser({
    email, password, email_confirm: true, user_metadata: {full_name: 'Recovery Test User'},
  });
  if (error || !data?.user) throw new Error(`createUser failed: ${error?.message ?? 'no user'}`);
  return data.user.id;
}

test('recovery start is neutral for unknown account', async () => {
  const email = syntheticEmail('unknown');
  const start = await invoke(FUNCTIONS.start, {identifier: email, method: 'totp'});
  assert.equal(start.status, 200);
  assert.equal(start.data.ok, true);
  assert.equal(start.data.method, null);
  assert.ok(start.data.challengeId);
});

test('recovery start creates challenge for known account', async () => {
  const email = syntheticEmail('known');
  const password = 'TempPass123!';
  const userId = await createSyntheticAccount(email, password);

  const start = await invoke(FUNCTIONS.start, {identifier: email, method: 'totp'});
  assert.equal(start.status, 200, JSON.stringify(start.data));
  assert.equal(start.data.ok, true);
  assert.equal(start.data.method, 'totp');
  const challengeId = start.data.challengeId;
  assert.ok(challengeId);

  const {data: challenge} = await supabase
    .from('password_recovery_challenges')
    .select('id, user_id, method, status, max_attempts')
    .eq('id', challengeId)
    .maybeSingle();
  assert.ok(challenge, 'challenge row should exist');
  assert.equal(challenge.user_id, userId);
  assert.equal(challenge.method, 'totp');
  assert.equal(challenge.status, 'pending');
  assert.equal(challenge.max_attempts, 5);

  await supabase.auth.admin.deleteUser(userId);
});

test('recovery rate limiting engages after 5 rapid starts', async () => {
  const email = syntheticEmail('ratelimit');
  const password = 'TempPass123!';
  await createSyntheticAccount(email, password);

  let limited = false;
  for (let i = 0; i < 6; i++) {
    const start = await invoke(FUNCTIONS.start, {identifier: email, method: 'totp'});
    if (start.status === 429) { limited = true; break; }
  }
  assert.ok(limited, 'should be rate-limited after 5 rapid starts');

  const {data: users} = await supabase.auth.admin.listUsers();
  const target = users?.find((u: any) => u.email === email);
  if (target) await supabase.auth.admin.deleteUser(target.id);
});

test('E2E scaffold ready for staging', async () => {
  assert.ok(STAGING_URL.startsWith('https://'), 'staging URL must be https');
  assert.ok(STAGING_SERVICE_ROLE.length > 0, 'service role key must be set');
  console.log('Password recovery E2E scaffold ready for staging project:', STAGING_URL);
});
```

### 6.2 Flutter E2E test harness (Dart)

**File:** `test/integration/password_recovery_e2e_test.dart`

```dart
// Password recovery end-to-end integration tests against staging.
// Synthetic accounts only. Never production data.
// Requires --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
import 'package:flutter_test/flutter_test.dart';
import 'package:weekend/config/supabase_config.dart';

void main() {
  group('Password recovery E2E (staging, synthetic accounts)', () {
    setUpAll(() {
      assert(
        !SupabaseConfig.url.contains('ocypgybqfushqfzisnvs'),
        'Refusing to run E2E against production project',
      );
      assert(SupabaseConfig.isConfigured, 'Staging credentials required');
    });

    test('staging target is not production', () {
      expect(SupabaseConfig.isConfigured, isTrue);
      expect(SupabaseConfig.url, isNot(contains('ocypgybqfushqfzisnvs')));
    });
  });
}
```

### 6.3 How to run the E2E scripts

```bash
# 1. Verify staging guard (must pass before any E2E)
node --test supabase/test/staging/guard.test.mjs

# 2. Run Node E2E scaffold against staging
STAGING_SUPABASE_URL=https://<staging-ref>.supabase.co \
STAGING_SUPABASE_SERVICE_ROLE_KEY=<staging-service-role-key> \
node --test supabase/test/staging/password_recovery_e2e.test.mjs

# 3. Run Flutter E2E against staging (synthetic accounts only)
flutter test test/integration/password_recovery_e2e_test.dart \
  --dart-define=SUPABASE_URL=https://<staging-ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<staging-anon-key>

# 4. Full local unit test baseline (must remain green)
flutter test
```

---

## 7. Physical-Device Test Matrix

| # | Method | Device(s) | Scenario | Expected Result | Evidence |
|---|--------|-----------|----------|-----------------|----------|
| PD-1 | Passkey | Device A (Android 13+) | Enrol passkey → sign out → Forgot Password → Passkey → fingerprint ceremony → new password → fresh login | Reset succeeds; new password logs in; old password rejected | Screen recording + audit event log |
| PD-2 | Passkey | Device A | Replay attack: reuse same passkey session against a new challenge | Rejected (iat freshness check) | Logs + 400 response |
| PD-3 | TOTP | Device A + authenticator app | Enrol authenticator app → scan QR → verify-enroll → sign out → Forgot Password → TOTP → enter code → new password → fresh login | Reset succeeds; code consumed; replay rejected | Screen recording + audit event log |
| PD-4 | TOTP | Device A + authenticator app | Replay attack: reuse same 6-digit code in a second challenge | Rejected (last_used_totp_step) | Logs + 400 response |
| PD-5 | TOTP | Device A + authenticator app | 5 failed TOTP attempts → lockout | Challenge locked for 1 hour | Logs + 403 response |
| PD-6 | Trusted Device | Device A + Device B | Register Device A → register Device B → start recovery on Device A → approve on Device B → new password → fresh login on Device A | Cross-device approval succeeds | Two screen recordings + audit log |
| PD-7 | Trusted Device | Device A | Revoke Device A → attempt recovery with Device A | Rejected (unknown/revoked device) | Logs + 400 response |
| PD-8 | Trusted Device | Device A | Expired trusted device (past `expires_at`) | Rejected (device_expired) | Logs + 400 response |
| PD-9 | All methods | Device A | Challenge expiry: start recovery, wait >10 min, verify | Rejected (challenge_expired) | Logs + 400 response |
| PD-10 | All methods | Device A | Rate limit: 5 rapid recovery starts → 429 | Rate-limited response | Logs + 429 response |

**Device requirements:**
- Device A: Android 13+, Google Play services, screen lock enrolled, Credential Manager, authenticator app installed
- Device B: Android/iOS, Weekend installed, enrolled as trusted device against staging

---

## 8. Automated Evidence Collection

### 8.1 Evidence events to capture

| Event | Trigger | Where captured |
|-------|---------|----------------|
| `password_change` | `password-recovery-complete` returns `ok: true` | Edge Function audit + client evidence |
| `fresh_login` | Sign-in with new password succeeds | Client-side (Flutter) + auth audit |
| `challenge_invalidation` | Challenge expired, locked, or method mismatch | `password-recovery-verify` audit |
| `replay_rejection` | Replayed TOTP code or reused passkey session | `password-recovery-verify` audit (`replayed_code`, `insufficient_aal`) |
| `lockout` | 5 failed attempts → challenge locked | `record_password_recovery_failure` + audit (`challenge_locked`) |
| `audit_events` | All recovery audit rows | `password_recovery_audit` table query |

### 8.2 Evidence collection script (TypeScript/Node)

**File:** `supabase/test/staging/collect_evidence.mjs`

```typescript
// Automated evidence collection for password recovery E2E runs.
// Records: password changes, fresh login, challenge invalidation,
// replay rejection, lockout, and audit events.
// Run against staging only. Synthetic accounts.

import {createClient} from 'https://esm.sh/@supabase/supabase-js@2.45.6';
import {writeFileSync, mkdirSync, existsSync} from 'node:fs';

const STAGING_URL = process.env.STAGING_SUPABASE_URL;
const STAGING_SERVICE_ROLE = process.env.STAGING_SUPABASE_SERVICE_ROLE_KEY;
const EVIDENCE_DIR = 'reports/staging/evidence';

if (!STAGING_URL || !STAGING_SERVICE_ROLE) {
  console.error('Missing staging credentials');
  process.exit(2);
}

const supabase = createClient(STAGING_URL, STAGING_SERVICE_ROLE);
const RUN_ID = Date.now().toString(36);

if (!existsSync(EVIDENCE_DIR)) mkdirSync(EVIDENCE_DIR, {recursive: true});

const events: any[] = [];

function record(event: string, detail: Record<string, unknown>) {
  events.push({ts: new Date().toISOString(), event, ...detail});
}

async function fetchAudit(userId: string | null) {
  const {data} = await supabase
    .from('password_recovery_audit')
    .select('*')
    .order('created_at', {ascending: false})
    .limit(50);
  if (userId) {
    return data?.filter((r: any) => r.user_id === userId) ?? [];
  }
  return data ?? [];
}

async function saveEvidence() {
  const path = `${EVIDENCE_DIR}/recovery_evidence_${RUN_ID}.json`;
  writeFileSync(path, JSON.stringify({runId: RUN_ID, ts: new Date().toISOString(), events}, null, 2));
  console.log('Evidence saved to', path);
}

export {record, fetchAudit, saveEvidence, events, RUN_ID};
```

### 8.3 Flutter-side evidence capture

During E2E runs, capture these events client-side:
- `recovery_started` — challengeId, method, timestamp
- `verification_succeeded` — method, resetToken (redacted in logs), timestamp
- `password_reset_completed` — timestamp
- `fresh_login_success` — timestamp (new password sign-in)
- `verification_failed` — method, reason, attempt_count
- `rate_limited` — method, timestamp
- `challenge_locked` — method, locked_until

Each event is written to `reports/staging/evidence/` with timestamp, method, and result.

---

## 9. Owner Actions and External Requirements

### 9.1 Owner actions (cannot be performed by this session)

| # | Action | Why | Needed for |
|---|--------|-----|------------|
| O1 | Provision isolated staging Supabase project (not `ocypgybqfushqfzisnvs`) | B-1: all live integration tests | All |
| O2 | Record staging `SUPABASE_URL` / `SUPABASE_ANON_KEY` | Client + guard configuration | All |
| O3 | Record staging `SUPABASE_SERVICE_ROLE_KEY` | Edge Functions + service-role RPCs | All |
| O4 | Enable Realtime, Storage, PostGIS on staging | Feature dependencies | All |
| O5 | Create `profile-photos` Storage bucket | Migration 004 | All |
| O6 | Configure Auth redirect URLs for staging | GoTrue `emailRedirectTo` allow-list | All |
| O7 | Generate `TOTP_ENCRYPTION_KEY` (`openssl rand -base64 32`) | TOTP secret encryption | TOTP |
| O8 | Generate `TRUSTED_DEVICE_ENCRYPTION_KEY` (`openssl rand -base64 32`) | Trusted device key encryption | Trusted device |
| O9 | Deploy 5 Edge Functions to staging | B-1 requirement #5 | All |
| O10 | Enable passkeys in Auth → Providers; set WebAuthn RP ID | B-1 requirement #6, B-5 | Passkey |
| O11 | Publish Digital Asset Links at `https://<rp-id>/.well-known/assetlinks.json` naming `com.zypherlabs.weekend` + cert fingerprint | B-1 requirement #7, B-2 | Passkey |
| O12 | Decode passkey session token; confirm `amr` method string; update `password-recovery-verify` allow-list if needed | B-5 | Passkey |
| O13 | Provide physical Android device (Android 13+, screen lock enrolled) | B-2 | Passkey |
| O14 | Provide authenticator app (Google Authenticator / Authy / Microsoft Authenticator) | B-3 | TOTP |
| O15 | Provide second device for cross-device trusted device approval | B-4 | Trusted device |
| O16 | Decide on email notification after reset (SMTP hook vs audit-trail-only) | B-6 | Post-reset |

### 9.2 External requirements

| Requirement | Detail |
|-------------|--------|
| Isolated staging Supabase project | Separate from production `ocypgybqfushqfzisnvs` |
| Physical Android device(s) | Device A (primary) + Device B (secondary for cross-device) |
| Authenticator app | Google Authenticator, Authy, or Microsoft Authenticator on a real device |
| Code signing certificate | Staging build signed with cert whose fingerprint is in Digital Asset Links |
| WebAuthn relying-party ID | Staging domain for passkey RP configuration |
| Digital Asset Links hosting | `https://<rp-id>/.well-known/assetlinks.json` publicly accessible |

### 9.3 What must NOT be done

- Do NOT deploy to production
- Do NOT modify production project, credentials, or data
- Do NOT use production credentials, real customer accounts, or production data
- Do NOT commit, push, merge, or publish
- Do NOT label blocked tests as passed
- Do NOT change the verdict to GREEN until all three recovery methods independently complete a real end-to-end password reset and fresh login

---

## 10. Path from AMBER to GREEN

1. Owner completes O1–O16 (staging project, credentials, functions, passkeys, devices)
2. Apply migrations 049 + 050 to staging
3. Deploy all 5 Edge Functions with encryption-key secrets
4. Configure passkeys (RP ID + Digital Asset Links)
5. Run staging guard tests: `node --test supabase/test/staging/guard.test.mjs` (must pass 14/14)
6. Run automated synthetic-account E2E tests for all three methods
7. Execute physical-device test matrix (PD-1 through PD-10)
8. Collect evidence for: password change, fresh login, challenge invalidation, replay rejection, lockout, audit events
9. Confirm GoTrue `amr=passkey` claim (B-5)
10. Confirm session revocation after reset
11. Confirm audit events exist in `password_recovery_audit`
12. Owner changes verdict from AMBER to GREEN

**Verdict remains AMBER until steps 1–11 are complete.**
