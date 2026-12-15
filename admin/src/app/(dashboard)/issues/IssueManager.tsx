'use client';

import { useActionState, useState } from 'react';
import { ArrowRight, Bug, ShieldAlert, ShieldCheck } from 'lucide-react';
import {
  createIssueAction,
  type ActionResult,
  updateIssueAction,
} from '@/app/(dashboard)/actions';
import {
  issueStatusLabel,
  ISSUE_PRIORITIES,
  ISSUE_SEVERITIES,
  ISSUE_STATUSES,
  STATUS_OPTIONS,
  SEVERITY_OPTIONS,
  PRIORITY_OPTIONS,
  type Issue,
  type IssuePriority,
  type IssueSeverity,
  type IssueStatus,
} from '@/lib/types';
import { SectionCard, StatusBadge } from '@/components/ui';
import { truncate } from '@/lib/format';
import { isAllowedGithubUrl } from '@/lib/request-security';

const PRIORITY_BADGE: Record<IssuePriority, string> = {
  P0: 'status-fail',
  P1: 'status-warning',
  P2: 'status-neutral',
  P3: 'status-info',
};

const SEVERITY_BADGE: Record<IssueSeverity, string> = {
  critical: 'status-fail',
  high: 'status-warning',
  medium: 'status-neutral',
  low: 'status-info',
  info: 'status-neutral',
};

interface IssueManagerProps {
  initialIssues: Issue[];
  initialFindings: { id: string; title: string; status: string; severity: string; priority: string; ownerAction: boolean; description: string }[];
}

export function IssueManager({ initialIssues, initialFindings }: IssueManagerProps) {
  const [createState, createForm] = useActionState<ActionResult | null, FormData>(createIssueAction, null);
  const [query, setQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState<IssueStatus | 'all'>('all');
  const [priorityFilter, setPriorityFilter] = useState<IssuePriority | 'all'>('all');

  const issues = initialIssues.slice();
  const findings = initialFindings.slice();

  const visible = issues.filter((issue) => {
    const needle = query.trim().toLowerCase();
    if (statusFilter !== 'all' && issue.status !== statusFilter) return false;
    if (priorityFilter !== 'all' && issue.priority !== priorityFilter) return false;
    if (!needle) return true;
    return (
      issue.title.toLowerCase().includes(needle) ||
      issue.description.toLowerCase().includes(needle) ||
      issue.component.toLowerCase().includes(needle) ||
      issue.id.toLowerCase().includes(needle)
    );
  });

  return (
    <div className="space-y-5">
      <SectionCard title="Create an issue" padded={false}>
        <div className="p-4 sm:p-5">
          <form action={createForm} className="space-y-3">
            <div className="grid gap-3 sm:grid-cols-4">
              <div>
                <label className="label">Priority</label>
                <select name="priority" className="select w-full" defaultValue="P2" required>
                  {PRIORITY_OPTIONS.map((p) => (
                    <option key={p} value={p}>{p}</option>
                  ))}
                </select>
              </div>
              <div>
                <label className="label">Severity</label>
                <select name="severity" className="select w-full" defaultValue="medium" required>
                  {SEVERITY_OPTIONS.map((s) => (
                    <option key={s} value={s}>{s}</option>
                  ))}
                </select>
              </div>
              <div>
                <label className="label">Status</label>
                <select name="status" className="select w-full" defaultValue="OPEN" required>
                  {ISSUE_STATUSES.map((s) => (
                    <option key={s} value={s}>{issueStatusLabel(s)}</option>
                  ))}
                </select>
              </div>
              <div>
                <label className="label">Component</label>
                <input name="component" className="input" defaultValue="manual" required minLength={1} maxLength={120} />
              </div>
            </div>
            <div className="grid gap-3 sm:grid-cols-3">
              <div>
                <label className="label">Assigned to</label>
                <input name="assignedTo" className="input" defaultValue="Release owner" required minLength={1} maxLength={120} />
              </div>
              <div>
                <label className="label">Affected version</label>
                <input name="affectedVersion" className="input" defaultValue="2.9.1" />
              </div>
              <div>
                <label className="label">Source</label>
                <input name="source" className="input" defaultValue="Manual triage" />
              </div>
            </div>
            <div>
              <label className="label">Title</label>
              <input name="title" className="input" required minLength={4} maxLength={200} />
            </div>
            <div>
              <label className="label">Description</label>
              <textarea name="description" className="textarea min-h-[90px]" required minLength={10} maxLength={4000} />
            </div>
            <div>
              <label className="label">Reproduction steps</label>
              <textarea name="reproductionSteps" className="textarea min-h-[60px]" />
            </div>
            {createState ? (
              <p className={`rounded-lg border p-2.5 text-[0.74rem] ${createState.ok ? 'border-[var(--success)] bg-[var(--success-soft)] text-success' : 'border-[var(--danger)] bg-[var(--danger-soft)] text-danger'}`}>
                {createState.message}
              </p>
            ) : null}
            <button type="submit" className="btn btn-primary">
              {createState ? 'Recording…' : <><ShieldCheck size={14} className="mr-1.5" /> Create issue</>}
            </button>
          </form>
        </div>
      </SectionCard>

      <SectionCard title="Derived readiness findings" description="Auto-generated from failing readiness checks. Cannot be edited manually.">
        <div className="table-wrap max-h-[340px] overflow-y-auto border-0">
          <table className="table">
            <thead>
              <tr>
                <th>Severity</th>
                <th>Priority</th>
                <th>Finding</th>
                <th>Status</th>
                <th>Owner action</th>
              </tr>
            </thead>
            <tbody>
              {findings.map((finding) => (
                <tr key={finding.id}>
                  <td>
                    <span className={`status-badge ${SEVERITY_BADGE[finding.severity as IssueSeverity]}`}>
                      {finding.severity}
                    </span>
                  </td>
                  <td>
                    <span className={`status-badge ${PRIORITY_BADGE[finding.priority as IssuePriority]}`}>
                      {finding.priority}
                    </span>
                  </td>
                  <td>
                    <div className="strong break-words">{finding.title}</div>
                    <div className="mt-0.5 max-w-[320px] text-[0.7rem] leading-relaxed muted">
                      {truncate(finding.description, 200)}
                    </div>
                  </td>
                  <td><StatusBadge status={finding.status as any} /></td>
                  <td>{finding.ownerAction ? 'Owner' : 'Engineering'}</td>
                </tr>
              ))}
              {findings.length === 0 ? (
                <tr>
                  <td colSpan={5} className="py-10 text-center muted">
                    No derived findings.
                  </td>
                </tr>
              ) : null}
            </tbody>
          </table>
        </div>
        <p className="mt-2 text-[0.7rem] faint">
          {findings.length} finding(s) derived from readiness checks. Address the underlying check on the Readiness page.
        </p>
      </SectionCard>

      <SectionCard title="Tracked issues" description="Manual issues created in the control center. Status updates are audited." padded={false}>
        <div className="flex flex-wrap gap-2.5 mb-3">
          <button
            type="button"
            className={`btn btn-sm ${statusFilter === 'all' ? 'btn-primary' : 'btn-ghost'}`}
            onClick={() => setStatusFilter('all')}
          >
            All
          </button>
          {ISSUE_STATUSES.map((status) => (
            <button
              key={status}
              type="button"
              className={`btn btn-sm ${statusFilter === status ? 'btn-primary' : 'btn-ghost'}`}
              onClick={() => setStatusFilter(status)}
            >
              {issueStatusLabel(status)}
            </button>
          ))}
        </div>
        <div className="relative w-full lg:w-72 mb-3">
          <input
            type="search"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            placeholder="Search issues…"
            className="input pl-9"
            aria-label="Search issues"
          />
        </div>
        <div className="table-wrap max-h-[420px] overflow-y-auto border-0">
          <table className="table">
            <thead>
              <tr>
                <th>ID</th>
                <th>Priority</th>
                <th>Severity</th>
                <th>Title</th>
                <th>Status</th>
                <th>Owner</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {visible.map((issue) => (
                <tr key={issue.id}>
                  <td className="font-mono text-[0.72rem]">{issue.id}</td>
                  <td>
                    <span className={`status-badge ${PRIORITY_BADGE[issue.priority]}`}>{issue.priority}</span>
                  </td>
                  <td>
                    <span className={`status-badge ${SEVERITY_BADGE[issue.severity]}`}>{issue.severity}</span>
                  </td>
                  <td>
                    <div className="strong break-words">{issue.title}</div>
                    <div className="mt-0.5 max-w-[340px] text-[0.7rem] leading-relaxed muted">
                      {truncate(issue.description, 160)}
                    </div>
                  </td>
                  <td>
                    <IssueStatusForm issue={issue} />
                  </td>
                  <td className="text-[0.72rem]">{issue.assignedTo}</td>
                  <td>
                    {issue.githubUrl && isAllowedGithubUrl(issue.githubUrl) ? (
                      <a href={issue.githubUrl} target="_blank" rel="noreferrer noopener" className="link text-[0.72rem]">
                        <ShieldAlert size={12} className="mr-1" /> PR
                      </a>
                    ) : null}
                  </td>
                </tr>
              ))}
              {visible.length === 0 ? (
                <tr>
                  <td colSpan={7} className="py-10 text-center muted">
                    No issues match this filter.
                  </td>
                </tr>
              ) : null}
            </tbody>
          </table>
        </div>
      </SectionCard>
    </div>
  );
}

function IssueStatusForm({ issue }: { issue: Issue }) {
  const [pending, setPending] = useState(false);
  const [updated, setUpdated] = useState(false);

  async function handleSubmit(formData: FormData) {
    await updateIssueAction(null, formData);
    setPending(false);
    setUpdated(true);
    setTimeout(() => setUpdated(false), 2000);
  }

  return (
    <form
      action={handleSubmit}
      className="flex flex-wrap items-center gap-1.5"
      onSubmit={(event) => {
        event.preventDefault();
        const formData = new FormData(event.currentTarget);
        void handleSubmit(formData);
      }}
    >
      <input type="hidden" name="id" value={issue.id} />
      <select name="status" className="select w-auto min-w-[120px]" defaultValue={issue.status} required>
        {ISSUE_STATUSES.map((status) => (
          <option key={status} value={status}>{issueStatusLabel(status)}</option>
        ))}
      </select>
      <input name="assignedTo" className="input w-auto min-w-[110px]" defaultValue={issue.assignedTo} />
      {updated ? (
        <span className="text-[0.7rem] text-success">Updated</span>
      ) : null}
      <button type="submit" className="btn btn-sm" disabled={pending}>
        {pending ? '…' : <ArrowRight size={12} />}
      </button>
    </form>
  );
}
