// Fail-closed environment guard for the Weekend staging test suite.
//
// The suite must never touch production. Positive identification is required:
//   * STAGING_SUPABASE_URL must be an https://<ref>.supabase.co URL,
//   * <ref> must be listed in STAGING_ALLOWED_PROJECT_REFS,
//   * <ref> must not be a known production project,
//   * the anon and service-role keys must be JWTs whose `ref` claim matches,
//   * when STAGING_DB_URL is present it must identify the same project (direct
//     db.<ref>.supabase.co host or the postgres.<ref> pooler username).
//
// The runner intentionally does NOT read `.env` and does NOT fall back to the
// generic SUPABASE_* variables: on a developer machine those point at
// production.

/** Supabase projects that are production. Never test against these. */
export const PRODUCTION_REFS = new Set(['ocypgybqfushqfzisnvs']);

export const REQUIRED_ENV = [
  'STAGING_SUPABASE_URL',
  'STAGING_SUPABASE_ANON_KEY',
  'STAGING_SUPABASE_SERVICE_ROLE_KEY',
  'STAGING_ALLOWED_PROJECT_REFS',
];

export class StagingRefused extends Error {
  constructor(message) {
    super(message);
    this.name = 'StagingRefused';
  }
}

export function projectRef(rawUrl) {
  let url;
  try {
    url = new URL(rawUrl);
  } catch {
    throw new StagingRefused('STAGING_SUPABASE_URL is not a valid URL');
  }
  if (url.protocol !== 'https:') {
    throw new StagingRefused('STAGING_SUPABASE_URL must use https');
  }
  const match = url.hostname.match(/^([a-z0-9]+)\.supabase\.co$/);
  if (!match) {
    throw new StagingRefused(
      `STAGING_SUPABASE_URL host ${url.hostname} is not a Supabase project host`,
    );
  }
  return match[1];
}

/**
 * Reads the project ref from a Supabase database URL without connecting.
 *
 * Supabase exposes direct connections at db.<ref>.supabase.co and pooled
 * connections at *.pooler.supabase.com with the username postgres.<ref>.
 */
export function dbUrlRef(rawUrl) {
  let url;
  try {
    url = new URL(rawUrl);
  } catch {
    throw new StagingRefused('STAGING_DB_URL is not a valid URL');
  }
  if (url.protocol !== 'postgres:' && url.protocol !== 'postgresql:') {
    throw new StagingRefused('STAGING_DB_URL must be a postgres:// URL');
  }
  const direct = url.hostname.match(/^db\.([a-z0-9]+)\.supabase\.co$/);
  if (direct) return direct[1];
  if (url.hostname.endsWith('.pooler.supabase.com')) {
    const user = decodeURIComponent(url.username || '');
    const pooled = user.match(/^postgres\.([a-z0-9]+)$/);
    if (pooled) return pooled[1];
    throw new StagingRefused(
      'STAGING_DB_URL pooler username does not identify a Supabase project',
    );
  }
  throw new StagingRefused(
    `STAGING_DB_URL host ${url.hostname} is not a Supabase database endpoint`,
  );
}

/** Reads the project ref from a Supabase JWT without verifying it. */
export function jwtRef(key) {
  if (typeof key !== 'string') return null;
  const parts = key.split('.');
  if (parts.length !== 3) return null;
  try {
    const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'));
    return typeof payload.ref === 'string' ? payload.ref : null;
  } catch {
    return null;
  }
}

/**
 * Validates the environment and returns the connection details.
 * Throws StagingRefused when the target cannot be positively identified as
 * staging. Never returns a production configuration.
 */
export function assertStagingEnvironment(env = process.env) {
  const missing = REQUIRED_ENV.filter((name) => !env[name]?.trim());
  if (missing.length > 0) {
    throw new StagingRefused(
      `missing required staging environment: ${missing.join(', ')}`,
    );
  }

  const url = env.STAGING_SUPABASE_URL.trim().replace(/\/+$/, '');
  const ref = projectRef(url);

  if (PRODUCTION_REFS.has(ref)) {
    throw new StagingRefused(`refusing to run against production project ${ref}`);
  }

  const allowed = env.STAGING_ALLOWED_PROJECT_REFS.split(',')
    .map((value) => value.trim())
    .filter(Boolean);
  if (!allowed.includes(ref)) {
    throw new StagingRefused(
      `project ${ref} is not in STAGING_ALLOWED_PROJECT_REFS; ` +
        'positive staging identification failed',
    );
  }

  const anonKey = env.STAGING_SUPABASE_ANON_KEY.trim();
  const serviceKey = env.STAGING_SUPABASE_SERVICE_ROLE_KEY.trim();
  for (const [name, key] of [
    ['STAGING_SUPABASE_ANON_KEY', anonKey],
    ['STAGING_SUPABASE_SERVICE_ROLE_KEY', serviceKey],
  ]) {
    const keyRef = jwtRef(key);
    if (keyRef && PRODUCTION_REFS.has(keyRef)) {
      throw new StagingRefused(`${name} belongs to production project ${keyRef}`);
    }
    if (keyRef !== ref) {
      throw new StagingRefused(
        `${name} does not belong to ${ref} (ref claim: ${keyRef ?? 'none'})`,
      );
    }
  }

  if (anonKey === serviceKey) {
    throw new StagingRefused(
      'STAGING_SUPABASE_ANON_KEY and STAGING_SUPABASE_SERVICE_ROLE_KEY are identical',
    );
  }

  // The migration workflow uses STAGING_DB_URL directly, so it must identify
  // the same project as the HTTP target. Without this a staging URL plus a
  // production database URL would pass the guard and push to production.
  if (env.STAGING_DB_URL?.trim()) {
    const dbRef = dbUrlRef(env.STAGING_DB_URL.trim());
    if (PRODUCTION_REFS.has(dbRef)) {
      throw new StagingRefused(`refusing to run against production database ${dbRef}`);
    }
    if (dbRef !== ref) {
      throw new StagingRefused(
        `STAGING_DB_URL belongs to ${dbRef}, not ${ref}`,
      );
    }
  }

  return {
    url,
    ref,
    anonKey,
    serviceKey,
    restUrl: `${url}/rest/v1`,
    authUrl: `${url}/auth/v1`,
    storageUrl: `${url}/storage/v1`,
    functionsUrl: `${url}/functions/v1`,
    realtimeUrl: `${url.replace(/^https/, 'wss')}/realtime/v1`,
  };
}

/** Removes anything that looks like a credential from log output. */
export function redact(value) {
  return String(value ?? '')
    .replace(/eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/g, '[redacted-jwt]')
    .replace(/sb_[A-Za-z0-9_-]{10,}/g, '[redacted-key]')
    .replace(/postgres(ql)?:\/\/[^\s]+/gi, '[redacted-db-url]');
}
