import 'server-only';
import { headers } from 'next/headers';
import { randomUUID } from 'node:crypto';
import { appendJsonLine, dataPath, readJsonLines } from './store';
import type { AuditEntry, Role } from '@/lib/types';

interface AuditInput {
  actor: string;
  role: Role;
  action: string;
  target: string;
  outcome: 'success' | 'failure' | 'denied';
  detail?: string;
}

function truncate(value: string, length: number) {
  return value.length > length ? `${value.slice(0, length - 1)}…` : value;
}

export async function recordAudit(input: AuditInput): Promise<void> {
  let ip = 'unknown';
  let userAgent = 'unknown';
  try {
    const requestHeaders = await headers();
    ip =
      requestHeaders.get('x-forwarded-for')?.split(',')[0]?.trim() ||
      requestHeaders.get('x-real-ip') ||
      'local';
    userAgent = requestHeaders.get('user-agent') || 'unknown';
  } catch {
    // Audit logging must never break the request.
  }

  const entry: AuditEntry = {
    id: randomUUID(),
    timestamp: new Date().toISOString(),
    actor: input.actor,
    role: input.role,
    action: input.action,
    target: input.target,
    outcome: input.outcome,
    detail: truncate(input.detail ?? '', 600),
    ip,
    userAgent: truncate(userAgent, 200),
  };

  try {
    await appendJsonLine(dataPath('audit-log.jsonl'), entry);
  } catch {
    // A read-only deployment must still serve the dashboard. The Settings page
    // exposes persistence status; it never pretends an audit entry was stored.
  }
}

export async function listAuditEntries(limit = 100): Promise<AuditEntry[]> {
  return readJsonLines<AuditEntry>(dataPath('audit-log.jsonl'), limit);
}
