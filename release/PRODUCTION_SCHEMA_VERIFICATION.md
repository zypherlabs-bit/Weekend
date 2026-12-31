# Weekend — Production Schema Verification (completed via Management API)

**Date:** 2026-12-21
**Method:** Supabase Management API `POST /v1/projects/ocypgybqfushqfzisnvs/database/query`
(valid token supplied by owner; token never printed).

## Migration history in production

`supabase_migrations.schema_migrations` contains **37 rows: 001–028 and 030–038**
(029 intentionally held back; see `supabase/migrations-held/`).

**Migrations 039–048 are NOT recorded as applied in production.**

| Migration | Unique marker | Live check | Verdict |
|---|---|---|---|
| 039 profile_coordinate_column_grants | column grants | (grants; not recorded) | **MISSING** |
| 040 submit_report_target_eligibility | `submit_report` target rules | (not recorded) | **MISSING** |
| 041 auth_user_state_active_bans_only | `auth_user_state` view = active bans only | View still `WHERE deleted_at IS NOT NULL OR banned_until IS NOT NULL` | **MISSING (old view live)** |
| 042 discovery_ban_exclusion | `get_nearby_profiles` calls `caller_account_blocked` | Function body has no `caller_account_blocked`/`ban` | **MISSING** |
| 043 profiles_update_column_grants | column grants | (grants; not recorded) | **MISSING** |
| 044 residual_advisor_findings | `profile_requirements` RLS | (not recorded) | **MISSING** |
| 045 profiles_insert_grants_and_photo_read_scope | `can_view_profile_media()` | Function absent | **MISSING** |
| 046 master_security_remediation | `caller_account_blocked`, `get_my_profile_fields`, `enforce_photo_path_ownership`, `protect_message_content`, `reject_blocked_caller_write`, `protect_notification_content` | All absent | **MISSING** |
| 047 deletion_lifecycle | `deletion_requests`, `deletion_audit`, `deletion_rate_limits` + 7 lifecycle RPCs | All tables/`create_deletion_request`/`consume_deletion_confirmation`/`get_deletion_status`/`mark_deletion_result`/`check_deletion_rate_limit` absent | **MISSING** |
| 048 remediation_F6R_race_notifications | `user_wants_notification` | Absent | **MISSING** |

## Security impact of the gap

- **041 missing** → `auth_user_state` still treats **deleted** accounts as a live
  "state", and non-active bans are not filtered. Privacy/safety defect.
- **042 missing** → banned users are **not excluded from discovery**.
- **045 missing** → photo read-scope gate (`can_view_profile_media`) absent.
- **046 missing** → the entire "master security remediation" layer (banned-caller
  write rejection, message/notification content protection, photo-path ownership
  trigger, referral-code generation, support-ticket validation) is absent.
- **048 missing** → match-creation race, lost-match notifications, and
  banned-caller browse fixes absent; `notify_on_like`/`notify_on_message` are the
  pre-048 versions.

## Reconciliation with prior reports

The earlier `PRODUCTION_SCHEMA_VERIFICATION.md` marked 028/048 "APPLIED" from
PostgREST RPC-signature probes. Those probes matched functions that were created
by migrations **≤038** (e.g. `search_profiles` 21-arg from 022; `record_like`
from 026/032/038; `get_nearby_profiles` 9-arg from 038). They did **not** detect
the 046/048 replacements, because the probes did not inspect function bodies.
This document supersedes that conclusion: **the production schema is 10
migrations behind the application code.**

## What was NOT changed

- No migration was applied (039–048 remain absent).
- No table, RLS policy, trigger, index, grant, or function was modified.
- No customer data was touched.

## Required remediation (owner approval required)

Apply migrations **039–048** to production in order (skip held-back 029). The
application code (v2.10.1) and the two pending Edge Functions depend on them:

- `account-deletion-web` **requires** 047 (its lifecycle RPCs).
- `send-notification` **requires** 037 + 048 (`user_wants_notification`,
  `notify_on_message`).
- App security/privacy fixes require 041, 042, 045, 046.

Mechanism: `tool/apply_migration_via_api.py` (records CLI-compatible history rows
in one transaction per migration, refuses already-recorded versions).
