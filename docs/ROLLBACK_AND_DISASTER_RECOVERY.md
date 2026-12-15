# Rollback & Disaster Recovery — Weekend

**Date:** 2026-12-14 · **Status: procedures documented, never rehearsed.** No backup has been verified and no restore has been tested (EXT-03). This document must not be read as evidence of recoverability.

## Backup posture (as-is)

- Provider-managed daily backups/PITR are *assumed* from the Supabase plan (`docs/supabase.md`) — **unverified**: no timestamp, integrity check, RPO/RTO, or restore drill exists in evidence. Storage objects are **not** covered by SQL dumps/PITR — photo recovery needs a separate bucket strategy (below).
- Required before PRODUCTION GO: (1) confirm plan's backup/PITR entitlements in writing; (2) take/identify a backup <24 h old; (3) restore it into a disposable project; (4) run smoke queries (row counts per table, RLS spot checks, the local suite's 90_summary against the restored schema where feasible); (5) record timestamps + operator + results.

## Failure scenarios & responses

| Scenario | Response |
|---|---|
| Migration fails mid-apply | Per-file transactions leave the chain at a consistent point. Stop; diagnose; forward-fix migration; redeploy in-window. Never hand-edit applied migration files (history drift) |
| Bad migration applied cleanly (logic bug) | Forward-fix migration (new number) restoring correct policy/grants. Do **not** re-grant revoked privileges as a "rollback" — that restores the vulnerability (046 header) |
| App regression shipped | Halt Play rollout; publish previous signed build with bumped versionCode. Server stays up (backward-compatible by design goal) |
| Data corruption / destructive accident | Restore verified snapshot to a *new* project, reconcile, cut over by owner decision. Accept loss window = backup age; communicate per incident policy |
| Bucket/photo loss | SQL restore does not recover objects. Mitigation to implement pre-launch: bucket replication/versioning or scheduled object inventory + copy to secondary storage; orphaned-row cleanup job |
| Key compromise (signing/service-role) | Rotate credentials (Supabase service-role rotation + Play app signing key rotation via Google Play), revoke sessions (`signOutAllSessions` path — note the edge function's feature-detected call), audit-log review |

## Restore verification protocol (to execute at EXT-03)

Record the result as `reports/backup/backup_evidence.json` in this shape (all
fields required; the validator cannot invent any of them):

```json
{
  "project_ref": "<production ref>",
  "operator": "<name/email who performed the drill>",
  "backup_at": "<ISO 8601 UTC timestamp of the verified backup>",
  "integrity_check": "<what proved integrity, e.g. pg_dump restore + row-count sample>",
  "restore_drill": {
    "result": "success",
    "performed_at": "<ISO 8601 UTC>",
    "target_project_ref": "<disposable project ref, never the production ref>",
    "evidence": "<path or URL to the drill log>"
  }
}
```

Validate before scheduling the deploy (offline, no credentials read):

```bash
node supabase/test/production/verify_backup_evidence.mjs \
  --input reports/backup/backup_evidence.json
```

1. Restore latest backup into a fresh disposable Supabase project (never overwrite production).
2. `supabase migration list` diff vs production baseline — must match exactly.
3. Row-count + checksum sampling per application table; storage object count vs `profile_photos` rows.
4. Run `supabase/test/local` SQL suites against the restored DB where harness-compatible; record results.
5. Time the procedure (actual RTO) and record data-loss window (actual RPO). Update this file with measured numbers; until then RPO/RTO are **unknown**.

## What "rollback tested" requires

A timed rehearsal in staging: deploy 046 → break intentionally → forward-fix → redeploy → verify suites green. Recorded evidence in `reports/staging/`. Claims of tested rollback without that artefact (one exists historically in `docs/FRONTEND_RELEASE_READINESS.md`) are superseded by this document.
