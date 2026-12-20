# Remaining Issues & Owner Actions

**Date:** 2026-12-20
**Classification:** engineering residual vs owner-gated. Items marked **OWNER** cannot be resolved by code alone and require explicit approval, credentials, devices, or legal review.

---

## 1. Owner actions (external blockers — none are engineering defects)

| ID | Action required | Gate |
|---|---|---|
| **EXT-01** | Provision an **isolated staging Supabase project** + protected GitHub environments (with required reviewers). No live integration test can run without it. | STAGING GO |
| **EXT-02** | Provide **physical Android devices** for passkey/biometric/push/performance verification. | STAGING/PUBLIC |
| **EXT-03** | Produce **backup/restore evidence** and confirm **production migration history** (offline tooling is ready). | PRODUCTION GO |
| **EXT-04** | Obtain vendor disposition on `spatial_ref_sys` grants (held migration 029); file `docs/SUPABASE_SPATIAL_REF_SYS_SUPPORT_REQUEST.md`. | PRODUCTION GO |
| **EXT-05** | Written **production deployment authorization** + maintenance window. | PRODUCTION GO |
| **EXT-06** | Confirm **Play Console version-code** (24) state. | PUBLIC RELEASE |
| **EXT-07** | **Legal/privacy substance** (operator identity, jurisdiction, DPDP/GDPR, retention, policy links) — qualified counsel review. | PUBLIC RELEASE |
| **EXT-08** | Fix the mislabeled public `v2.10.0` GitHub release (assets are 2.9.3+23, no SHA-256). | PUBLIC RELEASE |
| **W7** | Confirm GitHub `staging`/`production` environments exist **with required reviewers** before first use. | before STAGING GO |

## 2. Engineering residuals (in priority order)

| ID | Severity | Root cause | Required fix |
|---|---|---|---|
| F9-R | Med-Low | Referral codes deterministic from profile UUID | Random CSPRNG codes + backfill (migration 049) |
| F14-R | Low-Med | Gemini edge fns (`translate-message`, `icebreaker`, `date-ideas`, `photo-verification`) lack per-user rate limits | per-user buckets in edge functions |
| D1 | Medium | No Play Integrity attestation | owner/product decision (new dependency + server verify) |
| FL-08 | Med-Low | Discovery scraping bounded only by server caps | per-user query budgets |
| FL-12 | Low | QR invite HMAC keyed with public anon key | server-issued invite tokens |
| A4-R | Med-Low | Admin audit JSONL not hash-chained | append-only/hash-chained store |
| — | P2 | `matches(user_a_id, user_b_id)` composite index; `user_interests.interest_id` GIN | add if profiling shows contention |
| — | P2 | Admin **moderation UI** (report queue, deletion queue from 047) | build admin moderation panel |
| FL-09 | Medium | Swallowed errors-as-empty in some read repositories | typed `Result` propagation |
| FL-16/17/18/19 | Low | God objects, session storage, fine-location permission, signup pw length | refactor + staging verify |
| 022/023 vocab drift | Low | 023 lifestyle CHECKs never applied; `height_cm` no range check | reconcile vocabulary + add CHECKs |

## 3. Explicitly deferred / not recommended

- Paid subscriptions, paid restrictions, artificial match limits — **forbidden** (free core is a product requirement).
- Redis/Kafka/Kubernetes/geosharding — not justified at current scale (see `SCALABILITY_AND_COST_ANALYSIS.md`).
- Auto-banning users on an AI "generated image" verdict — **forbidden**; manual review + appeals are the required path (already the design of `photo-verification` → `pending` fallback).

## 4. Production-safety (already honoured this audit)

- No production migration/RLS/edge deploy; no data mutation; no DNS/secrets changes.
- Deletion webpage (`account-deletion-web/`, `delete-account.html`) **not published**.
- PR #7 **not merged**; no release/APK/AAB.

---

*Companion register (full detail): `docs/SECURITY_RISK_REGISTER.md`.*
