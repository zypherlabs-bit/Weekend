# Weekend — Notification Verification Report

**Date:** 2026-12-21
**Status: DEPLOYED and verified — foreground-only delivery (owner decision).**

## Decision

Owner selected **foreground-only** notifications for this release. No FCM
service account is configured; `send-notification` is deployed and reports the
missing credential honestly rather than pretending to send. Remote push is a
documented deferral, not a defect.

## Deployment

- `send-notification` deployed (ACTIVE v1, 2026-12-21).
- Secrets present (masked): `SUPABASE_URL`, `SUPABASE_ANON_KEY`,
  `SUPABASE_SERVICE_ROLE_KEY`. No `FCM_*` (correct for foreground-only).

## Live verification

| Case | Result |
|---|---|
| Unauthenticated POST → 401 | **PASS** (`Missing authorization header`) |
| Authenticated, non-matched recipient → 403 | **PASS** (`Not authorised for this recipient and category`) |
| Authorization re-derived server-side (match/like/block) | **PASS** (source + live 403 path) |
| Recipient filtering (off / category-off / blocked / no tokens) | Source-verified; independent of caller |
| FCM no-op when unconfigured | Source-verified (`FCM is not configured… BLOCKED`) |

## In-app notifications (separate from push)

The authenticated RPC sweep confirmed: `notification_unread_count` (0),
`get_notifications` (5 rows), `mark_all_notifications_read` (0) all live.

## Owner action (non-blocking)

Set Play Data Safety **"Device identifiers = No"** to match the foreground-only
delivery model. No `google-services.json` / Firebase registration is required
this release.
