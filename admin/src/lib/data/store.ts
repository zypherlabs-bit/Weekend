import 'server-only';
import { promises as fs } from 'node:fs';
import path from 'node:path';
import { getAdminEnv } from '@/lib/env';

const locks = new Map<string, Promise<unknown>>();

export function dataPath(...segments: string[]): string {
  return path.join(getAdminEnv().dataDir, ...segments);
}

export async function ensureDataDir(...segments: string[]): Promise<string> {
  const directory = dataPath(...segments);
  await fs.mkdir(directory, { recursive: true });
  return directory;
}

async function withLock<T>(key: string, fn: () => Promise<T>): Promise<T> {
  const previous = locks.get(key) ?? Promise.resolve();
  const run = previous.then(fn, fn);
  locks.set(
    key,
    run.catch(() => undefined),
  );
  try {
    return await run;
  } finally {
    if (locks.get(key) === run) locks.delete(key);
  }
}

export async function readJsonFile<T>(filePath: string, fallback: T): Promise<T> {
  try {
    const raw = await fs.readFile(filePath, 'utf8');
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}

export async function writeJsonFile<T>(filePath: string, value: T): Promise<void> {
  await withLock(filePath, async () => {
    await fs.mkdir(path.dirname(filePath), { recursive: true });
    const temp = `${filePath}.${process.pid}.${Date.now()}.tmp`;
    await fs.writeFile(temp, `${JSON.stringify(value, null, 2)}\n`, 'utf8');
    await fs.rename(temp, filePath);
  });
}

export async function appendJsonLine(filePath: string, value: unknown): Promise<void> {
  await withLock(filePath, async () => {
    await fs.mkdir(path.dirname(filePath), { recursive: true });
    await fs.appendFile(filePath, `${JSON.stringify(value)}\n`, 'utf8');
  });
}

export async function readJsonLines<T>(filePath: string, limit = 200): Promise<T[]> {
  try {
    const raw = await fs.readFile(filePath, 'utf8');
    return raw
      .split(/\r?\n/)
      .filter(Boolean)
      .slice(-limit)
      .map((line) => {
        try {
          return JSON.parse(line) as T;
        } catch {
          return null;
        }
      })
      .filter((entry): entry is T => entry !== null)
      .reverse();
  } catch {
    return [];
  }
}

export async function readTextFile(filePath: string): Promise<string | null> {
  try {
    return await fs.readFile(filePath, 'utf8');
  } catch {
    return null;
  }
}
