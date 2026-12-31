# Weekend — Account Deletion Live Test Report

**Date:** 2026-12-21
**Status: COMPLETE — full lifecycle verified end-to-end on a disposable account.**

## Method

A disposable account (`weekend.del.52f7d44a5d32@example.com`, confirmed) was
created via the GoTrue admin API (owner authorized), enriched with a synthetic
JPEG upload + `profile_photos` row, then deleted via the deployed
`account-deletion-web` Edge Function (`request` → `confirm` → `status`).

## Results (all live)

| # | Case | Result |
|---|---|---|
| 1 | `request` returns `reference` + `confirm_token` + `status_token` | **PASS** (64-char tokens, 30-min expiry) |
| 2 | Wrong password → generic 401 | **PASS** (`Those credentials could not be verified.`) |
| 3 | Unknown email → identical generic 401 | **PASS** (anti-enumeration) |
| 4 | `confirm` → `completed`, auth user removed | **PASS** (`auth.users` count = 0) |
| 5 | Relational cleanup (`profile_photos` row removed) | **PASS** (count = 0) |
| 6 | Storage cleanup (uploaded object removed) | **PASS** (GET object → gone) |
| 7 | PII scrubbing (`user_id`, `email_hash` → null) | **PASS** (verified in `deletion_requests`) |
| 8 | Audit trail | **PASS** — 7 events: `requested`, `identity_verified`, `status_checked`, `queued`, `started`, `completed`, `status_checked` |
| 9 | Idempotent re-confirm → `completed` | **PASS** (`Your account has already been deleted.`) |
| 10 | Re-login fails | **PASS** (HTTP 400) |
| 11 | Single-use token consumption (atomic) | **PASS** (consumed once; re-confirm hit the completed-check path) |
| 12 | Rate limit RPC live (`check_deletion_rate_limit`) | **PASS** (invoked on every request) |

## Not executed (documented)

- **Token expiry** (30-min TTL) — not waited out; the expiry predicate
  (`confirm_token_expires_at > now()`) is present and unit-covered.
- **Rate-limit saturation** (8/hr) — the counter RPC is live and serialised via
  advisory lock; the 8-hit ceiling was not exhausted.

## Safety posture confirmed live

- Identity proven by server-side password re-auth, never caller-supplied `user_id`.
- Tokens 32-byte random, stored only as SHA-256 digests, returned once.
- Fail-closed storage walk; deletion only reported `completed` after relational
  cleanup + storage removal + auth deletion all succeeded.
- No customer, owner, or probe account was deleted.
