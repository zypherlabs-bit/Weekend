// Proves that the staging runner refuses production before it can run a test.
// Executed with: node --test supabase/test/staging/guard.test.mjs
import assert from 'node:assert/strict';
import test from 'node:test';
import {
  assertStagingEnvironment,
  dbUrlRef,
  jwtRef,
  projectRef,
  PRODUCTION_REFS,
  StagingRefused,
} from './guard.mjs';

const STAGING_REF = 'abcdefghijklmnopqrst';
const PRODUCTION_REF = [...PRODUCTION_REFS][0];

function fakeJwt(ref) {
  const header = Buffer.from(JSON.stringify({alg: 'HS256', typ: 'JWT'})).toString('base64url');
  const payload = Buffer.from(JSON.stringify({ref, role: 'anon'})).toString('base64url');
  return `${header}.${payload}.signature`;
}

function env(overrides = {}) {
  return {
    STAGING_SUPABASE_URL: `https://${STAGING_REF}.supabase.co`,
    STAGING_SUPABASE_ANON_KEY: fakeJwt(STAGING_REF),
    STAGING_SUPABASE_SERVICE_ROLE_KEY: fakeJwt(STAGING_REF) + 'x',
    STAGING_ALLOWED_PROJECT_REFS: STAGING_REF,
    ...overrides,
  };
}

test('production URL is refused even when allowlisted', () => {
  assert.throws(
    () =>
      assertStagingEnvironment(
        env({
          STAGING_SUPABASE_URL: `https://${PRODUCTION_REF}.supabase.co`,
          STAGING_ALLOWED_PROJECT_REFS: `${STAGING_REF},${PRODUCTION_REF}`,
          STAGING_SUPABASE_ANON_KEY: fakeJwt(PRODUCTION_REF),
          STAGING_SUPABASE_SERVICE_ROLE_KEY: fakeJwt(PRODUCTION_REF) + 'x',
        }),
      ),
    (error) => error instanceof StagingRefused && /production/.test(error.message),
  );
});

test('production key is refused even with a staging URL', () => {
  assert.throws(
    () =>
      assertStagingEnvironment(
        env({STAGING_SUPABASE_ANON_KEY: fakeJwt(PRODUCTION_REF)}),
      ),
    (error) => error instanceof StagingRefused && /production/.test(error.message),
  );
});

test('unknown project is refused without an allowlist match', () => {
  assert.throws(
    () => assertStagingEnvironment(env({STAGING_ALLOWED_PROJECT_REFS: 'zzzzzzzzzzzzzzzzzzzz'})),
    (error) => error instanceof StagingRefused && /positive staging identification/.test(error.message),
  );
});

test('key that does not belong to the URL project is refused', () => {
  assert.throws(
    () =>
      assertStagingEnvironment(
        env({STAGING_SUPABASE_SERVICE_ROLE_KEY: fakeJwt('zzzzzzzzzzzzzzzzzzzz')}),
      ),
    (error) => error instanceof StagingRefused && /does not belong/.test(error.message),
  );
});

test('missing environment is refused', () => {
  assert.throws(
    () => assertStagingEnvironment({}),
    (error) => error instanceof StagingRefused && /missing required/.test(error.message),
  );
});

test('a valid staging environment is accepted', () => {
  const result = assertStagingEnvironment(env());
  assert.equal(result.ref, STAGING_REF);
  assert.ok(result.restUrl.startsWith(`https://${STAGING_REF}.supabase.co/rest/v1`));
});

test('projectRef only accepts Supabase https hosts', () => {
  assert.equal(projectRef(`https://${STAGING_REF}.supabase.co`), STAGING_REF);
  assert.throws(() => projectRef(`http://${STAGING_REF}.supabase.co`), StagingRefused);
  assert.throws(() => projectRef('https://example.com'), StagingRefused);
});

test('jwtRef reads the ref claim and tolerates malformed keys', () => {
  assert.equal(jwtRef(fakeJwt(STAGING_REF)), STAGING_REF);
  assert.equal(jwtRef('not-a-jwt'), null);
  assert.equal(jwtRef(undefined), null);
});

const directDb = (ref) => `postgresql://postgres:secret@db.${ref}.supabase.co:5432/postgres`;
const poolerDb = (ref) =>
  `postgresql://postgres.${ref}:secret@aws-0-us-east-1.pooler.supabase.com:6543/postgres`;

test('matching direct database URL is accepted', () => {
  const result = assertStagingEnvironment(env({STAGING_DB_URL: directDb(STAGING_REF)}));
  assert.equal(result.ref, STAGING_REF);
});

test('matching pooler database URL is accepted', () => {
  assert.equal(dbUrlRef(poolerDb(STAGING_REF)), STAGING_REF);
  assert.doesNotThrow(() => assertStagingEnvironment(env({STAGING_DB_URL: poolerDb(STAGING_REF)})));
});

test('production database URL is refused even with a staging HTTP target', () => {
  assert.throws(
    () => assertStagingEnvironment(env({STAGING_DB_URL: directDb(PRODUCTION_REF)})),
    (error) => error instanceof StagingRefused && /production database/.test(error.message),
  );
});

test('database URL for another project is refused', () => {
  assert.throws(
    () => assertStagingEnvironment(env({STAGING_DB_URL: directDb('zzzzzzzzzzzzzzzzzzzz')})),
    (error) => error instanceof StagingRefused && /belongs to/.test(error.message),
  );
});

test('dbUrlRef rejects non-Supabase hosts and non-postgres protocols', () => {
  assert.throws(() => dbUrlRef('https://abcdefghijklmnopqrst.supabase.co'), StagingRefused);
  assert.throws(() => dbUrlRef('postgresql://postgres:secret@example.com:5432/postgres'), StagingRefused);
  assert.throws(() => dbUrlRef('not-a-url'), StagingRefused);
});

test('database URL is optional for the HTTP-only integration runner', () => {
  assert.doesNotThrow(() => assertStagingEnvironment(env()));
});
