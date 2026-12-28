// Offline validation of the EXT-03 backup/restore evidence bundle.
// Never connects to Supabase, never reads .env, never writes files.
//
// Usage:
//   node supabase/test/production/verify_backup_evidence.mjs \
//     --input reports/backup_evidence.json [--now 2026-12-15T00:00:00Z]
//
// The evidence file is a human-attested JSON bundle; this tool validates its
// shape and freshness. It cannot invent a backup or a restore drill. Exit 0 =
// evidence is internally consistent, exit 2 = rejected.

import {readFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {PRODUCTION_REFS} from '../staging/guard.mjs';

const MAX_BACKUP_AGE_MS = 24 * 60 * 60 * 1000;
const CLOCK_SKEW_MS = 5 * 60 * 1000;

export function validateBackupEvidence(raw, now = Date.now()) {
  const problems = [];
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
    return {ok: false, problems: ['evidence must be a JSON object']};
  }
  if (typeof raw.project_ref !== 'string' || !PRODUCTION_REFS.has(raw.project_ref)) {
    problems.push('project_ref is not a recorded production project');
  }
  if (typeof raw.operator !== 'string' || !raw.operator.trim()) {
    problems.push('operator is required');
  }

  const backupAt = Date.parse(raw.backup_at ?? '');
  if (!Number.isFinite(backupAt)) problems.push('backup_at is not a valid ISO timestamp');
  else {
    if (backupAt > now + CLOCK_SKEW_MS) problems.push('backup_at is in the future');
    if (now - backupAt > MAX_BACKUP_AGE_MS) problems.push('backup_at is older than 24 hours');
  }

  if (typeof raw.integrity_check !== 'string' || !raw.integrity_check.trim()) {
    problems.push('integrity_check result is required');
  }

  const drill = raw.restore_drill;
  if (!drill || typeof drill !== 'object') {
    problems.push('restore_drill record is required');
  } else {
    if (drill.result !== 'success') problems.push('restore_drill.result must be "success"');
    const drillAt = Date.parse(drill.performed_at ?? '');
    if (!Number.isFinite(drillAt)) problems.push('restore_drill.performed_at is invalid');
    else if (Number.isFinite(backupAt) && drillAt < backupAt) {
      problems.push('restore_drill predates the backup it verifies');
    }
    if (drill.target_project_ref === raw.project_ref) {
      problems.push('restore_drill must target a disposable project, not production');
    }
    if (typeof drill.evidence !== 'string' || !drill.evidence.trim()) {
      problems.push('restore_drill.evidence pointer is required');
    }
  }

  return {
    ok: problems.length === 0,
    problems,
    backupAt: Number.isFinite(backupAt) ? new Date(backupAt).toISOString() : null,
  };
}

function parseArgs(argv) {
  const args = {input: null, now: null, help: false};
  for (let i = 0; i < argv.length; i += 1) {
    if (argv[i] === '--help' || argv[i] === '-h') args.help = true;
    else if (argv[i] === '--input' && argv[i + 1]) args.input = argv[++i];
    else if (argv[i] === '--now' && argv[i + 1]) args.now = argv[++i];
    else throw new Error(`unknown argument: ${argv[i]}`);
  }
  return args;
}

function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) {
    console.log('Usage: node verify_backup_evidence.mjs --input <evidence.json> [--now <ISO>]');
    return 0;
  }
  if (!args.input) {
    console.error('BACKUP EVIDENCE REFUSED: --input is required');
    return 2;
  }
  try {
    const raw = JSON.parse(readFileSync(args.input, 'utf8'));
    const now = args.now ? Date.parse(args.now) : Date.now();
    if (!Number.isFinite(now)) throw new Error('--now is not a valid ISO timestamp');
    const result = validateBackupEvidence(raw, now);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ok) {
      console.error('BACKUP EVIDENCE REFUSED: see problems above');
      return 2;
    }
    return 0;
  } catch (error) {
    console.error(`BACKUP EVIDENCE REFUSED: ${error.message}`);
    return 2;
  }
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  process.exitCode = main();
}
