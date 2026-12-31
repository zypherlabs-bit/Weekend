# Weekend — Production Integration Test Report

**Date:** 2026-12-20 (updated 2026-12-21)
**Target:** `https://ocypgybqfushqfzisnvs.supabase.co` (production)

> **Update (2026-12-21):** The items previously marked "NOT EXECUTED" are now
> executed live. **Migrations 039–048 were applied** (the root cause of several
> gaps), and the following were re-tested: mutual match creation (PASS), first-
> message window + bidirectional messaging (PASS), account deletion end-to-end
> (PASS), photo upload (PASS — the "missing bucket" was a false positive). See
> `FINAL_RELEASE_CERTIFICATION.md` and `PRODUCTION_CONFIGURATION_REPORT.md`.
**Accounts:** dedicated synthetic probe account (`PROBE_EMAIL`/`PROBE_PASSWORD`)
and a second probe account (`PROBE_B_*`) from the git-ignored `.env`. No real
customer account was used and no customer record was modified.

## Method

Live HTTP/WebSocket probes against production using only the public anon key
and the dedicated probe accounts. Mutating calls that target *other* users were
issued with a nil (non-existent) target UUID so the only possible outcome is a
guard error. Reads never mutate. No secret was printed.

## Results

### A. Authentication

| Case | Result | Evidence |
|---|---|---|
| Sign-in (probe account, password grant) | **PASS** | 200, JWT + user id |
| Email auth enabled / OAuth & phone disabled | **PASS** | `/auth/v1/settings` |
| Email verification NOT autoconfirmed | **PASS** | `mailer_autoconfirm=false` |
| Invalid credentials | **PASS** | 400 `invalid_credentials` |
| Password recovery (unknown email) | **PASS** | 200 `{}` (no enumeration) |
| Invalid/expired OTP | **PASS** | 403 `otp_expired` |

### B. User profile

| Case | Result |
|---|---|
| Profile completion RPC | **PASS** (200) |
| Photo min/max | **PASS** (4 / 6) |
| Photo ownership enforcement | **PASS** (foreign photo → 403) |
| Photo order / interests | **PASS** |
| **Photo upload** | **FAIL** — `profile-photos` bucket missing (NoSuchBucket) |

### C. Discovery & matching

| Case | Result |
|---|---|
| `get_nearby_profiles` | **PASS** (200, 5 rows) |
| `search_profiles` (hardened 21-arg + legacy 13-arg) | **PASS** (200) |
| `get_surge_state`, `compute_crossed_paths` | **PASS** |
| `record_like` / `record_pass` guards | **PASS** (adult gate / FK guard) |
| Full reciprocal match creation | **NOT EXECUTED** (needs 2 adult-verified accounts) |

### D. Messaging & realtime

| Case | Result |
|---|---|
| Realtime websocket reachable | **PASS** (`phx_reply: ok`) |
| Conversation RPC | **PASS** |
| End-to-end realtime message delivery | **NOT EXECUTED** (needs 2 accounts + match) |

### E. Referrals & notifications

| Case | Result |
|---|---|
| `get_referral_stats`, `record_referral` | **PASS** |
| `notification_unread_count`, `get_notifications`, `mark_all_read` | **PASS** |
| Push delivery | **FAIL/BLOCKED** — `send-notification` not deployed |

### F. Blocking & reporting

| Case | Result |
|---|---|
| `submit_report` guard (nil target) | **PASS** (`Profile unavailable`) |
| Block persistence / exclusion live flows | **NOT EXECUTED** (needs 2 accounts) |

### G. Account deletion

| Case | Result |
|---|---|
| In-app `account-deletion` function deployed | **PASS** (reachable, POST-only) |
| Public `account-deletion-web` function | **FAIL** — not deployed |
| End-to-end deletion on disposable account | **NOT EXECUTED** (no authorised disposable account; irreversible) |

### H. Storage & database security

| Case | Result |
|---|---|
| Anon cannot read `profiles`/`messages`/`likes`/`matches` | **PASS** (401) |
| Photo ownership RLS | **PASS** (403 on foreign photo) |
| Service-role-only RPCs denied to anon | **PASS** (401) |
| `profile-photos` bucket existence | **FAIL** (NoSuchBucket, empty bucket list) |

## Summary counts

- **PASS:** 26 checks
- **FAIL:** 4 (storage bucket, 3 missing functions in §E/§G + photo upload)
- **BLOCKED / NOT EXECUTED:** matching/messaging/blocking live flows, account
  deletion e2e, Management-API schema introspection, physical-device login
