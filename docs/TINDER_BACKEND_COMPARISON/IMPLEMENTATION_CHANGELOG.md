# Implementation Changelog

**Date:** 2026-12-20
**Branch:** `remediation/backend-verification-account-deletion`
**Scope:** Engineering changes made during the Weekend-vs-Tinder backend audit. All changes are forward-only, additive, and verified against the disposable local schema (PostgreSQL 17.11 + PostGIS 3.7 + PostgREST). **Nothing was deployed to production.**

---

## 1. New migration — `supabase/migrations/048_remediation_F6R_race_notifications.sql`

Closes four High (P1) findings and two Medium (P2) residuals. Full rationale is in the migration header.

| # | Fix | Class |
|---|---|---|
| P1-1 | Drop broken `referrals_updated_at` trigger (references non-existent `referrals.updated_at`, which aborted referral crediting and the whole match transaction) | correctness |
| P1-2 | Drop stale duplicate `on_like_insert` trigger (003) — `check_mutual_like` ran twice per like | correctness |
| P1-3 | `notify_on_like` now emits the `new_match` notification for both users when a match is created (was dropped by 028/032) | product |
| P1-4 | `record_like` serialises per-pair writes with an advisory lock; `conversations.match_id` unique index added | race |
| P1-5 | `get_nearby_profiles` rejects banned/deleted callers (F6-R); `get_received_likes` excludes banned likers | security |
| 4b | `check_mutual_like` credits a pending referral for **either** participant (restores 010 behaviour) | product |
| P2-6 | Revoke `TRUNCATE/REFERENCES/TRIGGER` from `authenticated`/`anon`/`public` on all public tables (F12) | hardening |
| P2-7 | Enforce `notify_*` preferences via new `user_wants_notification` helper | product |
| — | Fail-closed `DO` block asserts every 048 invariant | self-check |

## 2. Verification harness updates

- `supabase/test/local/run_local_real_schema.ps1` — replays 047 and 048 (and re-applies them for idempotency); runs the new 048 assertion suite.
- `supabase/test/local/90_summary.sql` — `048` added to required sections.
- `supabase/test/local/65_remediation_048.sql` — **new**; 9 checks covering: stale-trigger removal, unique index + guards, mutual-like match creation, referral crediting when the referee is the liker, `new_match` notification for both users, banned-caller browse rejection, banned-liker exclusion from received likes.

## 3. Documentation

Created `docs/TINDER_BACKEND_COMPARISON/` (10 reports). Updated `docs/SECURITY_RISK_REGISTER.md` to mark F6-R and F12 as FIXED in 048.

## 4. Test result

```
supabase/test/local/run_local_real_schema.ps1
→ LOCAL REAL-SCHEMA SUITE: PASS  (284/284 checks, 0 failed)
   Sections: SEC-01 45, RLS 79, DISCOVERY 23, BLOCKS 22, DELETION 27,
             V-05/V-06 33, 048 9, F-022 21, PRE-FIX 9, AFTER-040 3,
             HARDEN 7, UNMATCH 6
```

## 5. Files changed

| File | Change |
|---|---|
| `supabase/migrations/048_remediation_F6R_race_notifications.sql` | added |
| `supabase/test/local/65_remediation_048.sql` | added |
| `supabase/test/local/run_local_real_schema.ps1` | modified |
| `supabase/test/local/90_summary.sql` | modified |
| `docs/TINDER_BACKEND_COMPARISON/*.md` | added (10) |
| `docs/SECURITY_RISK_REGISTER.md` | modified (F6-R, F12 → FIXED) |

## 6. Commit hash

The final commit hash is reported in the execution report (the hash itself cannot be embedded in the committed changelog without self-reference). Commit message: `fix(backend): close match race, referral crediting, lost match notifications, banned-caller browse (048)`.

## 7. Explicitly NOT done (production-safety constraints)

- No production migration, RLS change, edge-function deploy, or data mutation.
- The public deletion webpage (`account-deletion-web/`, `docs/pages/delete-account.html`) was **not** committed or published.
- The pre-existing uncommitted account-deletion work (migration 047, edge function edits, Flutter auth changes) was **not** committed — it belongs to the owner's in-flight deletion feature.
- PR #7 was not merged; no release/APK/AAB was produced.
