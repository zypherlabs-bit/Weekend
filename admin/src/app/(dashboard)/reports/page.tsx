import Link from 'next/link';
import { FileText, Play, Save, ShieldCheck, TerminalSquare } from 'lucide-react';
import { requireSession } from '@/lib/auth/session';
import { loadDashboard } from '@/lib/dashboard';
import { generateReportAction } from '@/app/(dashboard)/actions';
import { listReports, REPORT_TYPES } from '@/lib/reports';
import { formatDateTime, relativeTime } from '@/lib/format';
import { Callout, EmptyState, PageHeader, SectionCard, StatCard } from '@/components/ui';
import { ROLE_RANK } from '@/lib/types';

export const dynamic = 'force-dynamic';

export default async function ReportsPage() {
  const [session, data] = await Promise.all([
    requireSession('/reports'),
    loadDashboard(),
  ]);
  const reports = await listReports();
  const canWrite = ROLE_RANK[session.role] >= ROLE_RANK.admin;

  return (
    <>
      <PageHeader
        eyebrow="Operations"
        title="Audit reports"
        description="Generated from the recorded evidence snapshot. Each report is stored with its decision, counts and the full audit trail."
        actions={
          <>
            <span className="chip">
              <FileText size={12} />
              {reports.length} report(s)
            </span>
            {canWrite ? (
              <form action={generateReportAction}>
                <input type="hidden" name="type" value="full-audit" />
                <button type="submit" className="btn btn-sm">
                  <Play size={13} /> Generate full audit
                </button>
              </form>
            ) : null}
          </>
        }
      />

      <div className="space-y-5">
        <SectionCard
          title="Report types"
          description="All reports are rendered from live evidence at generation time and stored as immutable records."
        >
          <div className="grid gap-2 sm:grid-cols-2 xl:grid-cols-3">
            {REPORT_TYPES.map((type) => (
              <Link
                key={type.id}
                href={`/reports/generate?type=${type.id}`}
                className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3.5 hover:border-[var(--border-strong)] transition-colors"
              >
                <div className="flex items-start gap-2.5 mb-2">
                  <TerminalSquare size={14} className="mt-0.5 shrink-0 faint" />
                  <div className="min-w-0">
                    <div className="text-[0.84rem] font-semibold">{type.label}</div>
                    <div className="text-[0.72rem] leading-relaxed muted">
                      {type.id === 'full-audit' ? 'Everything plus issues, recommendations and audit trail.' : 'Focused report.'}
                    </div>
                  </div>
                </div>
              </Link>
            ))}
          </div>
          <p className="mt-3 text-[0.74rem] leading-relaxed muted">
            Reports are stored under <code className="font-mono text-[0.66rem]">admin/.data/reports/</code> and are
            never committed. The generation form above requires administrator or owner role.
          </p>
        </SectionCard>

        <SectionCard title="Generated reports" description="Most recent first." padded={false}>
          {reports.length ? (
            <div className="table-wrap border-0">
              <table className="table">
                <thead>
                  <tr>
                    <th>Report</th>
                    <th>Type</th>
                    <th>Decision</th>
                    <th>Created</th>
                    <th>By</th>
                    <th />
                  </tr>
                </thead>
                <tbody>
                  {reports.map((report) => (
                    <tr key={report.id}>
                      <td>
                        <div className="strong break-words">{report.title}</div>
                        <div className="mt-0.5 max-w-[300px] font-mono text-[0.66rem] faint">
                          {report.decision} · evidence {formatDateTime(report.evidenceGeneratedAt)}
                        </div>
                      </td>
                      <td>{report.type}</td>
                      <td>
                        <span
                          className={`status-badge ${report.decision === 'GO' ? 'status-pass' : 'status-fail'}`}
                        >
                          {report.decision}
                        </span>
                      </td>
                      <td>{relativeTime(report.createdAt)}</td>
                      <td className="text-[0.72rem]">{report.createdBy}</td>
                      <td>
                        <Link href={`/reports/${report.id}`} className="btn btn-sm">
                          View <FileText size={12} className="ml-1" />
                        </Link>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : (
            <div className="p-5 text-[0.82rem] muted">
              No reports have been generated yet. Generate a full audit or release-readiness report to begin.
            </div>
          )}
        </SectionCard>

        <Callout tone="info" title="PDF export and comparison">
          Every stored report is rendered to Markdown suitable for printing and saving as PDF. A generated report is
          an immutable record of the evidence snapshot at that moment; it never changes even if the snapshot is
          regenerated.
        </Callout>
      </div>
    </>
  );
}
