'use client';

import { useActionState, useMemo, useState } from 'react';
import { ChevronDown, ClipboardCheck, Search, ShieldQuestion } from 'lucide-react';
import {
  clearManualVerificationAction,
  recordManualVerificationAction,
  type ActionResult,
} from '@/app/(dashboard)/actions';
import { EvidenceList, StatusBadge } from '@/components/ui';
import { formatDateTime } from '@/lib/format';
import { STATUS_LABELS, type CheckStatus, type VerificationCheck } from '@/lib/types';

const FILTERS: (CheckStatus | 'ALL')[] = ['ALL', 'FAIL', 'BLOCKED', 'NOT_TESTED', 'PASS', 'ACCEPTED_RISK'];

export function ReadinessExplorer({
  checks,
  canWrite,
}: {
  checks: VerificationCheck[];
  canWrite: boolean;
}) {
  const [filter, setFilter] = useState<CheckStatus | 'ALL'>('ALL');
  const [query, setQuery] = useState('');

  const counts = useMemo(() => {
    const base = { ALL: checks.length } as Record<string, number>;
    for (const status of FILTERS.slice(1)) {
      base[status] = checks.filter((check) => check.status === status).length;
    }
    return base;
  }, [checks]);

  const visible = useMemo(() => {
    const needle = query.trim().toLowerCase();
    return checks.filter((check) => {
      if (filter !== 'ALL' && check.status !== filter) return false;
      if (!needle) return true;
      return (
        check.title.toLowerCase().includes(needle) ||
        check.summary.toLowerCase().includes(needle) ||
        check.category.toLowerCase().includes(needle) ||
        String(check.number) === needle
      );
    });
  }, [checks, filter, query]);

  return (
    <div>
      <div className="mb-4 flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
        <div className="flex flex-wrap gap-1.5">
          {FILTERS.map((status) => (
            <button
              key={status}
              type="button"
              onClick={() => setFilter(status)}
              className={`btn btn-sm ${filter === status ? 'btn-primary' : 'btn-ghost'}`}
              aria-pressed={filter === status}
            >
              {status === 'ALL' ? 'All checks' : STATUS_LABELS[status]}
              <span className="font-mono text-[0.64rem] opacity-70">{counts[status] ?? 0}</span>
            </button>
          ))}
        </div>
        <div className="relative w-full lg:w-72">
          <Search size={14} className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 faint" />
          <input
            type="search"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            placeholder="Search checks, categories, numbers…"
            className="input pl-9"
            aria-label="Search readiness checks"
          />
        </div>
      </div>

      <div className="space-y-2.5">
        {visible.map((check) => (
          <article key={check.id} className="card overflow-hidden">
            <details className="group">
              <summary className="flex cursor-pointer list-none items-start gap-3 p-4 marker:hidden sm:items-center">
                <span className="mt-0.5 grid size-7 shrink-0 place-items-center rounded-lg border border-[var(--border)] bg-[var(--surface)] font-mono text-[0.68rem] faint sm:mt-0">
                  {check.number}
                </span>
                <div className="min-w-0 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <h3 className="text-[0.86rem] font-semibold leading-snug">{check.title}</h3>
                    {check.manualRecord ? (
                      <span className="chip text-[var(--info)]">
                        <ClipboardCheck size={11} /> manual
                      </span>
                    ) : null}
                    {check.ownerAction ? (
                      <span className="chip text-[var(--warning)]">
                        <ShieldQuestion size={11} /> owner action
                      </span>
                    ) : null}
                  </div>
                  <p className="mt-1 line-clamp-2 text-[0.76rem] leading-relaxed muted">{check.summary}</p>
                </div>
                <div className="flex shrink-0 items-center gap-2">
                  <StatusBadge status={check.status} />
                  <ChevronDown
                    size={15}
                    className="faint transition-transform group-open:rotate-180"
                    aria-hidden
                  />
                </div>
              </summary>
              <div className="border-t border-[var(--border)] px-4 pb-4 pt-3 sm:pl-14">
                <div className="grid gap-5 lg:grid-cols-[1.1fr_1fr]">
                  <div>
                    <div className="eyebrow mb-1.5">Assessment</div>
                    <p className="text-[0.8rem] leading-relaxed text-[var(--text-secondary)]">{check.summary}</p>
                    <dl className="mt-3 grid grid-cols-2 gap-2 text-[0.72rem]">
                      <div>
                        <dt className="faint">Category</dt>
                        <dd className="mt-0.5">{check.category}</dd>
                      </div>
                      <div>
                        <dt className="faint">Last verified</dt>
                        <dd className="mt-0.5">{formatDateTime(check.lastVerifiedAt)}</dd>
                      </div>
                      <div>
                        <dt className="faint">Mandatory</dt>
                        <dd className="mt-0.5">{check.mandatory ? 'Yes' : 'No'}</dd>
                      </div>
                      <div>
                        <dt className="faint">Manual override</dt>
                        <dd className="mt-0.5">{check.manualVerification ? 'Permitted' : 'Not permitted'}</dd>
                      </div>
                    </dl>
                    {check.failureDetails ? (
                      <p className="mt-3 rounded-lg border border-[var(--danger)] bg-[var(--danger-soft)] px-3 py-2 text-[0.76rem] leading-relaxed text-danger">
                        {check.failureDetails}
                      </p>
                    ) : null}
                    {check.remediation ? (
                      <div className="mt-3">
                        <div className="eyebrow mb-1">Remediation</div>
                        <p className="text-[0.78rem] leading-relaxed muted">{check.remediation}</p>
                      </div>
                    ) : null}
                    {check.manualRecord ? (
                      <div className="mt-3 rounded-xl border border-[var(--info)] bg-[var(--info-soft)] p-3 text-[0.75rem]">
                        <div className="font-semibold text-[var(--info)]">
                          Recorded {check.manualRecord.status} by {check.manualRecord.verifiedBy}
                        </div>
                        <div className="mt-1 muted">{check.manualRecord.notes}</div>
                        <div className="mt-1 font-mono text-[0.65rem] faint">
                          {formatDateTime(check.manualRecord.verifiedAt)} · evidence:{' '}
                          {check.manualRecord.evidence}
                        </div>
                        {canWrite ? (
                          <form action={clearManualVerificationAction} className="mt-2">
                            <input type="hidden" name="checkId" value={check.id} />
                            <button type="submit" className="btn btn-sm">
                              Remove manual record
                            </button>
                          </form>
                        ) : null}
                      </div>
                    ) : null}
                    {check.manualVerification && canWrite ? (
                      <ManualVerificationForm check={check} />
                    ) : null}
                  </div>
                  <div>
                    <div className="eyebrow mb-1.5">Evidence</div>
                    <EvidenceList evidence={check.evidence} />
                  </div>
                </div>
              </div>
            </details>
          </article>
        ))}
        {visible.length === 0 ? (
          <p className="rounded-xl border border-dashed border-[var(--border-strong)] p-8 text-center text-[0.82rem] muted">
            No check matches this filter.
          </p>
        ) : null}
      </div>
    </div>
  );
}

export function ManualVerificationForm({ check }: { check: VerificationCheck }) {
  const [state, formAction, pending] = useActionState<ActionResult | null, FormData>(
    recordManualVerificationAction,
    null,
  );
  return (
    <details className="mt-3 rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
      <summary className="cursor-pointer text-[0.75rem] font-semibold text-[var(--text-secondary)]">
        Record manual verification (administrator)
      </summary>
      <form action={formAction} className="mt-3 space-y-2.5">
        <input type="hidden" name="checkId" value={check.id} />
        <div className="grid gap-2 sm:grid-cols-2">
          <select name="status" className="select" defaultValue="PASS" aria-label="Verification status">
            <option value="PASS">PASS</option>
            <option value="FAIL">FAIL</option>
            <option value="BLOCKED">BLOCKED</option>
            <option value="ACCEPTED_RISK">ACCEPTED RISK</option>
          </select>
          <input
            name="evidence"
            className="input"
            placeholder="Evidence URL, ticket, or artifact path"
            required
            minLength={10}
          />
        </div>
        <textarea
          name="notes"
          className="textarea min-h-[70px]"
          placeholder="What was actually verified, by whom, and on what date?"
          required
          minLength={5}
        />
        {state ? (
          <p className={`text-[0.72rem] ${state.ok ? 'text-success' : 'text-danger'}`}>{state.message}</p>
        ) : null}
        <button type="submit" className="btn btn-sm" disabled={pending}>
          {pending ? 'Recording…' : 'Record verification'}
        </button>
      </form>
    </details>
  );
}
