# Weekend — Password Recovery Security Audit

Scope: the pre-existing (uncommitted) recovery implementation found in the
working tree on branch `remediation/backend-verification-account-deletion`,
reviewed line-by-line before any changes, plus the fixes applied in this
change. Existing login, registration, native MFA, passkey sign-in and
account deletion were inspected and left unchanged.

Severity key: **Critical** = recovery bypass or always-broken security
control; **High** = brute-force / privilege issue; **Medium** = broken flow
or weakened guarantee; **Low** = hygiene.

## Findings and remediation

### C-1 (Critical) TOTP/trusted-device lockout was unreachable — unlimited online guessing
`password-recovery-verify` incremented `attempt_count` in each failure
branch and returned immediately; the code that set `status='locked'` lived
in a fall-through (`if (!verified)`) that those returns made unreachable.
An attacker with a challenge id could submit unlimited 6-digit guesses
(3 valid codes per 30 s window) with no lockout.
**Fix:** every failure path now goes through one `fail()` helper calling the
atomic `record_password_recovery_failure()` RPC (migration 050), which
increments and locks at `max_attempts` in a single UPDATE.

### C-2 (Critical) SECURITY DEFINER helpers executable by any signed-in user
Migration 049 granted `create_password_recovery_challenge` and
`password_recovery_audit_event` to `authenticated`. Any signed-in user could
create recovery challenges for arbitrary user ids and forge audit events.
**Fix:** migration 050 revokes both from `authenticated` (service-role only;
the Edge Functions are the only legitimate callers).

### C-3 (Critical) Ciphertext columns readable by clients via PostgREST
049 granted `SELECT` on `authenticator_factors`, `trusted_devices`,
`password_recovery_challenges` and `password_recovery_audit` to
`authenticated` with owner-read policies, exposing encrypted secrets, device
key ciphertexts and reset-token hashes to direct client queries. The Flutter
client never reads these tables.
**Fix:** migration 050 drops the policies and revokes the grants.

### C-4 (Critical) AES key handling made TOTP and trusted-device decryption fail (or silently depend on key length)
All three functions passed the base64 *string* as raw AES key bytes
(`TextEncoder().encode(envValue)`). `importKey` requires 16/24/32-byte keys,
so a normal 44-char base64 secret always threw — TOTP verification and
trusted-device approval could never succeed; enrolment failed with 503.
**Fix:** `_shared/recovery_crypto.ts` base64-decodes the key and validates
its length with an actionable error; all functions use it. Unit-tested.

### C-5 (Critical) Passkey freshness check used account creation time
The verify function treated `user.created_at` as "authenticated at". GoTrue
does not update it per sign-in, so passkey recovery would fail for every
account older than 10 minutes. It also required AAL2, which a passkey-only
session does not satisfy when native MFA is enrolled.
**Fix:** the (signature-verified, via `getUser`) access-token claims are
inspected: `amr` must contain `passkey`/`webauthn` and `iat` must be after
the challenge creation time. A password session cannot satisfy the check.

### C-6 (Critical) `createClient({headers})` silently ignored; `auth.admin.updateUser` does not exist
Two runtime-fatal API misuses in the original code, both caught by
`deno check`:
- `createClient(url, anon, {headers: {Authorization}})` — supabase-js ignores
  a top-level `headers` option (it belongs under `global`), so the per-user
  client sent no user token and passkey verification always failed.
- `supabase.auth.admin.updateUser(...)` — in supabase-js 2.45.6 the admin
  method is `updateUserById`; the original call would have thrown after the
  token claim, i.e. password reset always 500'd.
**Fix:** `global.headers`, `updateUserById`. Both functions now type-check.

### H-1 (High) Non-atomic password-reset consumption (race + crash window)
Complete checked the token, changed the password, *then* marked the
challenge completed with an unconditional update. Two concurrent completions
could both apply; a crash between password change and marking left the token
reusable (the original code even documented this).
**Fix:** password policy is validated first, then the token is claimed by a
single conditional UPDATE (`claim_password_recovery_reset`, migration 050);
only the winner changes the password. A password-update failure releases the
claim for retry. Final `completed` marking is best-effort because the claim
already enforces single-use.

### H-2 (High) Start-endpoint rate limiter raced and failed open
Read-modify-write via upsert allowed concurrent bypass; on error it returned
"allowed".
**Fix:** atomic `recovery_rate_limit_hit()` RPC; failures now fail closed
with 503.

### H-3 (High) No TOTP replay protection across challenges
`evidence_used_hash` existed but was unused: the same code could be replayed
in a fresh challenge inside its ±1-step window.
**Fix:** `authenticator_factors.last_used_totp_step` (migration 050). The
verify function requires a strictly newer step and consumes it with a
conditional UPDATE. Enrolment verification and disable also consume steps.

### H-4 (High) Authenticator management had no rate limiting
`verify-enroll`/`disable` accepted unlimited code guesses against an
authenticated session.
**Fix:** atomic rate limit (5/15 min per user+action) via the same RPC;
fail-closed.

### M-1 (Medium) Verify did not bind the method to the challenge
A challenge issued for one method could be satisfied with another method's
evidence.
**Fix:** `ch.method !== method` is a counted verification failure.

### M-2 (Medium) Trusted-device recovery could never succeed from the UI
The recovery screen submitted `deviceId: ''` with a freshly generated
timestamp, while the signature (had one existed) would be computed over the
approving device's timestamp. `deviceId` empty always failed server-side as
"unknown device".
**Fix:** real approval flow — `TrustedDeviceService` generates/stores the
device key on-device and computes `HMAC(key, "challengeId:timestamp")`;
Settings → Trusted devices produces the approval payload
`deviceId:timestampMs:signature`; the recovery screen parses and submits
exactly that. Server also now rejects future-dated approvals (only ±60 s
tolerance) instead of treating them as fresh.

### M-3 (Medium) Trusted-device registration required manual key entry; nothing generated keys
The settings screen asked users to type a "device fingerprint" and a
"256-bit key (from Secure Storage)" that no code ever created or stored.
**Fix:** keys are generated with `Random.secure()`, stored in
`flutter_secure_storage` keyed by server device id, deleted on revoke.
Registration also gained a strong-auth gate (AAL2 when native MFA is
enrolled) and a 10-device cap.

### M-4 (Medium) Authenticator settings read the wrong factor store
The screen used Supabase native MFA (`listFactors`) to decide enrolment
state for the custom recovery factor, so an enrolled recovery authenticator
displayed as off and disable operated on a native factor id.
**Fix:** new `authenticator` `list` action (metadata only) +
`AuthRepository.listAuthenticatorFactors()`; screen copy now describes the
recovery factor accurately. Enrol-verify now also replaces any previously
active factor (exactly one active factor enforced server-side).

### M-5 (Medium) Recovery routes unreachable after passkey sign-in
A successful passkey ceremony creates a session, after which the router
redirected `/recover/*` to `/home` (or forced native-MFA/profile setup),
breaking the flow.
**Fix:** `/recover/*` is exempt from the authenticated→home,
profile-setup and needs-MFA redirects.

### M-6 (Medium) Settings screens unreachable
`TrustedDevicesScreen` and `AuthenticatorSettingsScreen` had no route and no
navigation entry.
**Fix:** routes `/settings/trusted-devices`, `/settings/authenticator` plus
Settings tiles.

### M-7 (Medium) Reset token placed in the URL; client password policy mismatched server
Screens navigated to `/recover/new-password?token=…` (token in route/history/
logs), and the client accepted 6-char passwords the server rejects (10 chars,
3 of 4 classes, common-password list).
**Fix:** token stays in `RecoveryProvider` memory only; client validation
mirrors the server policy and the screen shows a strength meter.

### L-1 (Low) Miscellaneous
- Start function passed a third argument to a two-parameter `jsonBody`
  (ignored); removed.
- Verify success marking was unconditional; now a conditional
  `pending→verified` UPDATE so exactly one concurrent verifier wins.
- `randomBase32Secret` modulo mapping is unbiased (256 % 32 = 0); kept in the
  shared module with a comment.
- Malformed base64 signatures in trusted-device verification are caught and
  treated as bad signatures (counted failures), not 500s.
- `flutter analyze` infos in touched files fixed; project analyzes clean.

## Residual risks / accepted limitations

- `amr: "passkey"` is current GoTrue behaviour, not a documented-stable
  claim. The check fails closed; staging must confirm (see setup doc). If
  GoTrue changes the value, recovery via passkey stops working rather than
  becoming insecure — update `password-recovery-verify` when observed.
- Trusted-device approval transport is manual copy/paste (no push). The
  cryptographic check is unchanged; usability/UX risk only.
- The server stores an AES-GCM copy of each trusted-device key (needed for
  server-side verification), so a combined DB + encryption-key compromise
  could forge approvals. Keys should live in Supabase secrets with restricted
  access; consider an asymmetric (public-key) design in a future iteration.
- Owner notification after a reset is audit-logged only; wiring email
  notification is an owner/configuration action (setup doc).
- Rate limits are per-IP/per-identifier/per-user in Postgres, not IP-range
  aware; distributed brute force is mitigated by per-challenge lockout and
  the 10-minute challenge TTL, but a WAF/platform limit is still advisable.
- No live staging/production verification was performed in this change (no
  deployment authorized). See the test report for exactly what was executed.
