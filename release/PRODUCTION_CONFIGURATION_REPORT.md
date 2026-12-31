# Weekend — Production Configuration Report

**Date:** 2026-12-21
**Project:** `ocypgybqfushqfzisnvs` (weekend, Singapore)
**Authorization:** owner-supplied Management API token; owner decisions recorded
(FCM foreground-only, passkeys deferred, apply migrations 039–048).

## Changes applied (all verified live)

### 1. Migrations 039–048 applied (CRITICAL gap closed)

Production `supabase_migrations.schema_migrations` held only 001–028/030–038.
The following were applied in order via `tool/apply_migration_via_api.py` (each
in its own transaction, with CLI-compatible history rows):

```
039 profile_coordinate_column_grants
040 submit_report_target_eligibility
041 auth_user_state_active_bans_only
042 discovery_ban_exclusion
043 profiles_update_column_grants
044 residual_advisor_findings
045 profiles_insert_grants_and_photo_read_scope
046 master_security_remediation
047 deletion_lifecycle
048 remediation_F6R_race_notifications
```

Verified after apply: history count = 47; `deletion_requests`/`deletion_audit`/
`deletion_rate_limits` present; `caller_account_blocked`, `get_my_profile_fields`,
`can_view_profile_media`, `user_wants_notification`, `create_deletion_request`,
`consume_deletion_confirmation`, `mark_deletion_result`, `check_deletion_rate_limit`,
`protect_message_content` all present; `auth_user_state` view now active-bans-only;
`get_nearby_profiles` now excludes banned users.

### 2. Edge Functions

| Function | Action | Result |
|---|---|---|
| `send-notification` | Deployed (new) | ACTIVE v1; auth + authorization verified live |
| `account-deletion-web` | Deployed (new) | ACTIVE v1; `verify_jwt=false`; anti-enumeration + rate-limit verified live |
| `account-deletion` | Redeployed (hardened source) | ACTIVE v4; now uses migration 047 lifecycle + fail-closed storage walk |

Secrets verified present (masked): `SUPABASE_URL`, `SUPABASE_ANON_KEY`,
`SUPABASE_SERVICE_ROLE_KEY`. No `FCM_*` (foreground-only decision).

### 3. Storage bucket `profile-photos` — NO CHANGE REQUIRED

The bucket was **already present** (created 2026-09-20) and correctly configured:
private, 10 MB, `image/jpeg|png|webp`, RLS policies from migration 004 intact.
The prior "bucket missing" blocker was a **false positive** caused by probing with
the anon key (a private bucket is hidden from anon by design).

Verified functional via `tool/probe_photo_upload.py` (synthetic JPEG):
upload 200, `profile_photos` insert 201, read-back `moderation_status=approved`,
`set_primary_profile_photo` 204 (success), `set_profile_photo_order` 200,
`minimum_profile_photos` → 4. Test object cleaned up.

## Live verification evidence

- `tool/authenticated_probe.py`: **28 LIVE / 5 GUARDED / 1 DENIED / 0 FAULT**.
- `account-deletion-web`: OPTIONS 200 · GET 405 (public) · bad-credential `request`
  → generic 401 `Those credentials could not be verified.`
- `send-notification`: no-auth → 401 `Missing authorization header`; authenticated
  non-matched recipient → 403 `Not authorised for this recipient and category`.

## What was deliberately NOT done

- No migration was applied beyond 039–048 (029 held back intentionally).
- No existing table/RLS policy/data was modified; the migrations are the
  repository's own reviewed migrations.
- No account was deleted (the e2e deletion test awaits a disposable account).
- Nothing committed, pushed, or merged; no Play upload; no signing-key change.
