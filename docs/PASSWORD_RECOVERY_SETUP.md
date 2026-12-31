# Weekend — Password Recovery Setup (staging)

This change is **not deployed**. Nothing below has been applied to a hosted
project. Follow these steps against an isolated staging Supabase project
with synthetic accounts only. Do not use production credentials or real
customer accounts.

## 0. Prerequisites

- Supabase CLI ≥ 2.x authenticated against the staging project
  (`supabase link --project-ref <staging-ref>`).
- Flutter 3.41.9 / Dart 3.11.5 (repo toolchain).
- `openssl` for key generation.
- For passkeys on Android: a WebAuthn relying-party ID and Digital Asset
  Links published at `https://<rp-id>/.well-known/assetlinks.json` naming
  package `com.zypherlabs.weekend` and the SHA-256 certificate fingerprint
  of the staging signing key. Without this, Android Credential Manager
  refuses passkey ceremonies (pre-existing requirement, unchanged).

## 1. Database migrations

```bash
supabase db push        # applies 049_password_recovery.sql then 050_password_recovery_hardening.sql
```

Verify afterwards (SQL editor, staging):

```sql
-- helpers are service_role-only
select proname, proacl from pg_proc
 where proname in ('create_password_recovery_challenge',
                   'password_recovery_audit_event',
                   'recovery_rate_limit_hit',
                   'record_password_recovery_failure',
                   'claim_password_recovery_reset',
                   'release_password_recovery_claim');
-- no client access to recovery tables
select tablename, policyname from pg_policies
 where tablename like '%password_recovery%' or tablename in ('trusted_devices','authenticator_factors');
-- expect zero rows from pg_policies for those tables (revoked in 050)
```

## 2. Edge Function secrets

Generate two independent 32-byte keys (base64, 44 chars). **Losing or
rotating a key invalidates existing TOTP secrets / trusted-device keys** —
users must re-enrol/re-register.

```bash
openssl rand -base64 32   # TOTP_ENCRYPTION_KEY
openssl rand -base64 32   # TRUSTED_DEVICE_ENCRYPTION_KEY (must differ)

supabase secrets set TOTP_ENCRYPTION_KEY=<value> TRUSTED_DEVICE_ENCRYPTION_KEY=<value>
```

`SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY` are
provided by the platform automatically. The service-role key must never be
put in the Flutter app or any client build.

## 3. Deploy Edge Functions

```bash
supabase functions deploy password-recovery-start password-recovery-verify password-recovery-complete authenticator trusted-device
```

`supabase/config.toml` already sets `verify_jwt=false` for the three
pre-authentication recovery functions and `true` for `authenticator` and
`trusted-device`.

## 4. Supabase Auth configuration (passkeys)

In the staging project: **Authentication → Providers → Passkeys** — enable
passkey authentication and set the WebAuthn relying-party ID. Publish the
assetlinks file (step 0). Existing production passkey settings are untouched
by this change; mirror them, do not change production.

## 5. Smoke tests with synthetic accounts

Create two throwaway accounts (A = victim, B = attacker). On account A:

1. Sign in → Settings → Passkeys: register a passkey.
2. Settings → Authenticator app (recovery): enrol, scan QR with Google
   Authenticator, verify with the first code.
3. Settings → Trusted devices: register this device. Register a second
   device (emulator/other phone) the same way.

Then sign out and, for each method, run Forgot Password with A's email:

- **Passkey:** complete the ceremony → new-password screen → set a new
  password → sign in with it. Repeat once with a passkey belonging to B:
  must be rejected (session mismatch).
- **TOTP:** enter a wrong code 5 times → challenge locks; enter the current
  code from a fresh challenge twice (replay the same code in a second
  challenge within the window) → second use rejected; enter a fresh code →
  succeeds. Try an unknown email → identical neutral response, verification
  always fails.
- **Trusted device:** start recovery on device 1, approve on device 2 via
  Settings → Trusted devices → "Approve a recovery request", paste the
  approval code on device 1 → succeeds. Revoke device 2 on the server side
  (Settings) and retry with a new approval → rejected. Repeat an approval
  after 10 minutes → expired.

Check `password_recovery_audit` for `started`/`verified`/`password_reset`
rows with reason codes only (no emails/secrets), and confirm all other
sessions are signed out after a reset.

## 6. Confirm the passkey AMR claim (important)

`password-recovery-verify` accepts a passkey session only when its JWT
`amr` contains `passkey` (or `webauthn`) and `iat` post-dates the challenge.
This is current GoTrue behaviour but not a documented-stable claim. During
staging smoke testing, if passkey recovery fails closed with
`insufficient_aal`, decode a passkey session's access token payload (staging
only) and confirm the actual `amr` method string, then update the allow-list
in `password-recovery-verify/index.ts`. **Do not** weaken the check to
"any fresh session" — that would let a stolen password satisfy recovery.

## 7. Owner actions before any production deployment

1. Decide on owner notification after a password reset (currently only
   audit-logged). Options: Supabase Auth hook / custom SMTP / transactional
   email provider. Not implemented in the functions.
2. Decide the trusted-device UX: manual code copy/paste is implemented;
   push-based approval (FCM deep link) is a follow-up, not required for the
   cryptographic guarantee.
3. Key management: store `TOTP_ENCRYPTION_KEY` and
   `TRUSTED_DEVICE_ENCRYPTION_KEY` in the project's secret manager with
   restricted access; document rotation = forced re-enrolment.
4. Confirm production Digital Asset Links + RP ID for
   `com.zypherlabs.weekend` (passkey registration depends on it).
5. Run the full staging suite above, plus `flutter test` and the Deno tests
   (see `PASSWORD_RECOVERY_TEST_REPORT.md`), on the exact build to be
   released.
6. Existing email-link reset remains available; decide whether to keep it
   alongside the three-method flow (current behaviour) — no change made here.

## Rollback

- Code: revert the recovery commits; login/registration/deletion are
  untouched by this feature.
- Database: migration 049 ends with rollback statements; migration 050 ends
  with equivalent rollback notes. Dropping the five recovery tables/functions
  fully reverses the schema. **Dropping `authenticator_factors` /
  `trusted_devices` destroys enrolled factors — export first if rollback is
  ever needed after users enrol.**
- Functions: `supabase functions delete <name>` per function.
