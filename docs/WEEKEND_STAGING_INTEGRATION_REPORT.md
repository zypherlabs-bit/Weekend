# Weekend Staging Integration Report

**Product:** Weekend  
**Branch:** `fix/weekend-final-production-readiness`  
**Version:** 2.9.3+23  
**Date:** Tue Dec 08 2026  
**Application ID:** `com.zypherlabs.weekend`  
**Flutter / Dart:** 3.41.9 / 3.11.5  

---

## 1. Execution status

**Staging integration tests: NOT_EXECUTED.**

No staging Supabase project and no disposable staging accounts exist in this environment. Staging credentials or owner access were unavailable, so per the non-negotiable constraints:

- No production credentials were used as a substitute.
- No production users, messages, photographs or personal information were copied into staging.
- No integration area below was executed against a live backend.

Nothing in this report is reported as PASS. Every area is recorded as **NOT_EXECUTED** with the reason, never fabricated as a pass. This is a **blocked** item (BLK-001 in the blocker register).

**Owner action required:** Provision a staging Supabase project and ≥3 disposable test accounts, supply `SUPABASE_URL`/`SUPABASE_ANON_KEY` via `--dart-define`, then execute the suite against staging only. See `docs/WEEKEND_STAGING_SETUP.md`.

---

## 2. Staging prerequisites (not met in this session)

| # | Prerequisite | Owner action | Met? |
|---|--------------|--------------|------|
| P1 | Separate non-production Supabase project (e.g. `weekend-staging`) | Provision project | No |
| P2 | `SUPABASE_URL` + `SUPABASE_ANON_KEY` for staging | Dashboard → Settings → API | No |
| P3 | `SUPABASE_SERVICE_ROLE_KEY` for Edge Functions | Dashboard → Settings → API → Service Role | No |
| P4 | Realtime, Storage, PostGIS enabled | Dashboard / CLI | No |
| P5 | `profile-photos` private bucket (10 MB, jpeg/png/webp) | Migration 004 / Dashboard | No |
| P6 | Auth redirect URLs allow-listed for staging deep links | Dashboard → Auth → URL Configuration | No |
| P7 | ≥3 disposable synthetic accounts (A, B, C) | Sign up through the app | No |

Until P1–P7 are complete, no live integration test can run.

---

## 3. Integration test results by area (all NOT_EXECUTED)

| Area | Test | Status | Evidence | Blocker |
|------|------|--------|----------|---------|
| Authentication | Registration, login, session restore, sign-out, session expiry, invalid credentials | NOT_EXECUTED | No staging backend / accounts | BLK-001 |
| Authentication | MFA (TOTP 2FA) enroll / verify / recovery codes | NOT_EXECUTED | No staging backend / accounts | BLK-001 |
| Authentication | Passkey register / sign-in / list / delete | NOT_EXECUTED | No staging backend / device / Digital Asset Links | BLK-001, BLK-002 |
| Profile | Retrieval, editing, validation, bio/interest/intent updates, prompts, visibility, persistence | NOT_EXECUTED | No staging backend / accounts | BLK-001 |
| Profile photographs | Picker, upload, compression, persistence, preview, reorder, primary, deletion, moderation | NOT_EXECUTED | No staging Storage / accounts | BLK-001 |
| Discovery & Explore | Location query, age/distance/gender/intent/interest filters, empty results, pagination, duplicate prevention, blocked exclusion | NOT_EXECUTED | No staging backend / accounts | BLK-001 |
| Likes & matching | A likes B, B sees incoming like, mutual match, both access match, duplicate prevention, persistence, unmatch | NOT_EXECUTED | No staging accounts | BLK-001 |
| Messaging & Realtime | Conversation, membership, send/receive, realtime delivery, ordering, pagination, offline retry, duplicate-send, unauthorized access, blocked-user, subscription cleanup | NOT_EXECUTED | No staging backend / Realtime | BLK-001 |
| Safety & moderation | Report profile/message, block, unmatch, restricted interactions, moderation status, suspension, age enforcement, photo moderation | NOT_EXECUTED | No staging backend | BLK-001 |
| Account deletion | Initiate, warnings, reauth, Edge Function authorization, data/retention/storage/auth handling, cannot delete another account | NOT_EXECUTED | No disposable staging account (destructive testing not permitted on production) | BLK-001, BLK-006 |
| RLS negative authorization | Account A cannot read Account B's private profile, photos or messages | NOT_EXECUTED | No staging backend / accounts | BLK-001, BLK-007 |

---

## 4. Backend wiring (reviewed statically, not live-tested)

All backend operations documented in `WEEKEND_BACKEND_WIRING_MATRIX.md` are unchanged and reused by the frontend. RLS policies, migrations (001–038 + held 029), Edge Functions, and storage buckets are untouched. Live verification of RLS and negative authorization is **NOT_EXECUTED**.

Per the wiring matrix, the backend files were intentionally NOT changed:
- No changes to `supabase/migrations/` (001–038 + held 029).
- No changes to `supabase/functions/`.
- No changes to RLS policies, storage buckets or table structures.
- Android application ID `com.zypherlabs.weekend` unchanged.

---

## 5. Staging-only regression harness (AUTHORED — not executed)

The gated harness has been written in `test/integration/`. It uses the real
Supabase client and the app's repositories — no mocks, no fixtures. It reads
all credentials from `--dart-define` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`,
`WK_{A,B,C,D}_EMAIL`, `WK_{A,B,C,D}_PASSWORD`, optional
`AUTH_EMAIL_REDIRECT_URL`). Passwords are never printed or committed; only
disposable email addresses and user ids appear in evidence lines.

| Test file | Area | What it proves (when executed) |
|-----------|------|----------------|
| `test/integration/staging_harness.dart` | Shared gating | Skips every test with `NOT_EXECUTED` when staging/accounts are absent; captures account ids at runtime |
| `test/integration/staging_auth_integration_test.dart` | Authentication | Registration, valid/invalid credentials, session restore, sign-out, MFA endpoint |
| `test/integration/staging_profile_integration_test.dart` | Profile | Own profile read, bio/city/intent persistence, raw-coordinate denial, column grants |
| `test/integration/staging_discovery_integration_test.dart` | Discovery | Privacy-safe RPC rows, hard age filter, honest empty result, pagination |
| `test/integration/staging_likes_matches_integration_test.dart` | Likes/matches | Like → incoming like → mutual match visible to both → duplicate absorbed → unmatch |
| `test/integration/staging_messaging_realtime_integration_test.dart` | Messaging/Realtime | Send/receive, ordering, realtime delivery, non-participant isolation |
| `test/integration/staging_safety_integration_test.dart` | Safety | Block/unblock, report, non-participant unmatch refused, blocked exclusion |
| `test/integration/staging_rls_negative_integration_test.dart` | RLS | Both directions: private columns, photos, storage, messages, mutations, RPC ownership |
| `test/integration/staging_account_deletion_integration_test.dart` | Account deletion | D1–D11 including wrong password, cross-account 403, auth/DB/storage/session cleanup |

### 5.1 Verification of the harness itself (executed locally — not a staging pass)

| Check | Command | Actual result |
|-------|---------|---------------|
| Static analysis of the suite | `flutter analyze test/integration` | **PASS** — `No issues found!` |
| Static analysis of app code | `flutter analyze lib` | **PASS** — `No issues found!` |
| Gate behaviour with no credentials | `flutter test test/integration/ --reporter expanded` | **36 tests skipped, 0 passed**, each with reason `NOT_EXECUTED: no staging SUPABASE_URL/SUPABASE_ANON_KEY dart-defines...` |
| Static Python suite | `python -m pytest tests/python -q --no-header -p no:cacheprovider` | **344 passed, 1 skipped, 146 warnings in 334s**. CAVEAT: these test functions *return* a `CheckResult(PASS/FAIL/NOT_VERIFIED)` without asserting (hence `PytestReturnNotNoneWarning`). Pytest's "passed" means the function ran without raising — it is **not** 344 verified checks. Live/device checks are `NOT_VERIFIED` until a real backend/device produces evidence. |

The third check is evidence that the harness **cannot fabricate a pass**: with
no staging backend it registers every test as skipped. A skipped test is
reported as `~` (skipped), never `+` (passed). Adding dart-defines for a
*production* project is prohibited; the gate must be opened only with staging
credentials.

### 5.2 Exact execution command (once staging exists)

Run **only** this folder — do not run the whole `flutter test` suite with
dart-defines, because `test/live_wiring_test.dart` intentionally asserts that
no backend is configured and would fail:

```
flutter test test/integration/ --reporter expanded ^
  --dart-define=SUPABASE_URL=https://<staging-ref>.supabase.co ^
  --dart-define=SUPABASE_ANON_KEY=<staging-anon-key> ^
  --dart-define=WK_A_EMAIL=... --dart-define=WK_A_PASSWORD=... ^
  --dart-define=WK_B_EMAIL=... --dart-define=WK_B_PASSWORD=... ^
  --dart-define=WK_C_EMAIL=... --dart-define=WK_C_PASSWORD=... ^
  --dart-define=WK_D_EMAIL=... --dart-define=WK_D_PASSWORD=... ^
  --dart-define=AUTH_EMAIL_REDIRECT_URL=weekend://auth/callback
```

Capture the `[STAGING-EVIDENCE]` lines plus the flutter test summary as the
live evidence for sections 3, 4 and 6 of this report. Account D is destroyed by
the deletion suite and must be recreated before a re-run.

---

## 6. Production protection (verified)

- Production project: **not created or modified** (no owner action taken on production).
- Production credentials: **not used**; staging-only credentials required.
- Production data: **not touched**; no users, messages, photos or identities copied.
- Application ID `com.zypherlabs.weekend`: **unchanged**.
- Production signing key: **not replaced**.
- No production release published.

Static checks confirm no service-role key reaches the Flutter client (`tests/python/test_supabase_rls.py`, `TestClientCredentials`) and the storage bucket is private (`tests/python/test_supabase_rls.py`, `test_storage_bucket_is_private`).

---

## 7. Conclusion

**Staging integration: BLOCKED_BY_OWNER.** The reproducible staging setup is documented in `docs/WEEKEND_STAGING_SETUP.md`. Execution cannot proceed until the owner provisions a staging project and supplies staging-only credentials. No test area is marked PASS.
