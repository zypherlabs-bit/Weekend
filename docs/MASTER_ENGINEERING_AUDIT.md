# Master Engineering Audit — Weekend

**Date:** 2026-12-14, verification addendum 2026-12-15 · **Branch:** `release/staging-live-verification-v2.10.0` · **Head audited:** `b5ab6a8c8e6a138ce1c1e064b0d648fadcd93ba4`; verification commit `6377f745d7dc34f217016c0576dc941ffb5ef9f9` (PR #7) · **App:** Weekend 2.10.0+24, `com.zypherlabs.weekend`, Flutter 3.41.9 / Dart 3.11.5, Supabase (PostgreSQL 17 + PostGIS + Edge Functions), Next.js admin.

**2026-12-15 addendum:** the authoritative blocker-by-blocker closure record is
`docs/BLOCKER_CLOSURE_REPORT.md`. It records eight genuine defects fixed in the
verification harness, the offline EXT-03 preflight tooling, live HTTP checks of
the public policy pages, and the honest gate decisions. The Python suite row
below has been corrected: the old "336 passed / 0 failed" figure was inflated
because returned `FAIL` results were silently counted as passes.

This is the consolidated, evidence-backed audit for the 2026-12 master
engineering pass. It supersedes the fragmented certification layer
(contradictory GO/NO-GO documents are listed in §7). Companion documents:
`SECURITY_RISK_REGISTER.md` (risk view), `PRODUCTION_READINESS_MATRIX.md`
(gate view), `REMEDIATION_TRACKER.md` (work view). Per-finding detail lives
in `DATABASE_SECURITY_AUDIT.md`, `API_SECURITY_AUDIT.md`,
`ANDROID_SECURITY_AUDIT.md`, `PRIVACY_AND_COMPLIANCE.md`,
`PERFORMANCE_REPORT.md`.

## 1. Verified baseline (reproduced this session)

| Check | Result | Evidence |
|---|---|---|
| `flutter analyze` | No issues | local run, 2026-12-14 |
| `flutter test` | **552 passed, 36 skipped, 0 failed** (36 = staging integration, skipped by design without staging defines) | local run |
| Admin `npm run verify` (typecheck + Vitest + Next build) | PASS (typecheck clean, **13 tests** incl. 4 new, build passes) | local run |
| Admin `npm audit --audit-level=high` | 0 vulnerabilities | local run |
| DB local real-schema suite (PG17+PostGIS, migrations 001–046, idempotent re-apply, 275 SQL checks) | **PASS** | local disposable cluster, trust auth, port 55433; CI `db-security` runs the same runner |
| Edge Functions `deno check` (all 10) | PASS | Deno 2.9.9 |
| Python `pytest tests/python` | **328 passed, 26 skipped (explicit NOT VERIFIED), 1 genuine FAIL** (EXT-08 release checksum) | local run 2026-12-15; FAIL/NOT VERIFIED now enforced by conftest hooks (previously reported as passes); suite is NOT in CI — see W3-note in tracker |
| Staging/production guard + EXT-03 readiness tests | **36/36 pass** | `node --test` (12 new tests wired into CI admin job) |
| Secret scan (tracked files) | No real credentials; hits are synthetic test passwords/dummy harness secrets | scripted scan 2026-12-14 |

## 2. Architecture (as found)

- **Client:** Riverpod + GoRouter. `lib/features/` (screens), `lib/repositories/` (data), `lib/services/`, `lib/models/`, `lib/widgets/` + `lib/core/` (design-system rebuild). Known debt: `weekend_provider.dart` (~1200 lines) and `models.dart` (~1566 lines) are god objects; several features instantiate repositories directly (FL-16, accepted debt).
- **Backend:** Supabase Postgres with RLS on every application table, column-scoped grants (039/043/045/046), SECURITY DEFINER RPCs with `assert_self` + pinned `search_path` (024/038), private `profile-photos` storage bucket (045/046), 10 Edge Functions.
- **Admin:** Next.js (server-only secrets, scrypt + mandatory TOTP, signed HttpOnly sessions, JSON-file stores, audit JSONL). No SQL client; no service-role key in the admin app.
- **CI/CD:** `ci.yml` (Flutter + admin + real-schema DB suite), `staging.yml` (manual, environment-protected, fail-closed guards), `production-deploy.yml` (manual, typed-APPLY, backup<24h attestation), `release.yml` (tag-triggered, production-environment, signing-secret gated).

## 3. Findings fixed this session (code-verified)

### Critical/High external gate blockers — NOT fixable from this environment (see §6)

### High — fixed

| ID | Finding | Fix | Evidence |
|---|---|---|---|
| FL-01 | App-lock could be disabled from the lock screen with no authentication (`biometric_lock_gate.dart`) | `AppLockService.disableLockAfterAuthentication()` — disable requires a successful biometric/device-credential prompt; failure stays locked | `test/app_lock_lifecycle_test.dart` (+2) |
| F1 | Forged `profile_photos.storage_path` granted cross-user private-photo reads, bypassing V-06 block/ban checks (storage policy + `get-photo-urls` evaluated the attacker's row) | Migration 046: path-ownership trigger (`<user_id>/` prefix, no traversal), partial UNIQUE on `storage_path`, storage policy also requires folder == row owner; `get-photo-urls` re-checks prefix per row | Local suite 25_v05_v06 (046 additions) |
| F2 | `translate-message` IDOR — any authenticated user could read/persist translations of any message (service-role, no membership check) | Conversation-membership check before fetch/persist; bounded inputs; fail-closed errors | `deno check`; staging suite expectation aligned |
| S1 | `scripts/live_supabase_e2e.py` mutates live production with owner SQL + plaintext temp credentials, no guard | Hard fence: requires `WEEKEND_ALLOW_PROD_E2E=1` **and** `--i-understand-this-mutates-production` | Manual run refuses |
| F14a | `serve-ad` called ownership-asserting RPCs with the service role → ads always failed silently | RPCs now run under the caller's JWT (anon client + forwarded Authorization); service role kept only for `ad_config` read | `deno check` |

### Medium — fixed

| ID | Finding | Fix |
|---|---|---|
| FL-02 | MFA bypass on cold start (persisted AAL1 session adopted as fully authenticated; signedOut swallowed during challenge) | Step-up check via `assuranceLevel()` in `_checkSession` and first-adoption; signedOut always clears |
| FL-03 | Metre/0.1 km distance display enabled triangulation | Privacy buckets: `<1 km → "Nearby"`, whole km <10, 5 km steps ≥10 (both formatters) |
| FL-04 / F7 | Exact DOB + referral_code selectable for any user; inactive/deleted/banned/blocked profiles readable via direct SELECT | Migration 046: state-aware SELECT policy (`own OR can_view_profile_media`), column grants revoked; own values via self-scoped `get_my_profile_fields()`; city browse via `get_profiles_by_city` (age-only); single distance via `get_distance_to_user` |
| FL-05 | Photo upload validated by magic bytes only; WebP mislabelled JPEG; no decode/dimension/EXIF protection at repo boundary | `normalizeImageForUpload`: real decode, ≤8000px, ≤10 MB, capped 2048px, re-encoded JPEG (metadata stripped); applied to profile photos and verification selfies |
| FL-06 / FL-07 | FCM token never revoked on sign-out/deletion; registration only at launch; device_id = first 32 chars of the FCM secret | Revoke on sign-out/sign-out-all/deletion/MFA-cancel; register on every sign-in; device_id = truncated SHA-256(token); `device_tokens` DELETE policy added (046) so revocation actually works |
| FL-10 | Messaging: fabricated `msg_...` success without backend; sentinel sender fallback; unsanitised `.or()` cursor interpolation; no length checks | Repository throws without backend/signed-in user; empty/>2000 rejected; UUID-validated cursor; provider local echo removed (UI already surfaces failure + restores draft) |
| F3 | `photo-verification` credited verdicts from arbitrary client-supplied images (forged "verified"); rejected photos stayed approved; client URL fetched server-side | Ownership verified against `profile_photos`; only the owned object is downloaded; verdict updates the photo's `moderation_status`; generic errors |
| F4 | `search_profiles` (034) dropped `is_active`/`deleted_at`/`dating_profile_activated`/adult floor — soft-deleted & NULL-DOB profiles surfaced | 046 restores the 023/042 candidate filters + unconditional 18+ floor |
| F5 | Direct PostgREST writes bypassed RPC rules (like priority forge, report flood/status, referral `successful` forge, ad-event fraud, message text rewrite) | Migration 046 revokes direct INSERT on `likes/reports/referrals/ad_*`; `messages` UPDATE scoped to `is_read` + content-immutability trigger; client referrals switched to `record_referral` RPC (likes/reports already RPC) |
| F9 (partial) | `generate_referral_code(uuid)` callable for any user | `auth.uid()` ownership enforced (backend contexts unaffected). Deterministic-code residual → F9-R |
| F11 | Anon/PUBLIC EXECUTE oracles (`is_plan_*`, `detect_social_media_in_text`) | Catalog-driven revoke sweep (046) |
| F13 | Support tickets insertable as `resolved`; forged verification confidence/signals; owner-writable notification content; no device-token DELETE policy | 046: status forced `open`, client verdict metadata discarded, notification-content trigger, own-row DELETE policy |
| F15 | Owner could SELECT own MFA recovery-code hashes directly | SELECT revoked (046); count RPC is the supported path |
| A1 | Admin stored XSS: `githubUrl` accepted `javascript:`/`data:` schemes, rendered as href | Allowlisted to canonical `https://github.com/...` at schema **and** render; unit tests |
| A2 | Admin session role never revalidated (8h stale role; no revocation) | `readSession()` revalidates account existence + live role; logout revokes `jti` |
| A3 | Admin login rate-limit keyed on spoofable `x-forwarded-for` | Forwarded headers trusted only with `ADMIN_TRUST_PROXY_HEADERS=true` |
| A4 | Privileged admin actions could proceed unaudited; denied attempts unrecorded | Denied attempts audited; audit-persistence failure surfaced on freeze/unfreeze/sign/manual-verify |
| A5 | TOTP replay within ±1 step; account-enumeration timing oracle | Consumed-step registry; dummy verify for unknown accounts |
| A6 | Settings page (audit log + roster) visible to `viewer` | Requires admin role |
| A7 | Freeze "confirmation" was a pre-filled hidden field; unfreeze unconfirmed | Typed `FREEZE` / `UNFREEZE` confirmations required |
| A8 | Admin job children inherited all server secrets | Environment allowlist for spawned jobs |
| A9 | No Content-Security-Policy | CSP header added (default-src 'self'…) |
| A10 | Report tables breakable by newlines in cells | Cell flattening + pipe escaping |
| A11 | `create-admin.mjs` imported a non-existent TS path (operator onboarding broken); unused `pdf-lib` dep | Self-contained rewrite (verified runs); `pdf-lib` removed (lockfile updated, audit still 0) |
| W1 | Zero SHA pinning on GitHub Actions (incl. jobs holding signing keys / prod DB URL); Supabase CLI `latest` | All actions SHA-pinned across 5 workflows; CLI pinned `3.6.0`; PostgREST tarball SHA-256 verified in CI |
| W2 | Release workflow exited **green** when signing secrets missing (silent no-release) | Fails closed (`::error` + exit 1) |
| W3 | `ci.yml` push triggers omitted the active release branch (no CI on pushes) | Branch added; both guard suites now run in PR CI |
| W4/W6 | Checkout persisted credentials; missing timeouts/concurrency | `persist-credentials: false` (except analytics, which must push); job timeouts; release concurrency |
| D2 | Gradle wrapper without checksum | `distributionSha256Sum` pinned |
| S2 | `audit_weekend_live.py` accepted any `--ref`; weak UUID check; silent temp-token use | Ref allowlist (prod + `WEEKEND_ALLOWED_REFS`), strict UUID regex, loud warning |
| S3 | SBOM hardcoded app version | Derived from `pubspec.yaml` |
| FL-11 (partial) | Passkey sign-in reported authenticated with `user == null` | No session → explicit failure state |
| FL-13 | Dead voice-intro service (public URL, `upsert`, no validation) + unused `RECORD_AUDIO` | Service deleted; permission removed |
| FL-14 | Fabricated defaults: `trustScore ?? 50`, age default 18, "0 m away" for non-nearest profile | Honest unknowns (0 / omitted / distance RPC or null) |
| FL-15 | Server `AdConfig` fetched and discarded; CTA allowed `http` | Config applied; HTTPS-only CTA; generic error state |
| FL-04 (client) | `fetchFullProfile`/`getGlobalProfiles` selected DOB/locality | Removed; server-derived age/distance RPCs (046) |

### Medium/Low — partially fixed or accepted with time-bound plans

See `SECURITY_RISK_REGISTER.md` for residuals F6-R (caller-ban in `get_nearby_profiles`), F8/F9-R, F12, F14-R, FL-08/09/12, FL-16/17, A4-R (tamper-evidence), D1 (Play Integrity decision), W7 (environment protection is settings-side). Each has an owner and a gate milestone in `REMEDIATION_TRACKER.md`.

## 4. Verified-good (unchanged, re-confirmed)

RLS enabled on every application table; coordinate columns never grantable (039); profiles UPDATE/INSERT column-scoped (043/045); storage bucket private + authenticated-only state-aware policies (045, hardened 046); `assert_self` on user-scoped RPCs; SECURITY DEFINER `search_path` pinning; adult-only DOB trigger (028); symmetric block enforcement in discovery/likes/messages/photos/push; banned/deleted **target** exclusion; admin server-side auth on every mutation (scrypt + mandatory TOTP + `__Host-` HttpOnly SameSite=strict sessions); staging/production target guards (positive ref identification, JWT ref claims, backup-age enforcement); Gradle debug-signing refusal; Guava GHSA pin; no tracked secrets (scan §1).

## 5. Test evidence summary

- Flutter: 552 pass / 36 staging-integration skipped (by design, no staging defines) / 0 fail.
- Python (2026-12-15 honest status enforcement): 328 pass / 26 skip / 1 genuine FAIL (EXT-08). Suite is not wired into CI (gap tracked). See §1 addendum and `BLOCKER_CLOSURE_REPORT.md`.
- DB local suite: 275 checks pass across 11 sections on PG17+PostGIS (migrations 001–046 replayed twice).
- Admin: typecheck clean, 13 Vitest pass, production build pass, audit 0.
- Edge: `deno check` clean for all 10 functions.
- Guards and offline EXT-03 readiness validators: 36/36 (added 2026-12-15).
- **Not executed:** live staging integration (no staging project), physical-device tests (no devices), load/performance (no staging), backup restore (no credentials). None of these are claimed anywhere in this pass.

## 6. External blockers (unchanged by code; owner/Supabase/Play actions)

| ID | Blocker | Gate(s) blocked |
|---|---|---|
| EXT-01 | No isolated Supabase staging project; no GitHub `staging` environment/secrets | STAGING GO |
| EXT-02 | No physical Android devices (emulator ≠ device gate) | STAGING GO, PUBLIC RELEASE GO |
| EXT-03 | Production backup/restore never verified; production migration history unreconciled (read-only). Offline validators now prepared: `supabase/test/production/reconcile_history.mjs`, `verify_backup_evidence.mjs` | PRODUCTION GO |
| EXT-04 | `spatial_ref_sys` vendor disposition (support case prepared: `docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md`) | PRODUCTION GO |
| EXT-05 | Written production authorization + maintenance window | PRODUCTION GO |
| EXT-06 | Play Console version-code 24 availability unconfirmed (`docs/PLAY_CONSOLE_VERSION_CODE_VERIFICATION.md`) | PUBLIC RELEASE GO |
| EXT-07 | `weekend.app` parked and legal substance/identity gaps remain; GitHub Pages policy pages at `/pages/*.html` **verified HTTP 200** on 2026-12-15 (§`BLOCKER_CLOSURE_REPORT.md`) | PUBLIC RELEASE GO |
| EXT-08 | Mislabeled public `v2.10.0` GitHub release (2.9.3+23 assets): description corrected, tag/assets preserved; disposition is owner's | PUBLIC RELEASE GO |

## 7. Documentation contradictions found (disposition)

Older in-tree certifications conflict (unconditional "GO" in `PLAY_STORE_PRODUCTION_READINESS_CERTIFICATION.md` / `GO_NO_GO_REPORT.md` vs NO-GO in `PLAYSTORE_FINAL_CERTIFICATION.md` / `WEEKEND_FINAL_PRODUCTION_CERTIFICATION.md`; "staging-tested" claims earned against production in `WEEKEND_INTEGRATION_TEST_REPORT.md`; self-contradicting `release/RELEASE_MANIFEST.md`). Disposition: this audit + `FINAL_PRODUCTION_CERTIFICATION.md` are authoritative; misleading GO documents carry superseded banners (added this pass). Historical files are preserved, not deleted.

## 8. Gate verdicts

See `FINAL_PRODUCTION_CERTIFICATION.md`. Summary: **STAGING GO = AMBER (blocked EXT-01/02), PRODUCTION DEPLOYMENT GO = RED, PUBLIC RELEASE GO = RED.** No gate was weakened to obtain a result.
