import Link from 'next/link';
import { Bug, ShieldAlert } from 'lucide-react';
import { loadDashboard } from '@/lib/dashboard';
import { PageHeader } from '@/components/ui';
import { IssueManager } from './IssueManager';

export const dynamic = 'force-dynamic';

export default async function IssuesPage() {
  const { findings, issues } = await loadDashboard();

  return (
    <>
      <PageHeader
        eyebrow="Operations"
        title="Issues & remediation"
        description="Tracked issues plus derived readiness findings. Derived findings cannot be edited here; fix the underlying check and re-run evidence."
        actions={
          <>
            <span className="chip">
              <Bug size={12} />
              {issues.length} tracked
            </span>
            <span className="chip">
              <ShieldAlert size={12} />
              {findings.length} derived
            </span>
          </>
        }
      />
      <IssueManager initialIssues={issues} initialFindings={findings} />
    </>
  );
}
