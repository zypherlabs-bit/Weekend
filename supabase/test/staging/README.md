# Weekend staging integration suite

Repeatable, synthetic-data integration tests against a **dedicated staging
Supabase project**. Nothing here runs against production.

## Safety model

- The runner never reads `.env` and never falls back to generic `SUPABASE_*`
  variables (on a developer machine those point at production).
- `guard.mjs` requires positive identification: the project ref in
  `STAGING_SUPABASE_URL` must be allowlisted in `STAGING_ALLOWED_PROJECT_REFS`,
  must not be the known production ref, and the anon/service keys must be JWTs
  whose `ref` claim matches the URL.
- `guard.test.mjs` proves that a production URL, a production key, an unknown
  project and missing configuration are all refused. Run it with:
  `node --test supabase/test/staging/guard.test.mjs`.
- Test users are created with a per-run identifier and only those user ids are
  deleted at the end. There is no broad delete statement.

## Required environment (names only)

```
STAGING_SUPABASE_URL
STAGING_SUPABASE_ANON_KEY
STAGING_SUPABASE_SERVICE_ROLE_KEY
STAGING_ALLOWED_PROJECT_REFS     # comma-separated staging ref allowlist
```

Never commit values, never echo them in logs. The runner redacts JWTs and keys
from its output.

## Run

```
node --test supabase/test/staging/guard.test.mjs
node supabase/test/staging/runner.mjs
```

Results are written to `reports/staging/staging_test_results_<runId>.json`.
Exit codes: `2` = environment refused, `1` = checks failed, `0` = all passed.

## Suites

| File | Scope |
|---|---|
| `auth_staging_test.mjs` | sign-in, refresh, sign-out, invalid credentials, concurrent sessions, bans |
| `profile_authorization_test.mjs` | cross-account reads/writes, backend-owned columns |
| `profile_insert_security_test.mjs` | V-05 INSERT least privilege |
| `discovery_staging_test.mjs` | nearby RPC, coordinate privacy, radius, inactive exclusion, pagination |
| `matching_staging_test.mjs` | likes, duplicates, mutual match, forged likes, match/conversation isolation, blocks |
| `messaging_realtime_test.mjs` | send/read authorization over HTTP and Realtime WebSocket |
| `storage_access_test.mjs` | own-folder uploads, traversal, approved-photo signing, block revocation, signed URLs |
| `edge_function_security_test.mjs` | all 10 deployed Edge Functions: unauthenticated + invalid input |
| `account_deletion_staging_test.mjs` | disposable-account deletion, cascade, repeated call, unrelated accounts survive |
| `spatial_ref_sys_security_test.mjs` | V-03: clients cannot read or write the PostGIS table |

## Known residual

Supabase access tokens are stateless JWTs: after sign-out the refresh token is
revoked, but an already-issued access token remains valid until its short
expiry. The same applies to signed storage URLs (3600 s TTL) after a moderation
change or block. The suite asserts refresh-token revocation and signing-time
authorization; the token-TTL residual is documented, not hidden.
