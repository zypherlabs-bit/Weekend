# Security Risk Register — Weekend

**Date:** 2026-12-14 · Companion to `MASTER_ENGINEERING_AUDIT.md` (finding detail) and `REMEDIATION_TRACKER.md` (owners/dates).
Scale: Likelihood × Impact → Severity. Status: FIXED (verified this pass) / PARTIAL / ACCEPTED / VENDOR / OWNER.

## Fixed this pass (verified)

| ID | Risk | Sev | Fix |
|---|---|---|---|
| FL-01 | App-lock disable without authentication (device-in-hand attacker) | High | Auth-gated disable + tests |
| F1 | Forged `storage_path` → cross-user private photo access bypassing blocks/bans | High | 046 trigger + unique + policy folder-match + edge re-check |
| F2 | `translate-message` IDOR (read/deface any message) | High | Membership check |
| S1 | Production-mutating e2e script runnable by accident | High | Dual opt-in fence |
| FL-02 | MFA cold-start bypass | Med-High | AAL step-up on adoption |
| F3 | Forged photo-verification verdicts | Medium | Ownership-bound judging + moderation sync |
| F4 | `search_profiles` surfaces inactive/deleted/non-activated/NULL-DOB profiles | Med-High | 046 candidate filters |
| F5 | Direct-write bypass of RPC business rules (likes/reports/referrals/ads/messages) | Medium | 046 grant revokes + content trigger; client on RPCs |
| F7 | Direct `profiles` SELECT mass exposure (DOB, referral codes, hidden accounts) | Medium | 046 policy + column revokes + self-scoped RPC |
| F14a | `serve-ad` service-role RPC calls always failed (broken ads, silent) | Medium | Caller-JWT forwarding |
| FL-03/04/05/06/07/10/13/14/15 | Triangulation display; DOB selection; magic-byte uploads; FCM lifecycle; device-id secret slice; fabricated messages; dead voice service; fabricated defaults; discarded ad config | Med/Low | See audit §3 |
| A1–A11 | Admin XSS, stale sessions, spoofable IP rate-limit key, unaudited denials, TOTP replay, settings exposure, fake confirmations, secret inheritance, missing CSP, report injection, broken onboarding | Med/Low | See audit §3 |
| W1–W6, D2, S2, S3 | CI supply-chain pinning, silent release skip, branch trigger gap, credential persistence, wrapper checksum, script fences, SBOM version | Med/Low | See audit §3 |

## Residual risks (accepted / planned)

| ID | Risk | Sev | Residual exposure & plan | Gate bound |
|---|---|---|---|---|
| F6-R | Banned caller can still browse via `get_nearby_profiles` (042) until JWT expiry; pre-ban likes remain visible | Medium | Likes/messages creation blocked by 046 triggers; search/city/distance RPCs check caller. Plan: redefine `get_nearby_profiles` with `caller_account_blocked` + filter banned likers in `get_received_likes` in migration 047 before production deploy | Before PRODUCTION GO |
| F8/F9-R | Referral codes deterministic from user UUID (`WKND-`+10 hex): anyone who sees a profile id can derive the code and self-attribute a signup to that inviter | Med-Low | Code column no longer SELECT-able (046); ids of visible profiles remain public by design. Plan: random codes (CSPRNG server-side) + backfill migration; `lookup_referral_inviter` stays authenticated-only | Before PUBLIC RELEASE |
| F9-R2 | `lookup_referral_inviter` maps any code → inviter UUID for any authenticated user | Low | Enumeration aid only. Plan: rate-limit/auth-minimise with F9-R | With F9-R |
| F10 / EXT-04 | `spatial_ref_sys` vendor-owned grants (EPSG metadata, zero user data) | Low-Med | Held 029 not applied (would also risk breaking PostGIS under definer ownership). Vendor path: `docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md`. Never force ownership | PRODUCTION GO disposition |
| F12 | Authenticated retains default-ALL table grants (incl. TRUNCATE/REFERENCES/TRIGGER) on most tables; only RLS+PostgREST constrain | Low | Theoretical today (PostgREST doesn't expose DDL); sensitive tables now column-scoped. Plan: catalog sweep revoking TRUNCATE/REFERENCES/TRIGGER + unused DML in 047 | Before PRODUCTION GO |
| F14-R | No per-caller rate limits on Gemini-backed functions (translate/icebreaker/date-ideas) beyond auth; `send-notification` lacks CORS preflight + length caps; `plan_invitation` picks unordered first plan | Low | Authenticated cost-abuse bounded by GoTrue limits; inputs now capped/validated (046 pass). Plan: per-user buckets in edge + notification caps | Before PUBLIC RELEASE |
| FL-08 | Discovery scraping relies on server caps (limit 50/page, assert_self); client forwards caller params verbatim | Medium-Low | Server-side caps verified in code (042/046); live abuse testing requires staging. Plan: staging scrape-rate test + consider per-user query budgets | STAGING GO evidence |
| FL-09 | Swallowed errors-as-empty across repositories (discovery/matches/messages/providers) | Medium | Send/block/report paths now fail loudly; read paths still conflate error/empty in places. Plan: typed `Result` propagation per repository, screen-level error states. Tracked as refactor, not a breach | Before PUBLIC RELEASE |
| FL-12 | QR invite HMAC keyed with public anon key (anyone can forge "signed" invites) | Low | Server lookup + `record_referral` referee=self check limit impact to junk invites. Plan: server-issued invite tokens (random, stored hashed) | Before PUBLIC RELEASE |
| FL-16 | God objects (`weekend_provider.dart`, `models.dart`); direct Supabase calls in features | Low | Maintainability/security-review debt. Plan: slice provider by domain behind existing repository seams | Time-bound refactor |
| FL-17 | Supabase session persisted via SDK default (SharedPreferences), secure-storage session APIs dead | Low | `allowBackup=false` mitigates extraction; platform behaviour unverified. Plan: evaluator adapter on `FlutterSecureStorage` + device test | Before PUBLIC RELEASE |
| FL-18 | `ACCESS_FINE_LOCATION` while app rounds to 2 km grid | Low | Precise fix used only to centre distance computation, never uploaded raw (2 km grid + geohash bucket). Plan: Play permission declaration justification review | Before PUBLIC RELEASE |
| FL-19-R | Signup password min-length enforced client-side only (≥6); plaintext `pendingPassword` retained until confirmation completes | Low | Server GoTrue policy unverified (staging). Password cleared on use/sign-out. Plan: verify server policy ≥12 chars at staging provisioning | STAGING GO |
| A4-R | Admin audit log is app-writable JSONL (no hash chain/signature) | Medium-Low | Denials now recorded; audit failures surfaced. Plan: append-only store or hash-chained entries verified at startup | Before PUBLIC RELEASE |
| A2-R | Session denylist/rate-limit/TOTP-step state is in-memory per instance | Low | Single-instance admin deployment assumed; restart converges ≤8h. Documented in code | Accepted |
| A5-R | Caller-CIDR trust depends on correct `ADMIN_TRUST_PROXY_HEADERS` deployment setting | Low | Default is safe (ignore XFF). Ops must set only behind a stripping proxy | Ops runbook |
| D1 | No Play Integrity attestation (cloned/modded clients indistinguishable) | Medium | RLS still applies; bot/farm risk is product-level. Decision required: integrate Play Integrity (new dependency + server verify in Edge/RPC) — owner/product call | Before PUBLIC RELEASE |
| D3/D4/D5/D6 | Empty RP-ID in CI verification builds (unpublished); broad ProGuard keeps; dead pre-API-31 backup config; targetSdk via Flutter pin | Low/Info | Release path hard-gates RP ID; R8 on. Plan: literal targetSdk pin at next toolchain bump | Accepted |
| W7 | GitHub Environment protection (reviewers) is settings-side, unverifiable from repo | Medium (ops) | Owner must confirm `staging`/`production` environments exist **with required reviewers** before first use (referencing an unconfigured environment auto-creates it unprotected) | Before STAGING GO |
| W6-R | `dart format` check is non-blocking (pre-existing drift); Python suite not in CI | Low | Format sweep is a dedicated commit; add pytest job (7 min) or move static checks into `db-security`-style job | Before PUBLIC RELEASE |
| S4 | Analytics Pages refresh `continue-on-error` can stay green while stale | Low | Snapshot commit still lands; dashboard may lag | Accepted |
| EXT-07 | Legal/privacy substance (DPDP, GDPR rights, retention, dead public URLs, in-app policy links) | High | See `PRIVACY_AND_COMPLIANCE.md`. Owner + qualified legal review required; no engineering shortcut | PUBLIC RELEASE GO |

## Threat-model notes (STRIDE summary)

- **Spoofing:** GoTrue sessions + AAL2 step-up (fixed cold-start); passkeys via Supabase WebAuthn (server-side verification; relying-party/assetlinks publication is an ops action — unconfigured RP-ID builds fail in release CI). Admin: scrypt+TOTP+after-revalidation.
- **Tampering:** Column-scoped grants + content triggers (046); message text immutable client-side; notification content server-assigned; audit log tamper-evidence residual A4-R.
- **Repudiation:** Denied-attempt auditing now covers admin mutations; DB-side, service-role actions remain the trust boundary (documented in edge functions).
- **Information disclosure:** Coordinates never returned (distance only, coarse buckets); DOB/referral scoped (046); photo paths bound to owners (F1); error texts genericised in edge functions.
- **DoS:** Server query caps (50/page), report/message rate triggers, Gemini input caps; per-user edge rate limits residual F14-R. No claim of DDoS immunity.
- **Elevation of privilege:** F1/F2/F5/F7 classes closed in 046; remaining surface is staging-verifiable only (EXT-01).
