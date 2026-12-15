// Unit tests for the offline EXT-03 preparation tools. No network, no .env.
import assert from 'node:assert/strict';
import {mkdtempSync, writeFileSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import test from 'node:test';

import {parseApplied, reconcile, readListFile} from './reconcile_history.mjs';
import {validateBackupEvidence} from './verify_backup_evidence.mjs';

const PROD_REF = 'ocypgybqfushqfzisnvs';
const NOW = Date.parse('2026-12-15T12:00:00Z');
const LOCAL = Array.from({length: 46}, (_, i) => i + 1).filter((n) => n !== 29);
const HELD = [29];

function listFor(numbers) {
  return numbers.map((n) => `${String(n).padStart(3, '0')}_migration.sql`).join('\n');
}

test('parseApplied extracts numbered migration identifiers', () => {
  const applied = parseApplied('| 001_initial_schema | local & remote |\n| 046_master_security_remediation | remote |');
  assert.deepEqual([...applied].sort((a, b) => a - b), [1, 46]);
});

test('reconcile accepts a chain that matches the local migrations', () => {
  const result = reconcile(listFor(LOCAL), LOCAL, HELD);
  assert.equal(result.ok, true);
  assert.deepEqual(result.missing, []);
  assert.deepEqual(result.unexpected, []);
});

test('reconcile detects a missing local migration', () => {
  const result = reconcile(listFor(LOCAL.filter((n) => n !== 46)), LOCAL, HELD);
  assert.equal(result.ok, false);
  assert.deepEqual(result.missing, [46]);
});

test('reconcile detects an unexpected remote migration', () => {
  const result = reconcile(listFor([...LOCAL, 47]), LOCAL, HELD);
  assert.equal(result.ok, false);
  assert.deepEqual(result.unexpected, [47]);
});

test('reconcile flags a held migration that was applied', () => {
  const result = reconcile(listFor([...LOCAL, 29]), LOCAL, HELD);
  assert.equal(result.ok, false);
  assert.deepEqual(result.heldApplied, [29]);
});

test('reconcile fails closed on unusable input', () => {
  assert.throws(() => reconcile('', LOCAL, HELD), /no migration identifiers/);
  assert.throws(() => reconcile(listFor(LOCAL), [], HELD), /no local migrations/);
});

test('readListFile reads a captured CLI output', () => {
  const dir = mkdtempSync(join(tmpdir(), 'weekend-history-'));
  try {
    const path = join(dir, 'history.txt');
    writeFileSync(path, listFor(LOCAL), 'utf8');
    assert.equal(readListFile(path).includes('046_migration.sql'), true);
  } finally {
    rmSync(dir, {recursive: true, force: true});
  }
});

function evidence(overrides = {}) {
  return {
    project_ref: PROD_REF,
    operator: 'owner@example.com',
    backup_at: '2026-12-15T06:00:00Z',
    integrity_check: 'pg_dump restore + row-count sample verified',
    restore_drill: {
      result: 'success',
      performed_at: '2026-12-15T08:00:00Z',
      target_project_ref: 'staging-disposable-ref',
      evidence: 'reports/backup/restore-drill-2026-12-15.md',
    },
    ...overrides,
  };
}

test('valid backup evidence bundle is accepted', () => {
  const result = validateBackupEvidence(evidence(), NOW);
  assert.equal(result.ok, true);
  assert.deepEqual(result.problems, []);
});

test('stale backup is rejected', () => {
  const result = validateBackupEvidence(
    evidence({backup_at: '2026-12-13T06:00:00Z'}), NOW,
  );
  assert.equal(result.ok, false);
  assert.ok(result.problems.some((p) => p.includes('older than 24 hours')));
});

test('restore drill into production is rejected', () => {
  const raw = evidence();
  raw.restore_drill.target_project_ref = PROD_REF;
  const result = validateBackupEvidence(raw, NOW);
  assert.equal(result.ok, false);
  assert.ok(result.problems.some((p) => p.includes('disposable')));
});

test('unsuccessful or undated restore drill is rejected', () => {
  const raw = evidence();
  raw.restore_drill.result = 'partial';
  delete raw.restore_drill.performed_at;
  const result = validateBackupEvidence(raw, NOW);
  assert.equal(result.ok, false);
  assert.ok(result.problems.some((p) => p.includes('result')));
  assert.ok(result.problems.some((p) => p.includes('performed_at')));
});

test('missing required evidence fields are rejected', () => {
  const result = validateBackupEvidence({}, NOW);
  assert.equal(result.ok, false);
  assert.ok(result.problems.length >= 4);
});
