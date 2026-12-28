import { requireSession } from '@/lib/auth/session';
import { loadDashboard } from '@/lib/dashboard';
import { ReadinessExplorer } from '@/components/readiness-explorer';
import { PageHeader, SectionCard, StatusBadge } from '@/components/ui';
import { formatDateTime } from '@/lib/format';
import { ROLE_RANK } from '@/lib/types';

export const dynamic = 'force-dynamic';

export default async function ReadinessPage() {
  const [session, data] = await Promise.all([requireSession('/readiness'), loadDashboard()]);
  const { readiness, snapshot } = data;
  const canWrite = ROLE_RANK[session.role] >= ROLE_RANK.admin;

  return (
    <>
      <PageHeader
        eyebrow="Release gate"
        title="Release readiness"
        description="The 26 mandatory checks required before any Play submission. Machine evidence cannot be overridden manually; only checks marked manual can carry a recorded human verification."
        actions={
          <>
            <span className="chip">snapshot {snapshot ? formatDateTime(snapshot.generatedAt) : 'missing'}</span>
            <span className={`status-badge ${readiness.decision === 'GO' ? 'status-pass' : 'status-fail'}`}>
              {readiness.decision}
            </span>
          </>
        }
      />

      {!snapshot ? (
        <SectionCard title="Evidence unavailable">
          <p className="text-[0.84rem] muted">
            {data.error ?? 'Generate the evidence snapshot before reviewing readiness.'}
          </p>
          <code className="mt-3 block rounded-lg border border-[var(--border)] bg-[var(--surface)] px-3 py-2 font-mono text-[0.76rem]">
            cd admin && npm run evidence
          </code>
        </SectionCard>
      ) : (
        <div className="space-y-5">
          {data.stale && (
            <SectionCard
              title="Evidence is stale"
              description={
                data.stalenessReasons?.length
                  ? data.stalenessReasons.join(' ')
                  : 'Re-run the evidence collector so readiness reflects the current repository state.'
              }
            >
              <code className="mt-3 block rounded-lg border border-[var(--border)] bg-[var(--surface)] px-3 py-2 font-mono text-[0.76rem]">
                cd admin && npm run evidence
              </code>
            </SectionCard>
          )}
          <div className="grid gap-3 sm:grid-cols-3 xl:grid-cols-6">
            {[
              { label: 'Total', value: readiness.checks.length, status: null },
              { label: 'PASS', value: readiness.counts.PASS, status: 'PASS' as const },
              { label: 'FAIL', value: readiness.counts.FAIL, status: 'FAIL' as const },
              { label: 'BLOCKED', value: readiness.counts.BLOCKED, status: 'BLOCKED' as const },
              { label: 'NOT TESTED', value: readiness.counts.NOT_TESTED, status: 'NOT_TESTED' as const },
              { label: 'ACCEPTED RISK', value: readiness.counts.ACCEPTED_RISK, status: 'ACCEPTED_RISK' as const },
            ].map((entry) => (
              <div key={entry.label} className="card p-3.5">
                <div className="eyebrow">{entry.label}</div>
                <div className="mt-1.5 flex items-end justify-between gap-2">
                  <span className="metric-value">{entry.value}</span>
                  {entry.status ? <StatusBadge status={entry.status} /> : null}
                </div>
              </div>
            ))}
          </div>

          <div className="grid gap-2 sm:grid-cols-2 xl:grid-cols-4">
            {readiness.categories.map((category) => (
              <div key={category.category} className="card-flat flex items-center justify-between gap-3 px-3.5 py-3">
                <div>
                  <div className="text-[0.78rem] font-semibold">{category.category}</div>
                  <div className="font-mono text-[0.66rem] faint">
                    {category.passed}/{category.total} passed · {category.mandatoryPassed}/{category.mandatoryTotal} mandatory
                  </div>
                </div>
                <StatusBadge status={category.status} />
              </div>
            ))}
          </div>

          <SectionCard
            title="All mandatory checks"
            description={`Coverage ${readiness.evidenceCoverage.percent}% — ${readiness.evidenceCoverage.formula}`}
            padded={false}
          >
            <div className="p-4 sm:p-5">
              <ReadinessExplorer checks={readiness.checks} canWrite={canWrite} />
            </div>
          </SectionCard>

          {!canWrite ? (
            <p className="text-[0.74rem] muted">
              Your viewer role can inspect evidence but cannot record manual verification, issues or release decisions.
            </p>
          ) : null}
        </div>
      )}
    </>
  );
}
