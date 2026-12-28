// Offline, read-only reconciliation of a captured `supabase migration list`
// against the local migration chain. Never connects to a database, never reads
// .env, never writes. Used to satisfy the EXT-03 read-only history check before
// any production deployment is scheduled.
//
// Usage:
//   supabase migration list --db-url "$PRODUCTION_DB_URL" > /tmp/prod-migrations.txt
//   node supabase/test/production/reconcile_history.mjs --input /tmp/prod-migrations.txt
//
// Exit 0 = the recorded chain matches; exit 2 = mismatch or unusable input.

import {readFileSync, readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';

const HERE = fileURLToPath(new URL('.', import.meta.url));
const MIGRATIONS_DIR = fileURLToPath(new URL('../../migrations/', import.meta.url));
const HELD_DIR = fileURLToPath(new URL('../../migrations-held/', import.meta.url));

/** Migration numbers present in a directory, from files named NNN_*.sql. */
function numbersIn(dir) {
  let names;
  try {
    names = readdirSync(dir);
  } catch (error) {
    if (error.code === 'ENOENT') return [];
    throw error;
  }
  return names
    .map((name) => /^(\d{3})_.*\.sql$/.exec(name))
    .filter(Boolean)
    .map((match) => Number(match[1]))
    .sort((a, b) => a - b);
}

/** Extract applied migration numbers from a captured CLI list. */
export function parseApplied(text) {
  const found = new Set();
  for (const match of String(text ?? '').matchAll(/\b(\d{3})_[a-z0-9_-]+\b/gi)) {
    found.add(Number(match[1]));
  }
  return found;
}

/** Compare the recorded applied set with the intended local chain. */
export function reconcile(listText, local = numbersIn(MIGRATIONS_DIR), held = numbersIn(HELD_DIR)) {
  if (!local.length) throw new Error('no local migrations found');
  const applied = parseApplied(listText);
  if (!applied.size) {
    throw new Error('no migration identifiers found in the captured list');
  }
  const expected = new Set(local);
  const heldSet = new Set(held);
  const missing = local.filter((n) => !applied.has(n));
  const unexpected = [...applied]
    .filter((n) => !expected.has(n))
    .sort((a, b) => a - b);
  const heldApplied = [...applied].filter((n) => heldSet.has(n)).sort((a, b) => a - b);
  return {
    ok: missing.length === 0 && unexpected.length === 0,
    localCount: local.length,
    appliedCount: applied.size,
    missing,
    unexpected,
    heldApplied,
    held: [...heldSet].sort((a, b) => a - b),
  };
}

export function readListFile(path) {
  return readFileSync(path, 'utf8');
}

function parseArgs(argv) {
  const args = {input: null, help: false};
  for (let i = 0; i < argv.length; i += 1) {
    if (argv[i] === '--help' || argv[i] === '-h') args.help = true;
    else if (argv[i] === '--input' && argv[i + 1]) args.input = argv[++i];
    else throw new Error(`unknown argument: ${argv[i]}`);
  }
  return args;
}

function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) {
    console.log('Usage: node reconcile_history.mjs --input <captured migration list>');
    return 0;
  }
  if (!args.input) {
    console.error('RECONCILIATION REFUSED: --input is required');
    return 2;
  }
  try {
    const result = reconcile(readListFile(args.input));
    console.log(JSON.stringify(result, null, 2));
    if (!result.ok) {
      console.error('RECONCILIATION FAILED: production history does not match the local chain');
      return 2;
    }
    return 0;
  } catch (error) {
    console.error(`RECONCILIATION REFUSED: ${error.message}`);
    return 2;
  }
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  process.exitCode = main();
}

export {HERE};
