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
