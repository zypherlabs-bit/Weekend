# Weekend — Password Recovery Test Report

Environment: Windows workstation, Flutter 3.41.9 / Dart 3.11.5, Node
v26.13.0, Deno 2.9.9 (via `npx deno`). Branch:
`remediation/backend-verification-account-deletion`, on top of the
pre-existing uncommitted recovery work found in the tree (preserved; see
security audit). **No staging or production environment was used** — there
is no Docker/Postgres available locally, and no deployment was authorized.
Anything requiring a live Supabase project is listed as *not executed*.

## Executed

### Flutter analysis

```
flutter analyze
→ No issues found!
```

### Flutter tests (full suite)

```
flutter test
→ 00:… +606 ~36: All tests passed!   (606 passed, 36 skipped, 0 failed)
```

Recovery-specific results within/around that run:

| File | Result |
|---|---|
| `test/recovery_provider_test.dart` (pre-existing) | 26/26 pass. Six were failing before this change (missing mock stubs in the `completePasswordReset`/`cancel` tests; two expectations contradicted the notifier's documented "surface the backend message verbatim" behaviour). Fixed the tests; no production behaviour changed for them. |
| `test/trusted_device_service_test.dart` (new) | 5/5 pass: key generation (32-byte distinct keys), fingerprint stability, HMAC approval with the stored on-device key verified against an independently recomputed signature, no-key cannot approve, malformed-payload rejection. Secure storage is mocked in-memory. |
| `test/password_recovery_screens_test.dart` (new) | 4/4 pass: forgot-password screen shows all three methods; new-password screen enforces the server-aligned policy (10+ chars) client-side and refuses to proceed without a backend token; confirm-mismatch validation; strength meter/policy helper. |
| Full suite (`flutter test`) | 606 passed, 36 skipped, 0 failed — no regressions in existing login/registration/deletion-era tests. |

Covered by the above (client-side): successful/failed/rate-limited
start+verify state transitions for all three methods, cancellation clearing
sensitive state, no-token no-op paths, password policy + strength feedback,
trusted-device payload signing/parsing. Widget tests use a mock repository;
no network, no real accounts.

### Edge Function unit tests (Deno)

```
npx deno test supabase/functions/_shared/recovery_crypto_test.ts
→ ok | 7 passed | 0 failed
```

- Base32 decoding of the RFC 6238 test secret.
- TOTP vectors at t = 59, 1111111109, 1111111111, 1234567890, 2000000000,
  20000000000 (SHA-1, 6-digit truncation). **Note:** three constants in the
  first draft of this test were misremembered; expected values were recomputed
  with an independent Python `hmac`/`hashlib` implementation, which agreed
  with the TypeScript implementation on every vector. The test now uses the
  verified values.
- ±1-step candidate generation and ordering.
- Secret generation uniqueness/format.
- AES-GCM round-trip with a base64 32-byte key; tampered ciphertext rejected.
- Key import rejects non-base64 and wrong-length keys (the original bug).
- Constant-time compare.

### Edge Function type checking (Deno)

```
npx deno check supabase/functions/password-recovery-start/index.ts \
               supabase/functions/password-recovery-verify/index.ts \
               supabase/functions/password-recovery-complete/index.ts \
               supabase/functions/authenticator/index.ts \
               supabase/functions/trusted-device/index.ts \
               supabase/functions/_shared/recovery_crypto.ts
→ clean (no errors)
```

This surfaced and fixed two runtime-fatal API misuses in the pre-existing
code (`createClient({headers})` instead of `global.headers`, and nonexistent
`auth.admin.updateUser` instead of `updateUserById`). For comparison, the
pre-existing committed `account-deletion` function still fails `deno check`
under current supabase-js types (53 generic-typing errors of a class fixed
here) — that file was not modified by this change.

### SQL validation

Migrations 049 and 050 both parse cleanly with `pglast` (PostgreSQL grammar):
049 → 45 statements OK, 050 → 23 statements OK. This validates syntax only —
**not** semantics against a live database (no Docker/Postgres available).

## Not executed (require staging; see setup doc)

The following were **not** run and must not be reported as passed:

- `supabase db push` / migration replay against a real Postgres, RLS
  behaviour tests, and the atomic-RPC race behaviour under live concurrency.
- End-to-end passkey ceremony on a real Android device (including confirming
  GoTrue's `amr=passkey` claim and Digital Asset Links for
  `com.zypherlabs.weekend`).
- End-to-end trusted-device approval between two real devices and TOTP
  verification against Google Authenticator / Authy / Microsoft Authenticator,
  including cross-challenge replay, lockout after 5 failures, expiry, and
  session revocation after reset.
- Account-enumeration response-timing/shape checks against a live project.
- The repo's staging suites under `supabase/test/staging/` (they target a
  deployed staging project).

## Scenario coverage map (design intent vs. evidence)

| Required scenario | Evidence |
|---|---|
| Successful passkey recovery | Client state machine tested; server `amr`/`iat` logic type-checked. Live ceremony **not executed**. |
| Invalid passkey signature / unregistered passkey | Server relies on GoTrue WebAuthn verification + session-user binding; **not executed live**. |
| Expired/replayed passkey challenge | Challenge TTL + `iat` after `created_at` + atomic `pending→verified` (code-reviewed, SQL parsed). Live replay **not executed**. |
| Successful trusted-device approval | HMAC signing/parsing tested incl. independent signature recomputation; server verification type-checked. Live two-device flow **not executed**. |
| Untrusted/revoked/expired device rejection | Server queries `is_active`, `revoked_at`, `expires_at` (code-reviewed). **Not executed live.** |
| Successful TOTP (Google Authenticator compatible) | RFC-vector unit tests pass; provisioning URI format standard. Live app scan **not executed**. |
| Invalid/expired TOTP | Unit vectors + ±1-step logic tested. Live **not executed**. |
| TOTP replay protection | Step-consumption logic in shared/verify code (reviewed + type-checked). Live **not executed**. |
| OTP brute-force protection | Atomic lockout RPC (SQL parsed); authenticator endpoints rate-limited. Live **not executed**. |
| Password update authorization | Complete function claims token atomically before Admin API update; type-checked. Live **not executed**. |
| Password policy enforcement | Server policy + client mirror tested (widget/unit). |
| Account enumeration protection | Neutral responses by construction (code-reviewed). Live timing **not executed**. |
| Session revocation | Best-effort `signOutAllSessions` feature-detect + GoTrue password-change revocation. Live **not executed**. |
| Concurrent recovery attempts | Conditional UPDATEs for verify/claim/rate-limit/step consumption (SQL parsed). Live race **not executed**. |
| Cancellation and retry | Provider `cancel()` tested; claim release on update failure (code-reviewed). |

## Verdict

Implementation complete with all locally-runnable gates green
(`flutter analyze` clean, 606 Flutter tests pass, 7 Deno tests pass,
Edge Functions type-check clean, migrations parse). **Not production-ready
yet**: staging deployment and the live checks above are outstanding owner
actions (`PASSWORD_RECOVERY_SETUP.md` steps 5–7). Do not deploy to
production on the basis of this report alone.
