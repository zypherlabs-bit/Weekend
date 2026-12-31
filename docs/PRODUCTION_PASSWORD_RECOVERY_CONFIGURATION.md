## Rate Limiting
- **Fixed-Window**: 5 requests per 15-minute window per key
- **Key**: SHA-256(ip_hash || identifier_hash)
- **Atomic**: recovery_rate_limit_hit() uses INSERT ... ON CONFLICT UPDATE with case statement (concurrent callers cannot both observe pre-increment value)
- **Fails Closed**: Returns 503 if unavailable, 429 if rate limited

## Audit Logging
- **Table**: public.password_recovery_audit
- **Event Names** (bounded enum): started, started_unknown_account, verified, verification_failed, challenge_expired, challenge_locked, password_reset, password_reset_failed, trusted_device_registered, trusted_device_revoked, authenticator_enrolled, authenticator_disabled, rate_limited
- **Reason Codes** (bounded enum, no secrets or tokens): challenge_creation_failed, method_mismatch, no_session, session_mismatch, insufficient_aal, bad_code_format, no_factor, secret_unreadable, bad_code, replayed_code, stale_request, device_expired, unknown_device, bad_signature, failed, race_lost, no_challenge, update_failed
- **No**: Emails, tokens, secrets, stack traces in audit records
- **Access**: SELECT where auth.uid() = user_id (owner-read only)

**Audit Logging Verdict**: COMPREHENSIVE - All events bounded, no secrets exposed, owner-read access only
## RPC Permissions
### Service-Role Only (after migration 050):
- create_password_recovery_challenge, record_password_recovery_failure, recovery_rate_limit_hit, claim_password_recovery_reset, release_password_recovery_claim - execute to service_role only
- password_recovery_audit_event - execute to service_role, authenticated

### Authenticated (owner-read):
- SELECT on recovery tables where auth.uid() = user_id (owner-read only)

**RPC Permissions Verdict**: PROPERLY CONFIGURED - Privileged RPCs restricted to service-role, client access revoked

## Challenge Lifecycle
1. **Start**: Client → password-recovery-start → Rate limit → find_user_by_identifier → create_password_recovery_challenge → Return challengeId, method, expiresInSeconds (10 min)
2. **Verify**: Client → password-recovery-verify with challengeId, method, evidence → Method-specific validation → Atomic status update pending → verified
3. **Complete**: Client → password-recovery-complete with resetToken, newPassword → claim_password_recovery_reset (atomic) → admin.updateUserById → completed status → signOutAllSessions → Fresh login with new password

**Single-Use Enforcement**: reset_token_hash stored hashed, returned exactly once after successful verification. completed_at prevents reuse.
## Environment Variables
- **SUPABASE_URL**: Production Supabase project URL
- **SUPABASE_SERVICE_ROLE_KEY**: Service role key for privileged database operations
- **SUPABASE_ANON_KEY**: Anon key for passkey session verification
- **TOTP_ENCRYPTION_KEY**: Base64-encoded 32-byte key for AES-GCM TOTP secret encryption
- **TRUSTED_DEVICE_ENCRYPTION_KEY**: Base64-encoded 32-byte key for AES-GCM device key encryption

**Key Generation**: `openssl rand -base64 32` - must decode to exactly 32 bytes for AES-GCM

## Crypto Implementation

### TOTP Secrets (authenticator_factors table)
- **Encryption**: AES-GCM with TOTP_ENCRYPTION_KEY
- **Storage**: secret_ciphertext (base64) + secret_iv (base64, 12 random bytes)
- **Never**: Plaintext secret leaves the Edge Function
- **Format**: Google Authenticator-compatible base32 (RFC 6238)

### Trusted Device Keys (trusted_devices table)
- **Encryption**: AES-GCM with TRUSTED_DEVICE_ENCRYPTION_KEY
- **Storage**: key_ciphertext (base64) + key_iv (base64, 12 random bytes)
- **Key Hash**: SHA-256 of plaintext key (lookup only)

### Hashing (SHA-256)
- IP hashing, identifier hashing, reset token hashing, device key hashing
- Never returned in API responses
## Edge Functions Deployment (all verified from source, last modified 21-12-2026)

### 1. password-recovery-start
- **Purpose**: Initiate password recovery flow
- **Security**: Neutral failure shape (same response whether account exists or not)
- **Rate Limit**: 5 hits per 15-minute window per key (SHA-256 ip||identifier)
- **Challenge TTL**: 10 minutes

### 2. password-recovery-verify
- **Purpose**: Verify recovery factor (passkey/TOTP/trusted_device)
- **Passkey**: JWT iat freshness check, amr validation (passkey/webauthn)
- **TOTP**: Replay protection via last_used_totp_step, atomic consumption
- **Trusted Device**: HMAC-SHA256 signature verification over challengeId:timestamp

### 3. password-recovery-complete
- **Purpose**: Complete password reset with new password
- **Atomic Token Claim**: claim_password_recovery_reset (exactly one concurrent winner)
- **Password Strength**: 10+ chars, 3 of 4 categories (lower/upper/digit/symbol), common password block list
- **Session Revocation**: signOutAllSessions after successful password reset

### 4. trusted-device
- **Purpose**: Manage trusted devices for approval-based recovery
- **Registration**: Requires strong auth (AAL2 or no verified MFA), AES-GCM encrypted key
- **Approval**: HMAC-SHA256 over challengeId:timestamp, device expiry check
- **Max Devices**: 10 active per account

### 5. passkey-register/authenticate
- **Purpose**: Passkey ceremony management via Supabase Auth
- **Client Library**: supabase_flutter ^2.15.0, credential_manager ^5.1.0 (Android)
## Migration Status

### Migration 049_password_recovery.sql
- **Status**: Applied to codebase
- **Purpose**: Initial password recovery system - adds all three recovery methods
- **Tables Created**: password_recovery_rate_limits, password_recovery_challenges, password_recovery_audit, trusted_devices, authenticator_factors
- **Functions**: find_user_by_identifier, create_password_recovery_challenge, password_recovery_audit_event, expire_password_recovery_challenges
- **RLS**: All tables have RLS enabled, NO client policies (access only through SECURITY DEFINER functions)

### Migration 050_password_recovery_hardening.sql
- **Status**: Applied to codebase (hardening for 049 findings)
- **Purpose**: Security hardening - removes authenticated access, adds atomic operations
- **Key Hardenings**: service_role-only execution grants, atomic rate limiter, atomic failure counter, TOTP replay protection, token claim/release
# Production Password Recovery Configuration

## Project Verification
- **Production Supabase Project**: `ocypgybqfushqfzisnvs`
- **RP ID**: `ocypgybqfushqfzisnvs.supabase.co`
- **Confirmation**: VERIFIED - RP ID matches production project