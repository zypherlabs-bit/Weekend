# API Security Audit — Weekend (Edge Functions + RPC surface)

**Date:** 2026-12-14 · **Scope:** all 10 Edge Functions (`supabase/functions/*/index.ts`), client-facing RPC authorization patterns, admin server actions (summary; admin detail in audit §3). All functions pass `deno check` (Deno 2.9.9) as of this pass.

## Per-function disposition

| Function | AuthZ (after this pass) | Findings fixed | Residuals |
|---|---|---|---|
| `translate-message` | JWT + **conversation-membership check** (was: any authenticated user) | F2 IDOR; capped language/text; fail-closed errors (no client-text echo) | Per-caller rate limit (F14-R) |
| `photo-verification` | JWT + body userId must match + **owned `profile_photos` row required** | F3 forged verdicts; no client-URL fetch (SSRF-shaped hole closed); rejected verdict flips photo visibility; generic errors | AI verdict is a risk signal only (human queue) |
| `serve-ad` | JWT; RPCs now run **as the caller** (was: service role → asserts always failed, ads silently empty) | F14a; generic errors; destination allowlist (pre-existing, kept) | — |
| `get-photo-urls` | JWT-first; per-row owner-state/block checks (045) + **path-prefix re-check** (046) | F1 edge half | Signed-URL TTL bearer residual (documented, 3600 s) |
| `account-deletion` | JWT + self + **real password re-auth** (pre-existing, kept) | POST-only; reason capped; storage cleanup recursive + **before** auth deletion; no error-detail leakage; `signOutAllSessions` feature-detected (was a post-deletion 500 risk) | Phone/OAuth-only accounts route to support (409, by design) |
| `date-ideas` | JWT required (was: free fallback for anonymous) | 401 contract; input shape/length validation before prompt | Gemini cost abuse by authenticated users (F14-R) |
| `icebreaker` | JWT (pre-existing) | Input validation (names/interests caps) | F14-R |
| `send-notification` | JWT via anon client; relationships re-derived server-side (pre-existing good pattern) | Type-safety cleanup only (no behaviour change) | No CORS preflight; no title/body caps; `plan_invitation` unordered-first-plan correctness bug (F14-R) |
| `passkey-authenticate` / `passkey-register` | Hard **410 retired** with rationale (pre-existing) | — | Ensure deployed project actually carries these files (their own warning) |
| (RPC surface) | `assert_self` + caller-state checks (046), column grants, direct-write revokes (046) | F4/F5/F6(partial)/F7/F9/F11 | F6-R (`get_nearby_profiles` caller check), F9-R, F12 sweep |

## Cross-cutting

- **Error leakage:** raw `err.message` removed from client responses in translate/photo-verification/serve-ad/account-deletion (server logs keep detail).
- **CORS:** `*` with Bearer-token APIs (no ambient credentials) — acceptable; `send-notification` has no CORS (mobile-only caller; browser preflight unaffected in practice).
- **Rate limiting:** DB-side triggers exist for reports (20/day), messages (flood), support tickets, likes; GoTrue limits auth endpoints. Edge→Gemini cost limits remain F14-R.
- **IDOR sweep:** message read (F2), photo judging (F3), photo signing (F1), referral minting (F9), ad events (JWT-bound), account deletion (self + password). Remaining IDOR class is staging-verifiable only (EXT-01 suites exist).
- **Admin API:** no `route.ts` endpoints; every Server Action calls `requireRole`; actions audited incl. denials (A4); input schemas tightened (A1). CSRF: SameSite=strict + Next origin checks + no GET mutations. No SQL surface.

## Verification evidence

`deno check` clean (all 10) 2026-12-14 · local DB suite exercises RPC/RLS paths (275 checks) · staging edge suite aligned but **not yet executed live** (EXT-01).
