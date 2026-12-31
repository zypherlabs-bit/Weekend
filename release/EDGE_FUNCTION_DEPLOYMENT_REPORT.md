# Weekend — Edge Function Deployment Report

**Date:** 2026-12-20 (superseded 2026-12-21)
**Status: RESOLVED — functions deployed and live-verified.**

> **Update (2026-12-21):** `send-notification` (v1) and `account-deletion-web`
> (v1) were deployed with a valid Management API token; `account-deletion` was
> redeployed from the hardened source (now v4). `account-deletion-web` is public
> (`verify_jwt=false`, confirmed: GET → 405 not 401) with working anti-enumeration
> (generic 401) and rate-limit RPC. `send-notification` requires auth (401 without
> token) and rejects non-matched recipients (403). Secrets `SUPABASE_URL`,
> `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` present; no FCM (foreground-only
> decision). The retired passkey functions were not deployed. See
> `PRODUCTION_CONFIGURATION_REPORT.md`.

## Deployment state (live-verified via `/functions/v1/<name>`)

| Function | Deployed? | Verdict |
|---|---|---|
| `serve-ad` | Yes | 401 (auth required) |
| `account-deletion` | Yes | POST-only (correct) |
| `get-photo-urls` | Yes | 405 POST required |
| `photo-verification` | Yes | 500 on GET (POST-only, expects JSON) |
| `date-ideas` | Yes | 200 (working) |
| `translate-message` | Yes | 401 (auth required) |
| `icebreaker` | Yes | 401 (auth required) |
| `send-notification` | **No** | 404 NOT_FOUND |
| `account-deletion-web` | **No** | 404 NOT_FOUND |
| `passkey-register` | **No** | 404 NOT_FOUND — intentionally retired (do not deploy) |
| `passkey-authenticate` | **No** | 404 NOT_FOUND — intentionally retired (do not deploy) |

## `send-notification` — review (source complete)

- POST-only, `Authorization: Bearer` required; caller identity from JWT (never
  body).
- Server-side authorization re-derives the relationship from the DB for every
  category (match/like/plan/block); `general` is self-only. Unknown/unauthorized
  category+recipient → 403, nothing sent.
- Independent recipient filters: notifications-off, per-category-off, blocked
  caller, no tokens → `skipped` (200).
- FCM HTTP v1 with a service-account OAuth token (RS256 via WebCrypto); stale
  tokens (`UNREGISTERED`/`INVALID_ARGUMENT`) are deleted.
- Payload is data-only and carries no message text/photo/coordinates.
- Without `FCM_*` credentials it returns a documented "not configured" result
  (never pretends to send, never leaks a secret).

**Required env:** `SUPABASE_URL`, `SUPABASE_ANON_KEY`,
`SUPABASE_SERVICE_ROLE_KEY`, `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`,
`FCM_PRIVATE_KEY`.

## `account-deletion-web` — review (source complete)

- Public (`verify_jwt = false`, CORS `*`), POST-only, actions
  `request` / `confirm` / `status`.
- `request`: server-side password sign-in via a throwaway anon client, immediate
  sign-out, generic 401 for unknown email/wrong password (no enumeration);
  minted token is a SHA-256 digest at rest (migration 047).
- `confirm`: idempotent completed-check, atomic single-use token consumption,
  then `delete_user_account` → storage walk (fail-closed) → `auth.admin.deleteUser`
  (idempotent) → `mark_deletion_result`.
- `status`: hashed status token; `not_found` for any bad reference/token.
- Rate-limited 8/hr per hashed (IP|subject|action).

**Required env:** `SUPABASE_URL`, `SUPABASE_ANON_KEY`,
`SUPABASE_SERVICE_ROLE_KEY`.

**JWT design preserved:** `config.toml` / `config.example.toml` keep
`[functions.account-deletion-web] verify_jwt = false` and
`[functions.account-deletion] verify_jwt = true`. The web endpoint is public
only because it re-authenticates with credentials server-side; this must not be
changed to `true`, which would break the public page, nor left misconfigured.

## `passkey-register` / `passkey-authenticate` — retired

Both are hard `410 Gone` stubs documenting the correct replacement
(`client.auth.passkey.register()/.authenticate()`). They must **not** be
deployed; they should be deleted from the deployed project during cleanup.

## Deployment plan (owner approval required)

```bash
supabase functions deploy send-notification
supabase functions deploy account-deletion-web
# secrets (never in files):
supabase secrets set SUPABASE_URL=… SUPABASE_ANON_KEY=… SUPABASE_SERVICE_ROLE_KEY=…
# send-notification additionally:
supabase secrets set FCM_PROJECT_ID=… FCM_CLIENT_EMAIL=… FCM_PRIVATE_KEY=…
```

## Result

**BLOCKED.** No deployment was performed (no valid Management API token, no
owner approval). Function sources are verified complete and secure.
