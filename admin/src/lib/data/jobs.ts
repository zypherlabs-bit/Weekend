import 'server-only';
import { spawn } from 'node:child_process';
import { promises as fs } from 'node:fs';
import path from 'node:path';
import { randomUUID } from 'node:crypto';
import { dataPath, ensureDataDir, readJsonFile, writeJsonFile } from './store';
import type { JobRecord } from '@/lib/types';

const FILE = () => dataPath('jobs.json');
const MAX_JOBS = 50;

export type JobKind = JobRecord['kind'];

function scriptFor(kind: JobKind): { script: string; args: string[] } {
  const root = process.cwd();
  if (kind === 'audit') {
    return {
      script: path.join(root, 'scripts', 'collect-evidence.mjs'),
      args: ['--download-release'],
    };
  }
  return {
    script: path.join(root, 'scripts', 'run-tests.mjs'),
    args: ['--kind', kind === 'flutter-tests' ? 'flutter' : 'python'],
  };
}

export async function loadJobs(): Promise<JobRecord[]> {
  const jobs = await readJsonFile<JobRecord[]>(FILE(), []);
  let changed = false;
  const now = Date.now();
  for (const job of jobs) {
    if (job.status === 'running' && now - new Date(job.startedAt).getTime() > 30 * 60 * 1000) {
      job.status = 'failed';
      job.finishedAt = new Date().toISOString();
      job.outputTail = `${job.outputTail}\nMarked failed: the server restarted or the job exceeded 30 minutes.`;
      changed = true;
    }
  }
  if (changed) await writeJsonFile(FILE(), jobs);
  return jobs.sort((a, b) => b.startedAt.localeCompare(a.startedAt));
}

export async function getJob(id: string): Promise<JobRecord | null> {
  const jobs = await loadJobs();
  return jobs.find((job) => job.id === id) ?? null;
}

export async function jobLogTail(id: string, bytes = 6000): Promise<string> {
  try {
    const file = dataPath('jobs', `${id}.log`);
    const handle = await fs.open(file, 'r');
    const stat = await handle.stat();
    const length = Math.min(bytes, stat.size);
    const buffer = Buffer.alloc(length);
    await handle.read(buffer, 0, length, Math.max(0, stat.size - length));
    await handle.close();
    return buffer.toString('utf8');
  } catch {
    return '';
  }
}

export async function startJob(kind: JobKind, startedBy: string): Promise<JobRecord> {
  const jobs = await loadJobs();
  const active = jobs.find((job) => job.kind === kind && (job.status === 'running' || job.status === 'queued'));
  if (active) throw new Error(`A ${kind} job is already running (${active.id}).`);

  await ensureDataDir('jobs');
  const id = `job_${randomUUID().slice(0, 8)}`;
  const { script, args } = scriptFor(kind);
  const logFile = dataPath('jobs', `${id}.log`);
  const handle = await fs.open(logFile, 'a');
  const startedAt = new Date().toISOString();
  const job: JobRecord = {
    id,
    kind,
    status: 'running',
    startedAt,
    finishedAt: null,
    startedBy,
    command:
      kind === 'audit'
        ? 'node scripts/collect-evidence.mjs --download-release'
        : `node scripts/run-tests.mjs --kind ${kind === 'flutter-tests' ? 'flutter' : 'python'}`,
    outputTail: '',
    exitCode: null,
  };
  jobs.unshift(job);
  await writeJsonFile(FILE(), jobs.slice(0, MAX_JOBS));

  // A8: job children run repository test/evidence scripts. They must NOT
  // inherit the server's secrets (session secret, password hashes, TOTP
  // secrets, GitHub/Supabase tokens) - pass an explicit allowlist only.
  const childEnv: Record<string, string | undefined> = {};
  for (const key of [
    'PATH', 'PATHEXT', 'SystemRoot', 'ComSpec', 'TEMP', 'TMP', 'TMPDIR',
    'HOME', 'USERPROFILE', 'LANG', 'LC_ALL', 'TZ', 'NUMBER_OF_PROCESSORS',
    'PROCESSOR_ARCHITECTURE', 'NODE_ENV',
  ]) {
    if (process.env[key] !== undefined) childEnv[key] = process.env[key];
  }
  childEnv.REPO_ROOT = process.env.REPO_ROOT || path.resolve(process.cwd(), '..');

  const child = spawn(process.execPath, [script, ...args], {
    cwd: process.cwd(),
    env: childEnv as NodeJS.ProcessEnv,
    stdio: ['ignore', handle.fd, handle.fd],
    windowsHide: true,
  });

  const timeout = setTimeout(() => {
    try {
      child.kill();
    } catch {
      // ignore
    }
  }, 20 * 60 * 1000);
  timeout.unref?.();

  child.on('error', async (error) => {
    clearTimeout(timeout);
    await handle.close().catch(() => undefined);
    await finishJob(id, 'failed', -1, `Failed to start: ${error.message}`);
  });

  child.on('exit', async (code) => {
    clearTimeout(timeout);
    await handle.close().catch(() => undefined);
    const tail = await jobLogTail(id);
    await finishJob(id, code === 0 ? 'succeeded' : 'failed', code, tail);
  });

  return job;
}

async function finishJob(id: string, status: JobRecord['status'], exitCode: number | null, tail: string) {
  const jobs = await loadJobs();
  const index = jobs.findIndex((job) => job.id === id);
  if (index < 0) return;
  jobs[index] = {
    ...jobs[index],
    status,
    exitCode,
    finishedAt: new Date().toISOString(),
    outputTail: tail.slice(-6000),
  };
  await writeJsonFile(FILE(), jobs);
}
