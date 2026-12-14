import 'server-only';
import { promises as fs } from 'node:fs';
import path from 'node:path';
import { getAdminEnv } from '@/lib/env';
import type { EvidenceSnapshot } from '@/lib/types';

export interface SnapshotLoadResult {
  snapshot: EvidenceSnapshot | null;
  path: string;
  error: string | null;
  generatedAt: string | null;
}

let cached: { key: string; result: SnapshotLoadResult } | null = null;

function snapshotPath() {
  return path.join(process.cwd(), 'data', 'evidence', 'latest.json');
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
    const result: SnapshotLoadResult = {
      snapshot,
      path: path.relative(process.cwd(), file).replaceAll('\\', '/'),
      error: null,
      generatedAt: snapshot.generatedAt ?? null,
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
