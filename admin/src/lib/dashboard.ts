import 'server-only';
import { cache } from 'react';
import { loadSnapshot } from '@/lib/evidence';
import { loadManualVerifications } from '@/lib/data/manual';
import { buildReadiness, EMPTY_READINESS } from '@/lib/readiness';
import { loadIssues } from '@/lib/data/issues';
import { listAuditEntries } from '@/lib/data/audit';
import { getReleaseState } from '@/lib/data/releases';
import { buildRecommendations, findingsFromChecks } from '@/lib/findings';

export const loadDashboard = cache(async () => {
  const snapshotResult = await loadSnapshot();
  const [manual, issues, audit, releaseState] = await Promise.all([
    loadManualVerifications(),
    loadIssues(),
    listAuditEntries(100),
    getReleaseState(),
  ]);
  const readiness = snapshotResult.snapshot
    ? buildReadiness(snapshotResult.snapshot, manual)
    : EMPTY_READINESS(snapshotResult.error ?? 'No evidence snapshot.');
  const findings = findingsFromChecks(readiness.checks);
  const recommendations = buildRecommendations(readiness.checks, snapshotResult.snapshot);
  return {
    ...snapshotResult,
    manual,
    readiness,
    findings,
    recommendations,
    issues,
    audit,
    releaseState,
  };
});

export type DashboardData = Awaited<ReturnType<typeof loadDashboard>>;
