# Security Architecture — Weekend

**Date:** 2026-12-14 · Companion: `SECURITY_RISK_REGISTER.md`, `DATABASE_SECURITY_AUDIT.md`, `API_SECURITY_AUDIT.md`, `ANDROID_SECURITY_AUDIT.md`.

## Trust boundaries

1. **Untrusted client** (Flutter app, any clone with the public anon key) — authentication and authorization are *never* enforced client-side. The anon key is a public identifier, not a credential.
2. **Supabase platform** (PostgREST + GoTrue + Storage + Realtime) — RLS, column grants, RPC ownership (`assert_self`), storage policies are the enforcement layer.
3. **Edge Functions** (Deno) — caller JWT verified first; service-role used only *after* re-deriving relationships/ownership from the database (send-notification, get-photo-urls) or explicit ownership checks (translate-message 046, photo-verification 046, account-deletion password re-auth).
4. **Admin app** (Next.js, server-only) — no service-role key anywhere; its own scrypt+TOTP accounts, signed sessions revalidated against the live roster, JSON-file stores, audit JSONL.
5. **CI/CD** — least-privilege workflow tokens; secrets only in protected environments; actions SHA-pinned; production deploys manual + typed-APPLY.

## Identity & session security

- Email/password (GoTrue), email confirmation, password recovery with dedicated routing, AAL2 TOTP step-up enforced on *every* adoption path incl. cold start (FL-02 fix).
- Passkeys: Supabase WebAuthn (`userVerification: 'required'`); retired custom endpoints return 410. Production requires a correct RP ID + `assetlinks.json` (release CI hard-fails without RP ID). *Ops prerequisite, not code.*
- Biometric app-lock is a *local* convenience gate only; disabling it requires the same authentication (FL-01). It never substitutes for server auth.
- Sessions: GoTrue-managed; sign-out revokes device push registration (046 DELETE policy) and clears local state. Admin sessions: HS256, `__Host-` prefix in prod, HttpOnly+Secure+SameSite=Strict, 8h TTL, role revalidated per read, logout revokes `jti`.

## Data-layer security (summary; detail in DATABASE_SECURITY_AUDIT.md)

- RLS on every table; deny-by-default tables (moderation, rate-limit registries) have no client policies.
- Least-privilege column grants: coordinates unselectable (039); profiles INSERT/UPDATE editable-columns-only (043/045); DOB/referral SELECT revoked (046, own values via self-scoped RPC).
- SECURITY DEFINER functions: `search_path` pinned (`public, pg_temp`), EXECUTE revoked from anon/PUBLIC except explicit client RPCs for `authenticated`.
- Business rules live in RPCs/triggers; direct table writes that bypassed them are revoked (046) — the shipped client already used the RPCs.
- Banned/deleted **callers** blocked on likes/messages (triggers) and search surfaces (046); residual `get_nearby_profiles` tracked F6-R.

## File/photo security

Uploads are decoded and re-encoded to JPEG at the repository boundary (EXIF/GPS stripped, dimension/size caps), stored in a **private** bucket under `<user_id>/…`, registered with owner-bound `storage_path` (046 trigger + unique index + folder-checked storage policy). Reads require approved + owner visible (active, not deleted/banned, not blocked) — via signed URLs minted by `get-photo-urls` (JWT-first, per-row state/block/prefix checks) or the equivalent storage policy. AI verdicts are risk signals routed to `verification_requests`; a rejected verdict now also flips the photo to `rejected` visibility-off (046 pass). *No automatic account bans from classifier output exist in code; human review path is the moderation queue.*

## Location & privacy

Raw coordinates are never returned by RPCs (distance only); stored client-side writes are rounded to a 2 km grid + geohash bucket; displayed distances are coarse buckets (`Nearby`/whole km/5 km steps); `last_active_at` only leaves the API with owner consent (`show_online_now`); DOB never leaves the database except to its owner via self-scoped RPC. Residual: RPCs still return `distance_km` at 0.1 km precision to the *caller* (display-coarsened client-side) — tracked in register.

## Messaging

Conversation membership enforced by RLS + INSERT policy + block triggers; sender identity from JWT (`auth.uid()`), client-supplied sender ids are rejected by policy; delivered text is immutable for clients (046 grant scope + trigger); translations persist only for participants (F2 fix); payloads in notifications carry no message body (`NotificationVisibility.private`).

## Supply chain & operations

Action SHAs pinned; Supabase CLI pinned; PostgREST checksum verified; Gradle wrapper checksum pinned; Guava GHSA constraint; admin `npm audit` gate in CI; SBOM generated from lockfiles (version from pubspec). Residuals: format/Python CI gaps (W6-R), environment-protection settings verification (W7).

## Explicit non-claims

The app is **not** immune to reverse engineering (anon key is public by design; all sensitive enforcement is server-side), **not** DDoS-proof (per-user edge rate limits residual F14-R), and does **not** provide end-to-end encryption (server can read message content; no such claim is made in store/legal copy — see `PRIVACY_AND_COMPLIANCE.md`).
