# Phase K — Authentication Verification (AUTH-01)

**Status: BLOCKED** on a live staging project and an owner-controlled email domain.

## What can be verified locally

| Item | Result |
|---|---|
| Guest entry hidden by default (`GUEST_MODE_ENABLED=false`) | Verified in code and on the emulator — no guest button on the onboarding screen |
| Guest entry regression test | `test/onboarding_guest_entry_test.dart` passes in the 543-test suite |
| Anonymous auth not enabled | No anonymous sign-in configuration exists in the repository |

## What could not be verified

Registration, email delivery, verification links, login, password recovery,
session renewal and logout against a real GoTrue instance require:

1. A staging Supabase project with Auth enabled.
2. An owner-controlled email domain with SMTP (sender identity, SPF, DKIM, DMARC).
3. Redirect URLs allow-listed for the staging deep link.

The previous Phase J blocker (GoTrue email/MX configuration) is unchanged. No
email domain has been provided, and no claim of verified email authentication
is made.

## Security notes

- Enabling guest/anonymous authentication without abuse protection is not
  recommended and was not done.
- Passkeys and MFA need explicit staging configuration; they are out of scope
  until a project exists.

## Owner action required

Provide a staging project and a test mail domain, then the checklist is:
register → receive email → confirm → login → refresh session → recover
password → logout → confirm the old session is invalid.
