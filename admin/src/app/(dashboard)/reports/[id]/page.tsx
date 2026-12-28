import Link from 'next/link';
import { FileText, Save, ShieldCheck, TerminalSquare } from 'lucide-react';
import { notFound, redirect } from 'next/navigation';
import { requireSession } from '@/lib/auth/session';
import { getReport } from '@/lib/reports';
import ReactMarkdown from 'react-markdown';
import remarkGfm from 'remark-gfm';
import { PageHeader, SectionCard } from '@/components/ui';
import { formatDateTime } from '@/lib/format';

export const dynamic = 'force-dynamic';

export default async function ReportViewPage({ params }: { params: Promise<{ id: string }> }) {
  const session = await requireSession('/reports');
  const { id } = await params;
  const report = await getReport(id);
  if (!report) notFound();

  return (
    <>
      <PageHeader
        eyebrow="Operations"
        title="Audit report"
        description={`Generated ${formatDateTime(report.createdAt)} UTC by ${report.createdBy} (${report.role}).`}
        actions={
          <>
            <Link href="/reports" className="btn btn-sm">
              Back to reports <ShieldCheck size={12} />
            </Link>
            <form action="/reports/generate?type=full-audit">
              <button type="submit" className="btn btn-sm">
                <TerminalSquare size={12} className="mr-1" /> Regenerate
              </button>
            </form>
          </>
        }
      />

      <div className="space-y-5">
        <SectionCard title="Report summary" description="The decision and evidence snapshot used at generation time.">
          <div className="grid gap-3 sm:grid-cols-4">
            <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
              <div className="eyebrow">Decision</div>
              <div className={`mt-1 status-badge ${report.decision === 'GO' ? 'status-pass' : 'status-fail'}`}>
                {report.decision}
              </div>
            </div>
            <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
              <div className="eyebrow">Type</div>
              <div className="mt-1 font-mono text-[0.72rem]">{report.type}</div>
            </div>
            <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
              <div className="eyebrow">Generated</div>
              <div className="mt-1 font-mono text-[0.68rem]">{formatDateTime(report.createdAt)}</div>
            </div>
            <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
              <div className="eyebrow">Actor</div>
              <div className="mt-1 font-mono text-[0.68rem]">{report.createdBy}</div>
            </div>
          </div>
          <div className="mt-3">
            <div className="eyebrow mb-1.5">Evidence coverage</div>
            <table className="table">
              <thead>
                <tr>
                  <th>PASS</th>
                  <th>FAIL</th>
                  <th>BLOCKED</th>
                  <th>NOT TESTED</th>
                  <th>ACCEPTED RISK</th>
                </tr>
              </thead>
              <tbody>
                <tr>
                  <td className="font-mono text-[0.72rem]">{report.checkCounts.PASS}</td>
                  <td className="font-mono text-[0.72rem]">{report.checkCounts.FAIL}</td>
                  <td className="font-mono text-[0.72rem]">{report.checkCounts.BLOCKED}</td>
                  <td className="font-mono text-[0.72rem]">{report.checkCounts.NOT_TESTED}</td>
                  <td className="font-mono text-[0.72rem]">{report.checkCounts.ACCEPTED_RISK}</td>
                </tr>
              </tbody>
            </table>
          </div>
        </SectionCard>

        <SectionCard title="Report body" padded={false}>
          <div className="p-4 sm:p-5 prose-weekend max-w-none">
            <ReactMarkdown remarkPlugins={[remarkGfm]}>{report.markdown}</ReactMarkdown>
          </div>
          <div className="mt-4 border-t border-[var(--border)] pt-3 text-[0.68rem] leading-relaxed muted">
            <div className="flex items-start gap-2">
              <Save size={13} className="mt-0.5 shrink-0" />
              <span>
                Saved as{' '}
                <code className="font-mono text-[0.66rem]">{report.fileName}</code>
                under <code className="font-mono text-[0.66rem]">admin/.data/reports/</code>. It is not committed to
                git.
              </span>
            </div>
          </div>
        </SectionCard>
      </div>
    </>
  );
}
