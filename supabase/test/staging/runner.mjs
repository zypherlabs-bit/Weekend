#!/usr/bin/env node
// Weekend staging integration runner.
//
// Requires a positively identified STAGING Supabase project (see guard.mjs).
// It never reads .env, never falls back to SUPABASE_* variables and refuses a
// production URL or key. Test data is synthetic: users are created with a
// per-run identifier and only those ids are deleted at the end.
//
// Usage:
//   STAGING_SUPABASE_URL=... STAGING_SUPABASE_ANON_KEY=... \
//   STAGING_SUPABASE_SERVICE_ROLE_KEY=... STAGING_ALLOWED_PROJECT_REFS=<ref> \
//   node supabase/test/staging/runner.mjs
import {randomUUID} from 'node:crypto';
import {mkdirSync, readdirSync, writeFileSync} from 'node:fs';
import {dirname, join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {assertStagingEnvironment, redact, StagingRefused} from './guard.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const repoRoot = join(here, '..', '..', '..');

let env;
try {
  env = assertStagingEnvironment();
} catch (error) {
  if (error instanceof StagingRefused) {
    console.error(`STAGING REFUSED: ${error.message}`);
    process.exit(2);
  }
  throw error;
}

const runId = `stg-${new Date().toISOString().replace(/[-:TZ.]/g, '').slice(0, 14)}-${randomUUID().slice(0, 8)}`;
const password = `Stg-${randomUUID()}-a9Z!`;
const results = [];
const trackedUsers = [];

function record(suite, name, ok, detail = null) {
  results.push({suite, name, ok: Boolean(ok), detail: detail === null ? null : redact(detail)});
  const mark = ok ? 'PASS' : 'FAIL';
  console.log(`${mark} [${suite}] ${name}${detail ? ` | ${redact(detail)}` : ''}`);
}

async function request(base, path, options = {}) {
  const {method = 'GET', token, body, service = false, headers = {}} = options;
  const key = service ? env.serviceKey : env.anonKey;
  const requestHeaders = {apikey: key, ...headers};
  if (token) requestHeaders.Authorization = `Bearer ${token}`;
  else if (service) requestHeaders.Authorization = `Bearer ${key}`;
  if (body !== undefined) requestHeaders['Content-Type'] ??= 'application/json';

  const response = await fetch(base + path, {
    method,
    headers: requestHeaders,
    body:
      body === undefined
        ? undefined
        : typeof body === 'string' || body instanceof Uint8Array
          ? body
          : JSON.stringify(body),
  });
  const text = await response.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    // Non-JSON response (storage errors are often plain text).
  }
  return {status: response.status, text, json, headers: response.headers};
}

async function createUser(label) {
  const email = `weekend-${runId}-${label}@example.test`;
  const response = await request(env.authUrl, '/admin/users', {
    method: 'POST',
    service: true,
    body: {
      email,
      password,
      email_confirm: true,
      user_metadata: {weekend_staging_test_run: runId},
    },
  });
  if (![200, 201].includes(response.status)) {
    throw new Error(`could not create staging user ${label}: HTTP ${response.status} ${redact(response.text)}`);
  }
  const user = {id: response.json.id, email, label};
  trackedUsers.push(user);
  return user;
}

async function signIn(user) {
  const response = await request(env.authUrl, '/token?grant_type=password', {
    method: 'POST',
    body: {email: user.email, password},
  });
  if (response.status !== 200 || !response.json?.access_token) {
    throw new Error(`sign-in failed for ${user.label}: HTTP ${response.status} ${redact(response.text)}`);
  }
  return response.json;
}

const ctx = {
  env,
  runId,
  password,
  results,
  record,
  request,
  signIn,
  createUser,
  sleep: (ms) => new Promise((resolve) => setTimeout(resolve, ms)),
};

let fatal = null;
try {
  for (const label of ['a', 'b', 'c']) {
    ctx.users ??= {};
    ctx.users[label] = await createUser(label);
  }

  const suiteDir = join(here, 'suites');
  const suiteFiles = readdirSync(suiteDir).filter((file) => file.endsWith('.mjs')).sort();
  for (const file of suiteFiles) {
    const suite = await import(new URL(`./suites/${file}`, import.meta.url));
    console.log(`\n=== ${suite.name ?? file} ===`);
    try {
      await suite.run(ctx);
    } catch (error) {
      record(suite.name ?? file, 'suite did not abort cleanly', false, error?.message ?? String(error));
    }
  }
} catch (error) {
  fatal = error;
  console.error(`FATAL: ${redact(error?.message ?? error)}`);
} finally {
  // Cleanup is restricted to auth user ids created by this run. No broad
  // statement, no email pattern deletion, no production fallback.
  for (const user of trackedUsers) {
    const response = await request(env.authUrl, `/admin/users/${user.id}`, {
      method: 'DELETE',
      service: true,
    });
    if (![200, 204, 404].includes(response.status)) {
      console.error(`cleanup failed for test user ${user.id}: HTTP ${response.status}`);
    }
  }
}

const failed = results.filter((result) => !result.ok);
const outputDir = join(repoRoot, 'reports', 'staging');
mkdirSync(outputDir, {recursive: true});
const outputFile = join(outputDir, `staging_test_results_${runId}.json`);
writeFileSync(
  outputFile,
  JSON.stringify(
    {
      runId,
      projectRef: env.ref,
      executedAt: new Date().toISOString(),
      fatal: fatal ? redact(fatal.message) : null,
      totals: {checks: results.length, passed: results.length - failed.length, failed: failed.length},
      results,
    },
    null,
    2,
  ) + '\n',
);

console.log(`\n${results.length - failed.length}/${results.length} checks passed, ${failed.length} failed`);
console.log(`Results: ${outputFile}`);
if (fatal || failed.length > 0) process.exitCode = 1;
