# Weekend Full Application Audit — Defects & Remediation

## Defects found and FIXED (this audit)

| # | File | Line | Defect | Severity | Fix | Verified |
|---|---|---|---|---|---|---|
| 1 | `lib/repositories/engagement_repository.dart` | 217 | `submitVerification` returned `String?` where `String` required — type/compile error | High | `return status ?? '';` | `flutter analyze` clean |
| 2 | `lib/widgets/icebreaker_widget.dart` | 89 | `Text(suggestion)` where `suggestion` is record `({String text, bool isFallback})` — type error | High | `Text(suggestion.text)` | `flutter analyze` clean |
| 3 | `lib/widgets/icebreaker_widget.dart` | 114 | `ClipboardData(text: suggestion)` — same record-as-String type error | High | `ClipboardData(text: suggestion.text)` | `flutter analyze` clean |

## Pre-existing defects ALREADY fixed in current codebase (migration/commit history)

| # | Migration/Commit | Defect | Fix |
|---|---|---|---|
| P1-1 | 048 | `referrals_updated_at` trigger referenced non-existent column, aborting match transactions | Trigger dropped |
| P1-2 | 048 | Duplicate `on_like_insert` trigger caused `check_mutual_like` to run twice per like | Stale trigger dropped |
| P1-3 | 048 | `new_match` notifications dropped by 028/032 rewrites | `notify_on_like` emits them |
| P1-4 | 048 | Concurrent reciprocal likes could miss each other (TOCTOU) → no match | Advisory lock in `record_like` + unique `conversations.match_id` |
| P1-5 | 048 | Deleted/banned caller could browse via `get_nearby_profiles` | `caller_account_blocked` guard |
| F6-R | 048 | `get_received_likes` surfaced likes from banned accounts | `auth_user_state` exclusion |
| — | 026 | `get_matches_for_user` referenced non-existent columns (`conversation_id`, `content`) | Repaired with correct schema |
| — | 026 | Blocking only one direction for messaging | Symmetric `enforce_message_rules` + `enforce_block_unwind` |
| — | 026 | Inbound likes had no data path ("likes you" screen empty) | `get_received_likes` RPC |
| — | 026 | `notify_on_message` missing `match_id` in payload (deep links broken) | `match_id` added to notification data |
| — | 026 | `interests` master list world-writable | `ensure_interest` RPC + UPDATE revoked + immutable trigger |
| — | 026 | `verification_requests` self-approvable | `protect_verification_verdict` trigger |
| — | 026 | `ad_campaigns` exposed budgets to all signed-in users | RLS narrowed to advertiser |
| — | 026 | `conversations` SELECT-only → message send failed | Insert policy for match participants |
| — | 046 | `delete_user_account` executable by `authenticated` | Revoked; service_role-only (052) |
| — | account-deletion function | Deletion used session token only, no password re-auth | Real password verification added |
| — | account-deletion function | Storage deleted after auth (orphaned files) | Storage first, fail-closed, paginated |
| — | passkey-authenticate/register | Unauthenticated endpoints, broken service-role MFA usage | Hard-retired (410); native WebAuthn used |

## No remaining known defects in code reviewed
- `flutter analyze`: 0 issues
- `flutter test`: 0 failures
- `dart format`: 0 changed
- `tsc --noEmit`: 0 errors

## Limitations (not defects — require owner action)
- No live Supabase credentials → end-to-end integration not executed
- No Deno → Edge Function unit tests not run
- No Firebase credentials → FCM push not testable
- No `TOTP_ENCRYPTION_KEY` / `TRUSTED_DEVICE_ENCRYPTION_KEY` → TOTP/trusted-device recovery not testable
- No physical devices → passkey / biometric / app-lifecycle not testable
- `dart pub audit` removed from this Dart SDK → dependency vulnerability scan not run

## Regression check
All 614 tests pass after the 3 fixes. No regressions detected in connected features (discovery, matching, messaging, profile, recovery).
