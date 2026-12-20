# Security Audit — Weekend Backend

**Date:** 2026-12-20
**Method:** Static analysis of the full migration chain (001–048), edge functions, storage/RLS policies, and the Flutter boundary; plus a disposable local PostgreSQL 17 + PostGIS + PostgREST replay exercising RLS, column grants, and the SECURITY DEFINER RPCs. **No destructive testing, no production access.**

---

## 1. Summary

Weekend's backend has already undergone multiple security remediation passes (migrations 038–046, a documented `SECURITY_RISK_REGISTER`). This audit verified those fixes, reproduced the local suite (**284/284 checks pass**, including the 9 new 048 assertions), and closed four additional findings.

| Severity | Findings |
|---|---|
| Critical (P0) | **0** |
| High (P1) | 4 (fixed in 048): referral-crediting trigger error, match-creation race, lost `new_match` notification, banned-caller browse |
| Medium | documented residuals (see register) |
| Low | dead code, cosmetic |

---

## 2. OWASP-aligned review

| Category | Finding | Status |
|---|---|---|
| **Broken Access Control (A01)** | Cross-user photo read via forged `storage_path` (F1), message IDOR (F2), direct `profiles` mass read (F7), `get_nearby_profiles` banned-caller (F6-R) | Fixed 045/046/**048** |
| **Cryptographic failures (A02)** | Deterministic referral codes (F9-R); deterministic-derived codes enumerable | Partial (code no longer SELECT-able; random-code fix deferred) |
| **Injection (A03)** | SQL injection — none found (parameterised RPCs, `%I` formatting); Gemini prompt injection — inputs sliced | OK |
| **Insecure design (A04)** | Direct-write bypass of RPC rules (F5) — fixed by INSERT/UPDATE revokes + content triggers | Fixed 046 |
| **Security misconfiguration (A05)** | `spatial_ref_sys` vendor grants (F10/EXT-04, held migration 029) | Vendor/owner |
| **Vulnerable components (A06)** | Dependency audits: admin `npm audit` 0; Flutter pinned; CI SHA-pinned actions | OK (see register D2/S2/S3/W1–W6) |
| **Identification/Auth failures (A07)** | MFA cold-start bypass (FL-02) — fixed via AAL2 step-up; deletion required password re-auth | Fixed |
| **Software/Data integrity (A08)** | App-lock disable without auth (FL-01); QR invite HMAC keyed with public anon key (FL-12) | Fixed FL-01; FL-12 residual |
| **Logging/monitoring (A09)** | Admin audit denials (A1–A11); no per-user edge-fn rate logs (F14-R) | Partial |
| **SSRF (A10)** | `serve-ad` URL allowlist, `photo-verification` download-from-storage-only | Fixed |
| **IDOR (direct)** | `translate-message` re-derives membership; `get-photo-urls` re-derives ownership | Fixed |

---

## 3. Findings fixed in this audit (migration 048)

### F-048-1 · Referral crediting aborts the match transaction (High)
- **Root cause:** `referrals_updated_at` (003) calls `update_updated_at()` which sets `new.updated_at`, but `referrals` has no `updated_at` column. Any mutual match crediting a pending referral raised `record "new" has no field "updated_at"`, rolling back the like/match.
- **Fix:** `DROP TRIGGER referrals_updated_at`.

### F-048-2 · Duplicate mutual-like trigger (Medium)
- **Root cause:** `on_like_insert` (003) was never removed when `on_like_created` (010) was added; `check_mutual_like` ran twice per like.
- **Fix:** `DROP TRIGGER on_like_insert`.

### F-048-3 · Mutual-like match race — TOCTOU (High)
- **Root cause:** `check_mutual_like` did a non-locking read of the reciprocal like before inserting the match; concurrent reciprocal likes could both miss each other.
- **Fix:** `record_like` acquires `pg_advisory_xact_lock(hashtextextended(least||greatest, 0))`; plus `UNIQUE` index on `conversations.match_id`.

### F-048-4 · Banned/deleted caller can browse (High, documented F6-R)
- **Fix:** `get_nearby_profiles` now raises `Account unavailable` for `caller_account_blocked(p_user_id)`; `get_received_likes` excludes `auth_user_state` members.

### F-048-5 · Lost `new_match` notification (High, product)
- **Fix:** `notify_on_like` emits `new_match` for both users when a match exists; notification preferences (`notify_*`) now enforced.

---

## 4. Verification evidence

- Full chain 001–048 replays cleanly **twice** (idempotency) on disposable PostgreSQL 17.11 + PostGIS 3.7.
- `supabase/test/local/run_local_real_schema.ps1` → **284/284 checks pass** (sections: SEC-01 45, RLS 79, DISCOVERY 23, BLOCKS 22, DELETION 27, V-05/V-06 33, 048 9, + pre-fix/after-040/F-022/HARDEN/UNMATCH).
- PostgREST probes: coordinate column denial (403), anon denial (401), report eligibility (200), protected-column denial (403), editable-column write (204) — all as expected.
- Evidence: `reports/phase_k/evidence/local_real_schema_suite.txt`.

---

## 5. Residual risks (not fixed — see register)

| ID | Risk | Sev | Disposition |
|---|---|---|---|
| F9-R | Deterministic referral code derivable from profile UUID | Med-Low | random CSPRNG + backfill (owner-approved migration) |
| F12-R | (resolved 048) TRUNCATE/REFERENCES/TRIGGER revoke | — | done |
| F14-R | No per-user rate limit on Gemini edge fns | Low-Med | edge buckets |
| D1 | No Play Integrity attestation | Medium | owner/product decision |
| FL-08 | Discovery scraping (server caps only) | Med-Low | per-user query budgets |
| FL-12 | QR invite HMAC keyed with public anon key | Low | server-issued tokens |
| A4-R | Admin audit JSONL not hash-chained | Med-Low | append-only store |
| EXT-04 | `spatial_ref_sys` vendor grants | Low-Med | vendor support request (held 029) |
| EXT-07 | Legal/privacy substance | High | owner + counsel (no engineering shortcut) |

---

## 6. Conclusion

No critical (P0) issues remain in the local schema. The four High findings fixed in 048 were real, latent defects (not theoretical). Live/staging security verification remains **BLOCKED** pending isolated credentials, per production-safety constraints.
