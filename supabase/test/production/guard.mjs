// Fail-closed guard for the manual production deployment workflow.
//
// This does not authorize a deployment by itself. It refuses to continue
// unless the database URL, the expected project reference, a recent verified
// backup timestamp and STAGING GO evidence all agree.
import {dbUrlRef, PRODUCTION_REFS} from '../staging/guard.mjs';

export class ProductionRefused extends Error {
  constructor(message) {
    super(message);
    this.name = 'ProductionRefused';
  }
}

const MAX_BACKUP_AGE_MS = 24 * 60 * 60 * 1000;
const CLOCK_SKEW_MS = 5 * 60 * 1000;

export const REQUIRED_ENV = [
  'PRODUCTION_DB_URL',
  'PRODUCTION_PROJECT_REF',
  'BACKUP_VERIFIED_AT',
  'STAGING_GO_EVIDENCE',
];

/**
 * Validates the deployment inputs and returns the verified project ref.
 * Never includes the database URL or credentials in an error message.
 */
export function assertProductionTarget(env = process.env, now = Date.now()) {
  const missing = REQUIRED_ENV.filter((name) => !env[name]?.trim());
  if (missing.length > 0) {
    throw new ProductionRefused(
      `missing required production authorization input: ${missing.join(', ')}`,
    );
  }

  const expected = env.PRODUCTION_PROJECT_REF.trim();
  if (!PRODUCTION_REFS.has(expected)) {
    throw new ProductionRefused(
      `PRODUCTION_PROJECT_REF ${expected} is not a recorded production project`,
    );
  }

  const dbRef = dbUrlRef(env.PRODUCTION_DB_URL.trim());
  if (dbRef !== expected) {
    throw new ProductionRefused(
      `PRODUCTION_DB_URL belongs to ${dbRef}, not the expected ${expected}`,
    );
  }

  const backupAt = Date.parse(env.BACKUP_VERIFIED_AT);
  if (!Number.isFinite(backupAt)) {
    throw new ProductionRefused('BACKUP_VERIFIED_AT is not a valid ISO timestamp');
  }
  if (backupAt > now + CLOCK_SKEW_MS) {
    throw new ProductionRefused('BACKUP_VERIFIED_AT is in the future');
  }
  if (now - backupAt > MAX_BACKUP_AGE_MS) {
    throw new ProductionRefused('BACKUP_VERIFIED_AT is older than 24 hours');
  }

  // Evidence must be a verifiable pointer (full commit SHA or URL), not
  // free text anyone can type to satisfy the gate.
  const evidence = env.STAGING_GO_EVIDENCE.trim();
  if (!/^(?:[0-9a-f]{40}|https?:\/\/\S+)$/i.test(evidence)) {
    throw new ProductionRefused(
      'STAGING_GO_EVIDENCE must be a full commit SHA or an https URL identifying the staging GO evidence',
    );
  }

  return {ref: dbRef, backupAt: new Date(backupAt).toISOString()};
}
