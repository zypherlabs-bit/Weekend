# Account Deletion Test Report — Weekend

**Date:** 2026-12-20 · Branch: `remediation/backend-verification-account-deletion`

Legend: **PASS-L** = passed locally (unit/local DB), **PASS-S** = covered by
staging suite (not executed here), **NOT RUN** = requires deployed isolated
environment + owner authorisation. Destructive tests were **never** run
against production or real accounts.

## Scenario matrix (mission Part 4)

| # | Scenario | Result | Evidence |
|---|---|---|---|
| 1 | Valid deletion request (create after verification) | PASS-L | Local 047 assertion 2 (reference + 64-hex tokens, `identity_verified`) |
| 2 | Invalid email/input | PASS-L (web handler logic) | Generic 401 path; page validation + `node --check` |
| 3 | Unknown account | PASS-L (design) | Identical generic 401; status `not_found` (assertion 7) |
| 4 | Unverified request (no confirm token use) | PASS-L | Consume requires hash match (assertion 3) |
| 5 | Expired verification token | PASS-L | Assertion 9 (expiry forced past, consume rejected) |
| 6 | Reused verification token | PASS-L | Assertion 5 (replay rejected) |
| 7 | Invalid verification token | PASS-L | Assertion 3 |
| 8 | Repeated deletion request | PASS-L | Completed short-circuit in web handler; mobile steps idempotent |
| 9 | Concurrent deletion requests | PASS-L | Atomic `UPDATE…WHERE…RETURNING` consume; advisory-locked rate limiter (assertion 1) |
| 10 | Unauthorised deletion attempt | PASS-L | Anon EXECUTE denied (assertion 10); unauthenticated invoke refused by JWT check (staging suite D4/D5) |
| 11 | Another user's deletion attempt | PASS-S | Staging test D4/D5 (403 guard) — not executed here (no staging config) |
| 12 | Storage deletion | PASS-S / code-reviewed | Staging D8; fail-closed paginated walk in both functions |
| 13 | Profile deletion | PASS-S | Staging D7 (cascade checks) — not executed here |
| 14 | Related-record cleanup | PASS-S | Staging D7 table sweep — not executed here |
| 15 | Message-retention rules | PASS-L (policy) | Messages cascade-delete with account; only counsel-approved safety/legal retention may remain (OA-17) |
| 16 | Moderation-retention rules | PASS-L (policy) | `SET NULL` refs + anonymisation rule documented; period/legal basis pending counsel |
| 17 | Partial failure | PASS-L (state machine) | Forced failures → `failed` + safe reason (assertion 6); storage fail-closed by code inspection |
| 18 | Retry after partial failure | PASS-L (design) | New verified request; idempotent steps; auth `not found` = success |
| 19 | Successful completion | PASS-L | Assertion 8 (`completed`, `completed_at`, identifiers scrubbed) |
| 20 | Auth rejection after completion | PASS-S | Staging D6/D10 (old credentials rejected) — not executed here |

## Suites executed on this branch (2026-12-20)

- **Local DB clean replay (PostgreSQL 17):** migrations 001–047 PASS
  (with repo harness shims), idempotent reapply 039–047 PASS, repo suites
  (security/RLS/discovery/safety/account-deletion) PASS, 047 lifecycle
  assertions PASS (`047_LIFECYCLE_TESTS_OK`).
- **Flutter:** `flutter analyze` clean; `dart format --set-exit-if-changed`
  PASS; `flutter test` **561 passed, 36 skipped** (staging integration
  suites skipped — no `WK_*` config). New: `account_deletion_result_test`
  (6 parser/exception tests), `legal_links_test` (3, recreated).
- **Admin:** typecheck clean; vitest **13 passed**; `next build` OK;
  `npm audit --audit-level=high` 0 vulnerabilities.
- **Node guards:** `node --test` production guard/readiness **22 passed**.
- **Python Play-audit:** 52 passed, 9 skipped, **5 failed** — all five are
  signed-artifact absence in this fresh clone (release APK/AAB + manifest
  dump exist only on the owner’s build machine; no signing key here).
  Recorded as OA-08/OA-18 rebuild actions, not suppressed.
- **Webpage:** HTML ids all present; inline JS `node --check` OK;
  `deletion-config.js` syntax OK; no service-role string in page assets.
- **Live (read-only, 2026-12-16):** probe login + authenticated SELECT OK;
  anon REST denied (42501). No live deletion performed (by rule).

## Not run (requires owner-provided isolated environment)

- Staging destructive suite D1–D11 end-to-end (needs disposable staging
  project + accounts A/B/D, OA-10/OA-11).
- Public webpage against a deployed endpoint (needs deployment, OA-02).
- Mobile deletion on a physical device with a real account (OA-04).
- Deno type-check of Edge Functions (deno binary not installed here;
  functions use the repo-standard Deno APIs — run `deno check` in CI/deploy).

**Verdict: local/unit PASS; live/staging NOT RUN.** Deletion cannot be
marked RESOLVED—VERIFIED until OA-02 deployment + isolated staging run pass.

## 4. Isolated live-like verification readiness (2026-12-20T09:17:54+05:30)

**Result: NOT EXECUTED — BLOCKED.** No disposable staging project, no `WK_*`
configuration, no authorised credentials and no Deno binary are available in
this environment. Every result below is either a local/code-review result or a
staging-suite claim that was **not** executed here; none is a live result.

| E-scenario | Status in this pass | Honest evidence |
|---|---|---|
| Deletion request | LOCAL / CODE | 047 `create_deletion_request`; web `request` action; no live call |
| Identity verification | LOCAL / CODE | Web handler password re-auth via Auth with throwaway client; generic failure |
| Token expiry | LOCAL | Assertion 9 (`confirm_token_expires_at > now()` in `consume_deletion_confirmation`) |
| Single-use token | LOCAL | Atomic `UPDATE … WHERE … RETURNING`; token hash cleared on consume (assertion 5) |
| Request status | LOCAL / CODE | `get_deletion_status` by opaque reference + hashed status token; `not_found` no-enumeration path |
| Rate limiting | LOCAL | `check_deletion_rate_limit` with hashed IP key; staging suite not run |
| Queue processing | LOCAL / CODE | `admin_deletion_request_queue` view, service-role only; no live queue drain executed |
| Storage cleanup | CODE REVIEW | Recursive walk of `${userId}/`; depth > 6 or ≥ 5000 objects is a **failure**, never silent truncation |
| Database cleanup | CODE REVIEW | `delete_user_account` RPC; failure ⇒ `failed`/`cleanup_failed`, never `completed` |
| Auth deletion | CODE REVIEW | `auth.admin.deleteUser`; `not found` treated as success for retry idempotency |
| Retry after failure | LOCAL / DESIGN | Fresh verification + idempotent steps; `failed` state machine; no live retry executed |
| Duplicate requests | LOCAL | Completed requests short-circuit; concurrent confirm blocked by atomic consume |
| Retention exceptions | **NOT IMPLEMENTED AS POLICY** | Only counsel-approved exceptions may survive; exact period/legal basis is OA-17 and was not invented |

**No false success:** source review of `account-deletion-web/index.ts` confirms
`status: 'completed'` is returned only after relational cleanup, storage walk
and Auth deletion all succeed. Storage list/remove errors, over-cap walks and
Auth failures each return HTTP 502 with `status: 'failed'` and a safe reason;
even a finalisation RPC failure returns `failed` rather than claiming success.
This is a **code-level guarantee only** — it has not been observed against a
live-like environment.

**Verdict:** IMPLEMENTED LOCALLY; DEPLOYMENT READY = NO; VERIFIED LIVE = NO.
The environment test in §E is blocked until an isolated staging project and
dedicated disposable test accounts are supplied. Never use real customer
accounts for these destructive tests.
