# Weekend — Passkey Verification Report

**Date:** 2026-12-20
**Status: DEFERRED (recommended) — not enabled; native path implemented but RP domain unconfigured.**

## Finding correction

The previous report listed `passkey-register` / `passkey-authenticate` as
"missing Edge Functions". Inspection shows this is **intentional and correct**:

- Both functions are hard-disabled `410 Gone` stubs that document why they are
  wrong: they called the MFA surface on a service-role client (which has no
  session), had no `authenticate()` binding, and had no client caller.
- Weekend uses Supabase's **native WebAuthn API**
  (`client.auth.passkey.register()/.authenticate()`) via
  `lib/services/passkey_service.dart` and `lib/repositories/auth_repository.dart`,
  which keeps the entire ceremony inside GoTrue — no custom endpoint is needed.

So these functions must be **deleted from the deployed project**, not deployed.

## Native passkey implementation review (Flutter)

- `PasskeyService` handles Android Credential Manager init (fixing the
  `CredentialManagerPlatform.instance has not been initialized` defect).
- `userVerification` forced to `required` (rejects GoTrue's weaker `preferred`).
- Credential-manager error codes are mapped to safe user-facing text; no raw
  driver strings reach the UI.
- No credential → failure (never a fake success); only a server-issued session
  counts as authenticated.
- Passkey-only fetch options (no password/Google-ID downgrade).

## Blocking issue: Relying Party ID

Android Credential Manager requires the RP to be associated with the app via
Digital Asset Links. The current RP ID derives from `SUPABASE_URL` →
`ocypgybqfushqfzisnvs.supabase.co`, which **cannot** serve
`/.well-known/assetlinks.json`. Therefore native passkeys cannot complete in
production until:

1. A controlled domain is chosen (e.g. `weekend.app`).
2. `webauthn_rp_id` is set in Supabase Auth settings.
3. `/.well-known/assetlinks.json` serves this app's package
   (`com.zypherlabs.weekend`) + SHA-256 `15b2f91a…c2594`.
4. The build's `PASSKEY_RP_ID` is set to that domain.

## Recommendation

**Defer passkeys for this release.** The app already degrades gracefully
("Passkeys are not supported on this device" / "could not be completed"). Do
not advertise passkeys as working. Record as an explicitly deferred feature,
not a pass.

## Result

- Retired functions: **do not deploy** (cleanup: delete from deployed project).
- Native implementation: **complete in code, not functional without an RP domain**.
- Feature status: **DEFERRED** pending owner domain decision (§5 of
  `OWNER_DECISIONS_REQUIRED.md`).
