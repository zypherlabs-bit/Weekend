import 'server-only';
import { headers } from 'next/headers';
import { randomUUID } from 'node:crypto';
import { appendJsonLine, dataPath, readJsonLines } from './store';
import { trustedClientIp } from '@/lib/request-security';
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

/**
 * Appends one audit entry. Returns true when the entry was persisted.
 * Privileged mutations check the result and surface a persistence failure
 * to the operator instead of proceeding silently unaudited (A4); the
 * swallow-and-continue behaviour remains only where a caller explicitly
 * ignores the return value.
 */
export async function recordAudit(input: AuditInput): Promise<boolean> {
  let ip = 'unknown';
  let userAgent = 'unknown';
  try {
    const requestHeaders = await headers();
    ip = trustedClientIp(requestHeaders);
    userAgent = requestHeaders.get('user-agent') || 'unknown';
  } catch {
    // No request context (scripts/tests): still record with placeholders.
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
    return true;
  } catch (error) {
    console.error('audit write failed:', (error as Error).message);
    return false;
  }
}

export async function listAuditEntries(limit = 100): Promise<AuditEntry[]> {
  return readJsonLines<AuditEntry>(dataPath('audit-log.jsonl'), limit);
}
