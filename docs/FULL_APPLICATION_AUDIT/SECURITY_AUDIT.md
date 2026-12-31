# Weekend Full Application Audit — Security Audit

**Verdict: VERIFIED (code-level). Penetration testing and live exploitation not performed (no credentials / no hardware).**

## Secrets management
- ✅ No hardcoded passwords, API keys, or service-role keys in Dart code
- ✅ Supabase URL/anon key via `--dart-define` (`String.fromEnvironment`)
- ✅ Firebase keys via `String.fromEnvironment`
- ✅ Service-role key only in Edge Function environment (`Deno.env.get`)
- ✅ TOTP / trusted-device encryption keys via `Deno.env.get` (not in repo)
- ✅ `.env.example` present; `.env` is gitignored
- ✅ Encryption keys decoded from base64 properly (recovery_crypto.ts fix)

## Authentication
- ✅ Supabase Auth (GoTrue) with email/password + native passkeys (WebAuthn)
- ✅ Email confirmation required (mailer_autoconfirm = false)
- ✅ MFA/TOTP via Supabase native MFA (AAL1 → AAL2 step-up)
- ✅ Recovery codes (server-generated, salted SHA-256, single-use)
- ✅ Session restore via auth stream; AAL1 step-up on cold start
- ✅ Token revocation on sign-out/delete

## Authorization
- ✅ RLS on all tables; `anon`/`authenticated` revoked from privileged objects
- ✅ `SECURITY DEFINER` functions with `search_path = public, pg_temp`
- ✅ `auth.uid()` used server-side; never client-trusted identity
- ✅ Symmetric blocking enforced at DB level (both directions)
- ✅ Conversation membership re-derived server-side in triggers and Edge Functions
- ✅ Admin functions service-role-only

## Input validation
- ✅ Image: decoded+re-encoded (EXIF stripped), max 10MB, max 8000px input / 2048px stored
- ✅ Password policy: 10-128 chars, 3/4 classes, not common
- ✅ Message: 1-2000 chars, trimmed
- ✅ Like note: <=140 chars, no social-media identifiers
- ✅ Report: validated categories, 20/day rate limit, one open per pair
- ✅ Reset token: single-use conditional UPDATE

## Rate limiting
- ✅ Interactions: 200 likes/hour per actor; 150 inbound/hour flood guard
- ✅ Messages: 20/minute per sender
- ✅ Reports: 20/24h per reporter
- ✅ Recovery start: 5/15min per IP+identifier; verify: 30/15min per IP
- ✅ Deletion: 5/3600s per (IP, email/reference)
- ✅ Authenticator: 5/15min per user+action

## Session management
- ✅ Refresh tokens via Supabase GoTrue
- ✅ `signOutAllDevices` (global sign-out)
- ✅ `revoke_user_sessions` RPC (deterministic, migration 051)
- ✅ Device token revoked on sign-out/delete

## Audit logging
- ✅ `deletion_audit` table (event names + safe reason codes)
- ✅ `password_recovery_audit` table
- ✅ Notification centre rows for match/message/safety events

## Known limitations (not defects)
- Phone-only / OAuth-only accounts cannot delete via app (no password credential) → support path (409)
- FCM push not configured (owner credentials required) — function honestly reports "not configured"
- `revoke_user_sessions` degrades to `false` on `insufficient_privilege`

## Not testable locally
- Penetration testing (no live project)
- SQL injection exploitation (parameterized / RPC-only access)
- IDOR verification at runtime
- Privilege escalation testing
- Dependency vulnerability scanning (`dart pub audit` removed from SDK)
