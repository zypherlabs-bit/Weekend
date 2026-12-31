# Weekend — Password Recovery: Independent Security Review & Staging Gate

Date: 2026-12-21. Branch: `remediation/backend-verification-account-deletion`
(all recovery work uncommitted; preserved untouched by this review).

**Verdict: NOT staging-ready as-is, and Phase 3 (staging verification) was NOT
executed.** No staging Supabase project exists, the local Supabase CLI is
linked to the **production** project, and this review found three High
issues the existing audit did not. Nothing was deployed anywhere by this
review. Local validation, staging validation and production verification
are distinguished throughout; nothing below claims a live test that did not
run.

---

## Phase 1 — Independent security review

Scope read line-by-line: migrations 049/050, all five Edge Functions,
`_shared/recovery_crypto.ts`, and the Flutter recovery screens/provider/
repository/router. Method: code review + local re-execution (see Evidence).
Findings below are **incremental** to `PASSWORD_RECOVERY_SECURITY_AUDIT.md`
(C-1…C-6, H-1…H-4, M-1…M-7, L-1 are not repeated).

### High

- **H-1 — `find_user_by_identifier` (and `expire_password_recovery_challenges`)
  remain executable by `authenticated`.** 049 revoked only `public, anon`
  for these two; 050 revoked `authenticated` only for
  `create_password_recovery_challenge` / `password_recovery_audit_event`.
  Under Supabase's default privileges (explicit EXECUTE grants to
  anon/authenticated/service_role for functions created by `postgres` in
  `public` — the pattern migration 036 already documents and remediates in
  this repo), the explicit `authenticated` grant survives. **Reproduced on
  local PG 17 with Supabase-style default privileges + 049/050 applied:
  `SET ROLE authenticated; select find_user_by_identifier('victim@…')`
  returned the victim UUID, `NULL` for an unknown address — a signed-in
  account-enumeration oracle.** The setup doc's verification query omits
  these two functions. Fix: new migration revoking EXECUTE from
  `authenticated` (re-affirm `service_role`-only) for both, then confirm
  `proacl` on staging. Whether hosted defaults grant exactly this must be
  confirmed on staging — but the revocation is required either way.
- **H-2 — Post-reset session revocation is dead code.**
  `password-recovery-complete` feature-detects
  `auth.admin.signOutAllSessions(userId)`. In the resolved auth-js 2.65.1
  (pinned supabase-js 2.45.6 deps), `GoTrueAdminApi` exposes only
  `signOut(jwt, scope)` — there is no `signOutAllSessions`, so the block
  never runs (verified against the cached `.d.ts`). Revocation therefore
  rests entirely on GoTrue's behaviour for admin password updates
  (version-dependent; access tokens are stateless until expiry even when
  refresh tokens are revoked). The function's success message and the
  `new_password_screen` copy ("all your existing sessions will be signed
  out") are **unproven**. Must be tested on staging with a second live
  session; if GoTrue does not revoke, implement real revocation
  (e.g. `admin.signOut` with a minted JWT, or reject-by-`updated_at`
  checks) before production.
- **H-3 — Authenticator enrolment needs only any session (no AAL/amr).**
  `authenticator/index.ts:45-55` authenticates any valid bearer token;
  `enroll`/`verify-enroll` (139-240) never check AAL, `amr`, or freshness.
  A stolen AAL1/password-only token — obtainable by direct API call,
  bypassing the Flutter router's native-MFA gate — can enrol an
  attacker TOTP secret and, via the replace sweep (233-238), deactivate
  the victim's factor. The attacker then owns a persistent recovery
  credential and can reset the password through the TOTP path without
  ever passing native MFA. Fix: require AAL2 (or password re-auth +
  `amr` totp/passkey) for enroll/verify-enroll/disable irrespective of
  native-MFA enrolment state — the trusted-device function already
  attempts this pattern (see M-1 for its flaw).

### Medium

- **M-1 — Trusted-device `hasStrongAuth` fails open**
  (`trusted-device/index.ts:68-94`): when the token is not `aal2`, it
  calls `mfa.listFactors()`; any error/null yields `verified=[]` →
  returns `true`. Fix: fail closed on error.
- **M-2 — One passkey access token can mint multiple reset tokens.**
  (`password-recovery-verify:187-212,347-374`) No `jti`/`session_id`
  consumption; challenges created within the `iat ≥ created_at − 60s`
  window can each be redeemed with the same token to separate reset
  tokens. Per-method `amr` timestamps are ignored, so a refreshed session
  may also satisfy freshness (conditional on GoTrue claim behaviour —
  confirm on staging). Fix: record consumed `jti`, check `amr` timestamp.
- **M-3 — Verify endpoint enumerates enrolment state.**
  Distinct returned messages (e.g. "No authenticator app is enrolled for
  this account", `verify:234`, vs "Invalid code"; distinct lockout/expiry
  strings) let anyone who starts a challenge for a target email (no auth
  required) learn whether that account exists and has a factor enrolled.
  Audit reasons already carry the detail — return one generic message.
- **M-4 — Start rate-limit key trusts `X-Forwarded-For` first hop**
  (`password-recovery-start:22-28,106-109`). If the gateway preserves a
  client-supplied first hop, rotating spoofed IPs bypasses the
  5/15-min limit entirely. Supabase gateway behaviour must be tested on
  staging; prefer platform-trusted IP source. `verify`/`complete` also
  have no IP-level limiter (per-challenge lockout + UUID token space
  limit impact to abuse/DoS).
- **M-5 — Passkey recovery leaves a persistent session on the recovering
  device** (`passkey_recovery_screen.dart:77-93`; SDK persists the
  session; `AuthNotifier` adopts it). Rejection, exception, or
  abandonment never signs it out. Combined with H-2, a borrowed-device
  recovery can leave a live full session behind. Fix: sign out the
  ceremony session on rejection/abandon; use the proper
  `AuthNotifier.signOut` path after reset (current best-effort swallowed
  `signOut()` bypasses device-token revocation).
- **M-6 — Flutter recovery error handling is dead code**
  (`auth_repository.dart:531-548,625-649,684-693`): the SDK throws
  `FunctionHttpException` on non-2xx, so `response.status == 400/403/429/
  500` branches never run and catches discard `e.details`. Users see
  opaque "HTTP 400" for lockout/policy/rate-limit; `completePasswordReset`
  also returns success on any 2xx without checking `ok`. Widget tests
  mock the repository, so this is invisible. Fix by parsing
  `FunctionException.details` (the account-deletion path already does)
  and mapping to generic client copy — do not surface server messages
  verbatim (see M-3).
- **M-7 — Legacy email-link reset bypasses the new password policy**
  (`reset_password_screen.dart`: ≥6 chars, no class/common checks) and
  coexists with the three-method flow; a 6-char common password rejected
  by `password-recovery-complete` is accepted there. Owner decision:
  align the legacy policy or retire the legacy path (setup doc item 6).
- **M-8 — Authenticator replacement is non-atomic**
  (`authenticator:220-240`): activate-then-sweep with the sweep error
  unchecked. Concurrent verifies can leave zero active factors (each
  sweep deactivates the other's) or multiple (sweep failed silently);
  recovery then silently picks the newest. Fix: single conditional
  update/RPC and check the sweep result.
- **M-9 — Trusted-device revocation requires only AAL1**
  (`trusted-device:146-160,221-235`) and audits success even when the
  update matched zero rows. A stolen session can delete the recovery
  factor (DoS). Require the same strong-auth gate as registration;
  check row count.
- **M-10 — Flutter reset token outlives the flow.** `cancel()` is only
  called after successful reset; back/exit paths never clear it; the
  provider is app-lifetime (not `autoDispose`) and `setIdentifier`/
  `startRecovery` never clear a stale token; verify methods never check
  phase/method. Server remains authoritative (no bypass), but a stale
  token for account A can be submitted in an account-B attempt on a
  shared device. Fix: clear token on navigation/entry points, guard by
  phase.

### Low

- **L-1** TOTP step is burned before the `pending→verified` claim, so a
  race loser loses its code; enrolment/disable updates are unconditional
  (step rollback/resurrection in narrow same-session races).
- **L-2** Trusted-device approval has no account/context display or
  confirmation on the approving device (social-engineering risk); the
  approval payload is left in the clipboard; the challengeId is a
  visible bearer that can burn the victim's 5 attempts.
- **L-3** Duplicate trusted-device keys are accepted (`key_hash` never
  checked for duplicates): revoke one clone, the other survives. The
  10-device cap is count-then-insert (raceable).
- **L-4** Pending authenticator factors have no TTL or cap; stale secrets
  can be activated months later, sweeping the current factor.
- **L-5** AES-GCM has no AAD binding ciphertexts to user/factor/purpose
  (swap needs a DB-write primitive — defense in depth);
  `importAesGcmKey` accepts 16/24-byte keys despite "exactly 32 bytes"
  docs; nothing enforces the two encryption keys differ; trusted-device
  registration accepts any ≥32-char string as the "256-bit key".
- **L-6** Revocation/expiry TOCTOU: evidence checked before HMAC, but the
  minting claim matches only `status='pending'` — an in-flight approval
  can succeed just after revocation/expiry.
- **L-7** Audit is best-effort and quieter than claimed: supabase-js
  `rpc()` returns `{error}` rather than throwing, so `audit()`'s catch
  rarely fires and write failures are silent; `password-recovery-complete`
  audits with `method=null`.
- **L-8** Rate-limit rows are never pruned (unbounded growth under key
  rotation); `expire_password_recovery_challenges` is never scheduled.
- **L-9** Flutter drops TTL/attempts metadata (no countdown); malformed
  approval pastes can throw in `parseApproval` (`DateTime` range);
  settings TOTP input isn't digit-sanitized like recovery.
- **L-10** Password policy is copy-pasted in three places (drift risk);
  common-password check is exact-match only (`Password1!` passes);
  no breached-password screening. A stricter GoTrue project policy
  would surface as generic 500s (claim is released, retryable).
- **L-11** Wildcard CORS on all five functions (bearer/token model —
  informational); VPN route guard can bounce the flow mid-reset once
  the passkey ceremony authenticates the user.

### Verified sound (local evidence, not live)

Atomic failure counting/lockout, single-use token claim (+release,
+expiry), and fixed-window rate limiting are correct **and** hold under
concurrency (below). Method-to-challenge binding, `pending→verified`
atomicity, TOTP conditional step consumption on the recovery path,
challenge-bound HMAC (no cross-challenge replay), AES-GCM
round-trip/tamper rejection, base64 key decoding, and the corrected
`global.headers` / `updateUserById` usages are sound in code. After 050,
the four tables have no `anon`/`authenticated` privileges and no client
policies (local replay), and all six 050 RPCs are service-role-only in
`proacl`. Passkey `amr` as `[{method:"passkey", timestamp}]` objects is
corroborated by current GoTrue behaviour reports — the code's parsing
matches that shape — but the live claim on this project version remains
**unconfirmed until staging**. Flutter holds the reset token in memory
only (never URL/disk) and the client password rule set matches the
server exactly today.

---

## Phase 2 — Staging preparation

- **No staging project exists.** Repo evidence is unambiguous and
  current: `STAGING_PROVISIONING_REPORT.md` (owner declined staging
  2026-12-20, "CANCELLED"), `STAGING_VERIFICATION_REPORT.md` ("BLOCKED —
  no isolated Supabase staging project exists"), `WEEKEND_STAGING_SETUP.md`
  §9-10. No `STAGING_*` variables are present in this environment.
- **Guard verified fail-closed (local).** `supabase/test/staging/guard.mjs`
  blocklists production ref `ocypgybqfushqfzisnvs`, requires positive
  identification via `STAGING_ALLOWED_PROJECT_REFS`, checks JWT `ref`
  claims for both keys, refuses a production/mismatched `STAGING_DB_URL`,
  and refuses missing env. Executed today: guard tests 14/14 pass;
  `verify_target.mjs` with no env exits 2; with the production URL
  allowlisted it still exits 2 ("refusing to run against production").
  Caveat: the guard protects only code paths that import it.
- **⚠️ The Supabase CLI itself is NOT protected: `supabase/.temp/
  project-ref` currently contains the production ref.** Any
  `supabase db push` / `functions deploy` run from this directory today
  would target production. Phase 3 must begin by provisioning staging,
  re-linking (`supabase link --project-ref <staging-ref>`), and
  re-verifying the linked ref before any push/deploy.
- **Migration dependencies.** 050 hard-depends on 049 — proven locally:
  applying 050 alone on a fresh DB fails (`function
  create_password_recovery_challenge does not exist`, exit 3). 049
  depends on `public.profiles` (001) and pgcrypto. Staging must receive
  the full chain in order (001→050 as on disk today, including untracked
  047/049/050); history on a new project is empty, so `db push` from
  001 is the expected path. The missing 029 number is a historical gap,
  not a staging blocker.
- **Secrets/config (names only; no values read).** Functions require
  platform `SUPABASE_URL`, `SUPABASE_ANON_KEY`,
  `SUPABASE_SERVICE_ROLE_KEY`, plus operator-set
  `TOTP_ENCRYPTION_KEY` and `TRUSTED_DEVICE_ENCRYPTION_KEY` (distinct,
  base64 of 32 random bytes each; rotating either invalidates enrolled
  factors). `config.toml`/`config.example.toml` already set
  `verify_jwt=false` for start/verify/complete and `true` for
  authenticator/trusted-device. Passkeys additionally require the
  project to have passkey auth enabled, a WebAuthn RP ID, and Digital
  Asset Links (`assetlinks.json` for `com.zypherlabs.weekend`, confirmed
  `applicationId` in `android/app/build.gradle.kts:149`) — **no DAL file
  exists in this repo**, so it must be published at the RP-ID host for
  the staging signing certificate before any Android passkey test.

### Staging deployment checklist (execute only after owner confirms staging)

1. Provision isolated `weekend-staging` project (owner org/region);
   record ref ≠ `ocypgybqfushqfzisnvs`; set `STAGING_SUPABASE_URL`,
   `STAGING_SUPABASE_ANON_KEY`, `STAGING_SUPABASE_SERVICE_ROLE_KEY`,
   `STAGING_ALLOWED_PROJECT_REFS` (+ optional `STAGING_DB_URL`).
2. `node supabase/test/staging/verify_target.mjs` passes; re-link CLI
   and independently confirm `.temp/project-ref` ≠ production ref.
3. Land H-1 migration (revoke the two EXECUTE grants) **before** push;
   `supabase migration list --linked` shows empty history; `db push`.
4. Verify `proacl` for **all eight** recovery helpers (incl.
   `find_user_by_identifier`, `expire_password_recovery_challenges`)
   and zero policies/privileges on the five tables (extend the setup
   doc query).
5. `supabase secrets set` both 32-byte keys (distinct); deploy the five
   functions; confirm JWT settings per function.
6. Enable passkeys + RP ID on staging; publish DAL for the staging
   signing key; confirm a real passkey session's `amr`/`iat` shape.
7. Synthetic accounts only; run Phase 3 matrix (below); include H-2
   second-session revocation test and M-4 spoofed-XFF test.
8. Check `password_recovery_audit` (bounded codes only), lockouts,
   replay, concurrency; run existing staging suites.

## Phase 3 — Staging verification

**NOT EXECUTED.** Blocked at the gate above: no staging project, no
`STAGING_*` credentials, CLI linked to production. No migrations were
applied and no functions deployed anywhere by this review. The Phase 3
matrix (passkey register/recover on real Android, Google
Authenticator-compatible TOTP enrol/recover, trusted-device
approve/revoke across two devices, invalid/expired/replayed/concurrent
challenges, password update + session revocation, DAL + token claims,
all lockout/rate-limit paths) remains entirely outstanding and must not
be reported as passed.

## Phase 4 — Notification readiness

**Status: audit-log only. No post-reset owner notification is delivered
today by any channel.** `password-recovery-complete` ends at
`audit('password_reset')` (line 154) — no email, no push. Existing
infrastructure, honestly inventoried: GoTrue's built-in mailer (legacy
recovery *link* only; 2/hour rate limit; unbranded; no custom SMTP
configured), Mailtrap custom SMTP **planned but not started**
(`docs/email-integration/MAILTRAP_INTEGRATION_BLOCKER_REGISTER.md`:
account, domain DNS SPF/DKIM/DMARC all missing), no `send_email` Auth
hook anywhere, no Resend/SendGrid/SES code, FCM push unconfigured in
evidence, and migration 038's `email_suppression`/`email_validation_log`
tables inert (no writers/readers).

**Proposed secure integration (design only, not implemented):**
server-side outbox (`queued→sent|failed`, unique on challenge id)
written immediately after the password update succeeds in
`password-recovery-complete`; recipient fetched server-side from
`auth.users`, never from the request; send via the verified-domain
provider once Mailtrap (or equivalent) is configured, honouring
`email_suppression`; fixed template stating only that the password
changed and when — **never** passwords, tokens, challenge ids, IP or
method; failures logged with bounded codes and retried by a sweeper,
never blocking or appearing to fail the reset; matching coverage for
the legacy GoTrue path via a DB webhook on password-hash change (or by
retiring the legacy path, M-7). Add `password_reset_notified` /
`_failed` audit events. Do not mark notification "complete" until a
real message is delivered and recorded.

## Phase 5 — Evidence, known issues, production blockers

### Local validation executed today (this review, not quoted)

| Check | Result |
|---|---|
| `flutter analyze` | clean |
| `flutter test` (full) | **606 passed, 36 skipped, 0 failed** (36 = credential-gated staging tests) |
| Targeted recovery tests | 43/43 pass |
| `deno test recovery_crypto_test.ts` | 7/7 pass |
| `deno check` (5 functions + shared) | clean |
| Staging guard tests | 14/14 pass; prod-ref and no-env refusals demonstrated (exit 2) |
| Local PG 17 replay of 049+050 (stub `auth`/`profiles`, Supabase-style default privileges) | applies cleanly; lockout at 5, claim single-use + release + expiry all correct; **H-1 reproduced** |
| Concurrency (local PG) | rate limit: exactly 5×`t` of 12 parallel, hits=12; claim: exactly 1 winner of 12 |
| 050 without 049 (fresh DB) | fails as expected — hard dependency |

Local ≠ staging ≠ production: no live GoTrue, PostgREST RLS, Android,
DAL, XFF, or provider behaviour was exercised.

### Known-issues register (new/updated)

H-1 grant leak · H-2 dead session revocation · H-3 AAL1 authenticator
enrolment · M-1 fail-open strong-auth · M-2 passkey token multi-mint ·
M-3 verify-message enumeration · M-4 XFF rate-limit trust · M-5
lingering passkey session · M-6 dead Flutter error branches · M-7
legacy policy bypass · M-8 non-atomic factor replacement · M-9 weak
revoke auth · M-10 stale Flutter token state · L-1…L-11 above ·
pre-existing accepted limitations (manual trusted-device transport,
no key versioning, server-held device keys) unchanged.

### Exact remaining production blockers

1. **No staging project exists** — zero live verification of passkey
   ceremony/`amr`/DAL, TOTP in a real authenticator app, two-device
   approval, Android devices, lockout/replay/concurrency paths.
2. **H-1** EXECUTE grants on `find_user_by_identifier` /
   `expire_password_recovery_challenges` (fix + `proacl` proof).
3. **H-2** session revocation unproven/dead code — prove or implement.
4. **H-3 / M-1** strong-auth gates for recovery-factor management.
5. **M-3 / M-6** generic verify errors; Flutter surfaces real server
   outcomes (lockout vs policy vs rate-limit) without leaking them.
6. **Post-reset notification absent** (Phase 4) — owner provider/DNS
   decision required; audit-only is not notification.
7. **Keys**: generate/store both 32-byte encryption keys (distinct,
   restricted access), document rotation = forced re-enrolment.
8. **Legacy path decision** (M-7): align policy or retire email-link reset.
9. **CLI safety**: staging provisioning + re-link away from production
   ref before any push/deploy command is run from this directory.

Pre-existing uncommitted work was preserved; this review added only
this report. Recommended next step: owner decision on (a) provisioning
staging + supplying `STAGING_*` credentials, and (b) whether to land
fixes for H-1/H-3/M-1/M-3/M-6 locally before the staging push.
