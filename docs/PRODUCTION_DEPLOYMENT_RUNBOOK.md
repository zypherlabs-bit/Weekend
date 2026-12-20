# Production Deployment Runbook — Weekend

**Date:** 2026-12-14 · **Status: PREPARED, NEVER EXECUTED.** Production deployment requires every prerequisite in §1. The workflow is fail-closed by construction; this runbook is the human procedure around it.

## 1. Prerequisites (all mandatory)

1. **STAGING GO = GREEN** with evidence (`STAGING_CERTIFICATION_REPORT.md`), referenced by full commit SHA or URL (guard-enforced).
2. **Written owner authorization** for this deployment (recorded in the change ticket), including the exact migration set (currently: 046 on top of the reconciled production baseline).
3. **Verified backup within 24 hours**: backup/point-in-time-recovery timestamp, integrity check, and a *successful restore drill into a disposable project* recorded (EXT-03). A job-success message alone is not verification. Record the bundle in `reports/backup/backup_evidence.json` as specified in `ROLLBACK_AND_DISASTER_RECOVERY.md`, then validate it offline:

   ```bash
   node supabase/test/production/verify_backup_evidence.mjs \
     --input reports/backup/backup_evidence.json
   ```

   The validator rejects stale/future timestamps, missing integrity checks, an unsuccessful restore drill, a drill into the production ref itself, or an absent evidence pointer. It cannot create the evidence — the restore must actually have happened.
4. **Read-only production migration-history reconciliation**: `supabase migration list` output diffed against 001–046 locally; discrepancies resolved *before* scheduling. Capture and validate offline (no credentials are read by the validator):

   ```bash
   supabase migration list --db-url "$PRODUCTION_DB_URL" > prod-migrations.txt
   node supabase/test/production/reconcile_history.mjs --input prod-migrations.txt
   ```

   Exit 0 means the recorded set matches the local chain (029 is a documented held gap); exit 2 lists missing, unexpected or held-but-applied numbers. Attach the JSON output to the change ticket.
5. **`spatial_ref_sys` disposition** (EXT-04): vendor response or signed owner acceptance of the residual.
6. Maintenance window + comms plan; rollback decision-maker identified (§4).
7. GitHub `production` environment exists **with required reviewers** (W7 — verify in Settings → Environments; the workflow references it, it does not create protection).

## 2. Dry run (no writes)

1. Dispatch **Production Deployment** workflow: `target_project_ref` = production ref, `backup_verified_at` = verified backup ISO timestamp, `staging_go_evidence` = full SHA/URL, `apply = DRY_RUN` (default).
2. Guard verifies ref, DB-URL ref, backup freshness (≤24 h, ≤5 min clock skew). Workflow shows migration history + `db push --dry-run` plan.
3. Review the pending set literally: every file must be intended; unexpected files stop the deploy.

## 3. Apply

1. Re-dispatch (or approve) with `apply = APPLY` typed exactly. Environment reviewers approve.
2. Workflow re-verifies target immediately before `supabase db push --db-url $PRODUCTION_DB_URL` (migrations only — this workflow creates no users and runs no destructive tests).
3. Watch: migration apply, then guard summary. Any failure → §4. **Do not** re-run blindly; read the failing migration and fix forward.

## 4. Rollback / forward-fix

- Migrations are forward-fix only (046 header): reverted grants would restore vulnerabilities. If a migration fails mid-chain, `supabase db push` is transactional per file — fix the defect, add a follow-up migration, redeploy in the same window.
- **App rollback:** ship the previous signed build (new versionCode) / halt rollout in Play Console. Database rollback to a pre-deploy snapshot (verified restore from §1.3) is a last resort requiring owner decision — it discards writes since the backup.
- Full procedure: `ROLLBACK_AND_DISASTER_RECOVERY.md`.

## 5. Post-deploy verification (non-destructive)

1. Smoke: sign-in (test account on staging only — never create/modify prod users for smoke), discovery deck load, photo signed-URL fetch, realtime message round-trip with synthetic accounts *on staging*, not production.
2. Admin dashboard: login + one audited read action; confirm audit entries append.
3. Supabase advisors: confirm no new criticals (expected residual: `spatial_ref_sys` if EXT-04 accepted as exception).
4. Monitor error rates/latency 60 min; record evidence; only then mark PRODUCTION DEPLOYMENT GO.

## 6. Hard rules

Never `db reset`/destructive SQL on production · never staging credentials in production (or vice versa) · never skip the dry run · never deploy because staging passed "recently" (evidence must be the recorded GREEN) · never expose `PRODUCTION_DB_URL` in logs/tickets.

## 7. Account-deletion remediation deployment (047 + Edge Functions + webpage)

Added 2026-12-20. **PREPARED, NEVER EXECUTED.** Execute only with written
owner approval, a verified backup (≤24 h + successful restore drill, §1.3),
and a maintenance window. Order is mandatory — functions depend on 047.

### 7.1 Environment inventory (no secrets in this repo)

| Variable | Where | Notes |
|---|---|---|
| `SUPABASE_URL` | Edge Function env (platform-injected) + mobile/admin build config | Public-safe; must be `https://ocypgybqfushqfzisnvs.supabase.co` |
| `SUPABASE_ANON_KEY` | Edge Function env + mobile build | Public-safe (RLS-enforced) |
| `SUPABASE_SERVICE_ROLE_KEY` | **Edge Function env only** | Never in Flutter, page JS, bundles, GitHub or tickets. Supabase injects it into functions automatically; confirm presence in Dashboard → Edge Functions → Secrets without printing it |
| `PRODUCTION_DB_URL` | Operator shell / CI secret only | Never logged; used for `migration list` + `db push` |

### 7.2 Apply migration 047 (additive, forward-only)

```bash
# 1. Reconcile first (exit 0 expected; 029 held gap documented):
supabase migration list --db-url "$PRODUCTION_DB_URL" > prod-migrations.txt
node supabase/test/production/reconcile_history.mjs --input prod-migrations.txt

# 2. Dry-run plan, review literally (only 047_deletion_lifecycle.sql pending):
supabase db push --db-url "$PRODUCTION_DB_URL" --dry-run

# 3. Apply in window (047 creates 3 tables + 7 functions + 1 view; no data migration):
supabase db push --db-url "$PRODUCTION_DB_URL"
```

Impact: new `deletion_requests`/`deletion_audit`/`deletion_rate_limits`
(RLS on, zero client policies), service-role-only RPCs, admin queue view.
Rollback: redeploy previous functions; 047 objects are inert and may remain,
or drop them (`drop view public.admin_deletion_request_queue; drop function …;
drop table public.deletion_audit, public.deletion_requests,
public.deletion_rate_limits cascade;`) in the same window if reverting fully.

### 7.3 Deploy Edge Functions

```bash
supabase functions deploy account-deletion --project-ref ocypgybqfushqfzisnvs
supabase functions deploy account-deletion-web --project-ref ocypgybqfushqfzisnvs --no-verify-jwt
```

`account-deletion-web` must run with JWT verification **off** (it verifies
identity server-side itself); `account-deletion` keeps JWT verification on.
Equivalent declarative config is in `supabase/config.toml`
(`[functions.account-deletion-web] verify_jwt = false`). Verify in Dashboard
that both functions show the new version and that required secrets exist
(names only — never print values).

### 7.4 Publish the deletion webpage

The page is static (`docs/pages/delete-account.html`, `policy.css`,
`deletion-config.js` — public HTTPS endpoint only, no secrets).

- **Option A (available now):** GitHub Pages from this repo (`docs/` → Pages)
  → `https://zypherlabs-bit.github.io/Weekend/pages/delete-account.html`.
  Confirm it loads without error and the form is prominent (Play requirement).
- **Option B (preferred long-term, OA-01):** owner domain → DNS `CNAME`/`A`
  records per GitHub Pages custom-domain docs → Settings → Pages → custom
  domain → **Enforce HTTPS**. Then update `docs/pages/deletion-config.js`
  only if the Supabase project (endpoint host) changes; update
  `lib/config/legal_links.dart` `baseUrl` if the *page* host changes, rebuild,
  and enter the identical URL in Play Console. Never use the parked
  `weekend.app` unless ownership/control is proven.

Enter the final live URL in: Play Console Data safety (deletion questions +
web link), store listing, privacy policy, and `admin/data/policy.json`.

### 7.5 Post-deploy verification (non-destructive first)

1. `GET /functions/v1/account-deletion-web` → 405; `OPTIONS` → 200.
2. `POST {action:"status", reference:<random uuid>, status_token:<64 hex>}`
   → `{status:"not_found"}` (no enumeration, no 500).
3. `POST {action:"request", email:"not-an-email", password:"x"}` → generic 401.
4. **Only on staging** with a disposable account: full request → confirm →
   status transitions `identity_verified → deletion_in_progress → completed`;
   old credentials then rejected; storage prefix empty. Never on production
   user accounts.
5. Confirm `admin_deletion_request_queue` returns rows service-role-only and
   anon/authenticated SELECT is denied.

### 7.6 Monitoring

Alert on: `deletion_requests` rows stuck in `deletion_in_progress` > 1 h;
`failed` with `storage_failed`/`auth_delete_failed` (owner intervention);
rate-limit hits (`deletion_rate_limits`). Audit detail contains safe reason
codes only — never add emails/tokens to logs. Review weekly during closed
testing; export evidence for the Play data-deletion questions if asked.
