import Link from 'next/link';
import { Play, Save, ShieldCheck } from 'lucide-react';
import { requireSession } from '@/lib/auth/session';
import { loadDashboard } from '@/lib/dashboard';
import { generateReportAction } from '@/app/(dashboard)/actions';
import { ROLE_RANK } from '@/lib/types';
import { Callout, PageHeader } from '@/components/ui';

export const dynamic = 'force-dynamic';

export default async function GenerateReportPage({ searchParams }: { searchParams: Promise<{ type?: string }> }) {
  const [session] = await Promise.all([
    requireSession('/reports/generate'),
    loadDashboard(),
  ]);
  const params = await searchParams;
  const type = (params.type ?? 'release-readiness') as any;
  const canWrite = ROLE_RANK[session.role] >= ROLE_RANK.admin;

  if (!canWrite) {
    return (
      <>
        <PageHeader eyebrow="Operations" title="Generate report" description="Create an audit report from the current evidence." />
        <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-8 text-center">
          <ShieldCheck size={20} className="mb-3 block shrink-0 text-blocked" />
          <h2 className="text-xl font-bold">Administrator or owner required</h2>
          <p className="mt-2 text-[var(--text-secondary)]">Your viewer role cannot generate reports.</p>
          <Link href="/reports" className="mt-4 inline-flex items-center gap-1 text-[0.78rem] font-semibold text-accent hover:underline">
            View existing reports
          </Link>
        </div>
      </>
    );
  }

  return (
    <>
      <PageHeader
        eyebrow="Operations"
        title="Generate report"
        description={`Generate a ${type.replace('-', ' ')} report from the current evidence snapshot.`}
      />
      <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-6 sm:p-8">
        <form action={generateReportAction} className="space-y-3">
          <input type="hidden" name="type" value={type} />
          <div className="flex flex-wrap items-center gap-3">
            <label className="label">Report type</label>
            <select name="type" className="select w-auto min-w-[200px]" defaultValue={type} required>
              <option value="release-readiness">Release readiness</option>
              <option value="security">Security centre</option>
              <option value="backend">Backend health</option>
              <option value="play-compliance">Google Play compliance</option>
              <option value="performance">Performance</option>
              <option value="full-audit">Full release audit</option>
            </select>
            <button type="submit" className="btn btn-primary">
              {type === 'full-audit' ? <><Play size={13} className="mr-1.5" /> Full audit</> : <><ShieldCheck size={13} className="mr-1.5" /> Generate</>}
            </button>
          </div>
        </form>
        <Callout tone="info" title="What happens next">
          The report is rendered from the current evidence snapshot, stored under
          <code className="font-mono text-[0.66rem]">admin/.data/reports/</code>, and you are redirected to its view
          page. No Play upload or signing operation is performed.
        </Callout>
      </div>
    </>
  );
}
