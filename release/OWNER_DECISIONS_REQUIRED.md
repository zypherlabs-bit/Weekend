# Weekend — Owner Decisions & Actions Required

**Date:** 2026-12-20
**Purpose:** Every remaining release blocker is a **production change or
credential decision that only the owner can perform**. This document lists the
exact actions, in dependency order, with the precise inputs required. No
decision is made on the owner's behalf.

## Root cause of the impasse

The single Supabase Management API token in `.env` is **invalid (HTTP 401)**.
Creating storage buckets, deploying Edge Functions, and reading migration
history all require either (a) that token or (b) the Supabase dashboard. Until
the token is rotated, every production change below is blocked regardless of
approval.

## 1. Rotate the Supabase Management API token (blocks almost everything)

- **Where:** Supabase Dashboard → Account → Access Tokens → generate a new
  personal access token (read/write).
- **Record it:** in the local git-ignored `.env` as `SUPABASE_ACCESS_TOKEN=…`
  (never in chat, never committed, never in source).
- **Verify:** `supabase projects list` should return the
  `ocypgybqfushqfzisnvs` project (no 401).

## 2. Create the `profile-photos` storage bucket (CRITICAL)

Exact configuration:

| Property | Value |
|---|---|
| Bucket ID / name | `profile-photos` |
| Public | **No** (private) |
| File size limit | 10 MB (10,485,760 bytes) |
| Allowed MIME | `image/jpeg`, `image/png`, `image/webp` |

Method A (Dashboard): Storage → New bucket → `profile-photos`, toggle Public
OFF, set 10 MB limit and the three MIME types.

Method B (SQL, after token rotation): run the exact statement from
`supabase/migrations/004_storage_policies.sql`:
```sql
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-photos','profile-photos',false,10485760,
        array['image/jpeg','image/png','image/webp'])
on conflict do nothing;
```

Then **confirm the `storage.objects` RLS policies from migration 004 are
present** (they govern per-user-folder upload/read/update/delete). If migration
004 is not in the applied history, the policies must also be applied — owner
approval required (do not apply migrations yourself without explicit approval).

## 3. Deploy the two required Edge Functions (HIGH)

```
supabase functions deploy send-notification
supabase functions deploy account-deletion-web
```

- `account-deletion-web` **must** keep `verify_jwt = false` (it re-authenticates
  with email+password server-side). Do NOT flip it to `true`.
- `account-deletion` (already deployed) keeps `verify_jwt = true`.

Required secrets (set via `supabase secrets set …`, never in files):
- Both functions: `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`.
- `send-notification` additionally needs FCM credentials (see §4).

## 4. FCM / remote push decision (HIGH)

`send-notification` source is complete but will report "FCM is not configured"
until the owner supplies a Firebase service account.

**Option A — enable remote push.** Provide (in a secure channel, never here):
`FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY`. Also: register the
Android app in Firebase (`com.zypherlabs.weekend`), generate
`google-services.json`, apply the `com.google.gms.google-services` plugin, and
rebuild with `WEEKEND_FIREBASE_*` dart-defines so the app can generate a device
token. Update the Play Data Safety form (device identifiers = yes).

**Option B — foreground-only.** Keep the current honest behaviour (alerts while
the app is open). Deploy `send-notification` anyway (it no-ops gracefully), and
declare **Device identifiers = No** in Data Safety.

## 5. Passkey decision (MEDIUM)

`passkey-register` / `passkey-authenticate` are **intentionally retired** and
must NOT be deployed — the app uses Supabase's native WebAuthn API. The real
decision is the **Relying Party domain**:

- Native passkeys require a domain you control (e.g. `weekend.app`) with
  `/.well-known/assetlinks.json` serving this app's SHA-256 cert fingerprint
  (`15b2f91a…c2594`), plus `webauthn_rp_id` set in Supabase Auth settings.
- **Recommendation for this release:** defer passkeys (the app already degrades
  gracefully). If enabling, choose a domain and provide it.

## 6. Account-deletion live test (HIGH)

After §3, run an end-to-end deletion against **one explicitly designated
disposable account**. This is irreversible; only a synthetic account the owner
explicitly authorizes may be deleted. Supply (securely) the disposable
account's email + password.

## 7. Play Console confirmations

- Confirm version code `25` has never been uploaded to any track (v2.9.3=23,
  v2.10.0=24; `25` for v2.10.1 is next, but only if unused).
- Confirm the upload certificate fingerprint matches `15b2f91a…c2594`.

## Required dashboard approvals

- Storage bucket creation (§2).
- Edge Function deployments (§3).
- Auth `webauthn_rp_id` / redirect URL changes (only if passkeys or email
  redirects change) (§5).
- FCM Firebase project registration (§4, Option A).
