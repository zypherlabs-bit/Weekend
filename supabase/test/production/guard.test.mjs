// Proves the production deployment guard fails closed.
// Executed with: node --test supabase/test/production/guard.test.mjs
import assert from 'node:assert/strict';
import test from 'node:test';
import {PRODUCTION_REFS} from '../staging/guard.mjs';
import {assertProductionTarget, ProductionRefused} from './guard.mjs';

const PRODUCTION_REF = [...PRODUCTION_REFS][0];
const NOW = Date.parse('2026-12-14T02:00:00Z');

function env(overrides = {}) {
  return {
    PRODUCTION_DB_URL: `postgresql://postgres:secret@db.${PRODUCTION_REF}.supabase.co:5432/postgres`,
    PRODUCTION_PROJECT_REF: PRODUCTION_REF,
    BACKUP_VERIFIED_AT: '2026-12-14T01:00:00Z',
    STAGING_GO_EVIDENCE: 'b5ab6a8c8e6a138ce1c1e064b0d648fadcd93ba4',
    ...overrides,
  };
}

test('a fully attested production target is accepted', () => {
  const result = assertProductionTarget(env(), NOW);
  assert.equal(result.ref, PRODUCTION_REF);
  assert.equal(result.backupAt, '2026-12-14T01:00:00.000Z');
});

test('missing authorization inputs are refused', () => {
  assert.throws(
    () => assertProductionTarget({}, NOW),
    (error) => error instanceof ProductionRefused && /missing required/.test(error.message),
  );
});

test('an unexpected production project ref is refused', () => {
  assert.throws(
    () => assertProductionTarget(env({PRODUCTION_PROJECT_REF: 'zzzzzzzzzzzzzzzzzzzz'}), NOW),
    (error) => error instanceof ProductionRefused && /not a recorded production project/.test(error.message),
  );
});

test('a database URL for another project is refused', () => {
  assert.throws(
    () =>
      assertProductionTarget(
        env({PRODUCTION_DB_URL: 'postgresql://postgres:secret@db.abcdefghijklmnopqrst.supabase.co:5432/postgres'}),
        NOW,
      ),
    (error) => error instanceof ProductionRefused && /belongs to/.test(error.message),
  );
});

test('a stale backup attestation is refused', () => {
  assert.throws(
    () => assertProductionTarget(env({BACKUP_VERIFIED_AT: '2026-12-12T01:00:00Z'}), NOW),
    (error) => error instanceof ProductionRefused && /older than 24 hours/.test(error.message),
  );
});

test('a future backup attestation is refused', () => {
  assert.throws(
    () => assertProductionTarget(env({BACKUP_VERIFIED_AT: '2026-12-15T01:00:00Z'}), NOW),
    (error) => error instanceof ProductionRefused && /future/.test(error.message),
  );
});

test('an invalid backup timestamp is refused', () => {
  assert.throws(
    () => assertProductionTarget(env({BACKUP_VERIFIED_AT: 'yesterday-ish'}), NOW),
    (error) => error instanceof ProductionRefused && /valid ISO timestamp/.test(error.message),
  );
});

test('free-text staging GO evidence is refused', () => {
  assert.throws(
    () => assertProductionTarget(env({STAGING_GO_EVIDENCE: 'staging looked fine to me'}), NOW),
    (error) => error instanceof ProductionRefused && /STAGING_GO_EVIDENCE/.test(error.message),
  );
});

test('missing staging GO evidence is refused', () => {
  assert.throws(
    () => assertProductionTarget(env({STAGING_GO_EVIDENCE: 'n/a'}), NOW),
    (error) => error instanceof ProductionRefused && /STAGING_GO_EVIDENCE/.test(error.message),
  );
});

test('refusal messages never leak the database password', () => {
  try {
    assertProductionTarget(env({PRODUCTION_PROJECT_REF: 'zzzzzzzzzzzzzzzzzzzz'}), NOW);
    assert.fail('expected a refusal');
  } catch (error) {
    assert.ok(error instanceof ProductionRefused);
    assert.ok(!error.message.includes('secret'));
    assert.ok(!error.message.includes('postgresql://'));
  }
});
