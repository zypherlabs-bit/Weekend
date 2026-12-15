import 'server-only';
import { promises as fs } from 'node:fs';
import { execSync } from 'node:child_process';
import path from 'node:path';
import { getAdminEnv } from '@/lib/env';
import { policy } from '@/lib/config';
import type { EvidenceSnapshot } from '@/lib/types';

export interface SnapshotLoadResult {
  snapshot: EvidenceSnapshot | null;
  path: string;
  error: string | null;
  generatedAt: string | null;
  /** True when the snapshot can no longer be treated as current evidence. */
  stale: boolean;
  /** Human-readable reasons why the snapshot is stale, if any. */
  stalenessReasons: string[];
}

let cached: { key: string; result: SnapshotLoadResult } | null = null;

function snapshotPath() {
  return path.join(process.cwd(), 'data', 'evidence', 'latest.json');
}

/** Current repository HEAD, or null when git is unavailable. */
function currentHeadSha(): string | null {
  try {
    return execSync('git rev-parse HEAD', {
      cwd: process.cwd(),
      encoding: 'utf8',
      windowsHide: true,
    })
      .trim()
      || null;
  } catch {
    return null;
  }
}

/** Days elapsed since an ISO timestamp, or null when it cannot be parsed. */
function daysSince(iso: string | null): number | null {
  if (!iso) return null;
  const ms = Date.now() - new Date(iso).getTime();
  return Number.isFinite(ms) ? ms / (1000 * 60 * 60 * 24) : null;
}

/** Reasons the snapshot may no longer reflect the current repository state. */
function snapshotStaleness(snapshot: EvidenceSnapshot): string[] {
  const reasons: string[] = [];
  const current = currentHeadSha();
  if (
    current &&
    snapshot.repo.head.sha &&
    current !== snapshot.repo.head.sha
  ) {
    reasons.push(
      `Repository HEAD changed since evidence was generated (snapshot ${snapshot.repo.head.sha.slice(0, 8)}, current ${current.slice(0, 8)}). Re-run \`npm run evidence\`.`,
    );
  }
  const age = daysSince(snapshot.generatedAt);
  if (age != null && age > policy.manualVerificationMaxAgeDays) {
    reasons.push(
      `Evidence is ${Math.round(age)} days old (maximum ${policy.manualVerificationMaxAgeDays}). Re-run \`npm run evidence\`.`,
    );
  }
  return reasons;
}

export async function loadSnapshot(): Promise<SnapshotLoadResult> {
  const file = snapshotPath();
  let key = 'missing';
  try {
    const stat = await fs.stat(file);
    key = `${stat.mtimeMs}:${stat.size}`;
  } catch {
    key = 'missing';
  }
  if (cached && cached.key === key && process.env.NODE_ENV !== 'development') {
    return cached.result;
  }
  try {
    const raw = await fs.readFile(file, 'utf8');
    const snapshot = JSON.parse(raw) as EvidenceSnapshot;
    const stalenessReasons = snapshotStaleness(snapshot);
    const result: SnapshotLoadResult = {
      snapshot,
      path: path.relative(process.cwd(), file).replaceAll('\\', '/'),
      error: null,
      generatedAt: snapshot.generatedAt ?? null,
      stale: stalenessReasons.length > 0,
      stalenessReasons,
    };
    cached = { key, result };
    return result;
  } catch (error) {
    const result: SnapshotLoadResult = {
      snapshot: null,
      path: path.relative(process.cwd(), file).replaceAll('\\', '/'),
      error:
        (error as NodeJS.ErrnoException).code === 'ENOENT'
          ? 'No evidence snapshot has been generated yet. Run npm run evidence.'
          : `Evidence snapshot could not be parsed: ${(error as Error).message}`,
      generatedAt: null,
      stale: true,
      stalenessReasons: ['No evidence snapshot is available.'],
    };
    cached = { key, result };
    return result;
  }
}

export function requireSnapshot(snapshot: EvidenceSnapshot | null): asserts snapshot is EvidenceSnapshot {
  if (!snapshot) {
    throw new Error(
      'The evidence snapshot is missing. Run `npm run evidence` in admin/ before reviewing release readiness.',
    );
  }
}

export function dataDirectory() {
  return getAdminEnv().dataDir;
}
