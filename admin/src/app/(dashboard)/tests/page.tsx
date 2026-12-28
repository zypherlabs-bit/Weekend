import { Play, RotateCw, TerminalSquare } from 'lucide-react';
import { requireSession } from '@/lib/auth/session';
import { loadDashboard } from '@/lib/dashboard';
import { loadJobs } from '@/lib/data/jobs';
import { startJobAction } from '@/app/(dashboard)/actions';
import { formatDateTime, formatDuration } from '@/lib/format';
import { Callout, EmptyState, PageHeader, SectionCard, StatCard } from '@/components/ui';
import { TestBars } from '@/components/charts';
import { TestExplorer } from '@/components/test-explorer';
import { ROLE_RANK } from '@/lib/types';

export const dynamic = 'force-dynamic';

export default async function TestsPage() {
  const [session, data, jobs] = await Promise.all([
    requireSession('/tests'),
    loadDashboard(),
    loadJobs(),
  ]);
  if (!data.snapshot) {
    return (
      <>
        <PageHeader eyebrow="Evidence" title="Test results" description="Recorded automated suites." />
        <EmptyState title="No test evidence" description="Run npm run evidence and the test runner to populate this view." />
      </>
    );
  }
  const { flutter, python, androidBuild, physical } = data.snapshot.tests;
  const canWrite = ROLE_RANK[session.role] >= ROLE_RANK.admin;
  const allCases = [...(flutter?.tests ?? []), ...(python?.tests ?? []), ...(androidBuild?.tests ?? [])];
  const failing = allCases.filter((test) => test.result === 'failed');
  const total = allCases.length;
  const latestJob = jobs[0] ?? null;

  return (
    <>
      <PageHeader
        eyebrow="Evidence"
        title="Test results"
        description="Real runner output. Flutter reports 419 cases, not the 417 claimed in older documents; hidden reporter 'loading' entries are excluded. Python has two genuine failures."
        actions={
          canWrite ? (
            <div className="flex flex-wrap gap-2">
              <form action={startJobAction}>
                <input type="hidden" name="kind" value="flutter-tests" />
                <button type="submit" className="btn btn-sm">
                  <RotateCw size={13} /> Re-run Flutter
                </button>
              </form>
              <form action={startJobAction}>
                <input type="hidden" name="kind" value="python-tests" />
                <button type="submit" className="btn btn-sm">
                  <Play size={13} /> Re-run Python
                </button>
              </form>
            </div>
          ) : null
        }
      />

      <div className="space-y-5">
        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          <StatCard
            label="Flutter suite"
            value={flutter ? `${flutter.passed}/${flutter.total}` : '—'}
            sub={flutter ? `${flutter.failed} failed · ${formatDuration(flutter.durationMs)} · ${flutter.suites} suites` : 'Not recorded'}
            tone={flutter?.failed ? 'danger' : 'success'}
          />
          <StatCard
            label="Python suite"
            value={python ? `${python.passed}/${python.total}` : '—'}
            sub={python ? `${python.failed} failed · ${python.skipped} skipped · ${formatDuration(python.durationMs)}` : 'Not recorded'}
            tone={python?.failed ? 'danger' : 'success'}
          />
          <StatCard
            label="Android artifact checks"
            value={androidBuild ? `${androidBuild.passed}/${androidBuild.total}` : '—'}
            sub="bundletool · signature · manifest · 16 KB · ABI"
            tone={androidBuild?.failed ? 'danger' : 'success'}
          />
          <StatCard
            label="Physical device matrix"
            value={physical?.status ?? 'BLOCKED'}
            sub="No handset attached; every device case is NOT TESTED."
            tone="blocked"
          />
        </div>

        <div className="grid gap-4 xl:grid-cols-[1.1fr_1fr]">
          <SectionCard title="Pass / fail distribution" description="Recorded cases by runner. Skipped cases are excluded from a green claim.">
            <TestBars runs={[flutter, python].filter((run): run is NonNullable<typeof run> => !!run)} />
          </SectionCard>
          <SectionCard title="Run provenance" description="Each number is tied to a command and an exit code.">
            <div className="space-y-3">
              {[flutter, python].filter(Boolean).map((run) => (
                <div key={run!.runner} className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <span className="text-[0.82rem] font-semibold">{run!.label}</span>
                    <span
                      className={`status-badge ${run!.status === 'PASS' ? 'status-pass' : run!.status === 'FAIL' ? 'status-fail' : 'status-blocked'}`}
                    >
                      {run!.status}
                    </span>
                  </div>
                  <div className="mt-1.5 space-y-0.5 font-mono text-[0.67rem] faint">
                    <div className="break-all">{run!.command}</div>
                    <div>
                      exit {run!.exitCode ?? '—'} · {formatDateTime(run!.executedAt)} · {run!.source}
                    </div>
                  </div>
                  {run!.note ? <p className="mt-1.5 text-[0.72rem] muted">{run!.note}</p> : null}
                </div>
              ))}
              <p className="text-[0.72rem] leading-relaxed muted">
                Re-running a suite here spawns the configured runner on the server and writes a new evidence file. A
                viewer cannot start jobs; an administrator can. Long jobs stream to the audit job log.
              </p>
            </div>
          </SectionCard>
        </div>

        {failing.length ? (
          <Callout tone="danger" title={`${failing.length} failing test case${failing.length === 1 ? '' : 's'}`}>
            The Python security contracts fail on <code>test_no_private_key_material</code> (the PEM header constant in
            <code> send-notification/index.ts</code>) and <code>test_personal_data_is_not_logged</code>. Both are
            surfaced as real test failures until fixed or explicitly narrowed with a reviewed justification.
          </Callout>
        ) : null}

        <SectionCard
          title="Recorded test cases"
          description="Search and filter the raw results. Failure details are the runner's own output."
          padded={false}
        >
          <div className="p-4 sm:p-5">
            <TestExplorer tests={allCases} />
          </div>
        </SectionCard>

        <SectionCard title="Job history" description="Server-side evidence jobs, most recent first." padded={false}>
          {latestJob ? (
            <div className="table-wrap border-0">
              <table className="table">
                <thead>
                  <tr>
                    <th>Job</th>
                    <th>Kind</th>
                    <th>Status</th>
                    <th>Started</th>
                    <th>Exit</th>
                  </tr>
                </thead>
                <tbody>
                  {jobs.slice(0, 6).map((job) => (
                    <tr key={job.id}>
                      <td className="font-mono text-[0.7rem]">{job.id}</td>
                      <td>{job.kind}</td>
                      <td>
                        <span
                          className={`status-badge ${job.status === 'succeeded' ? 'status-pass' : job.status === 'failed' ? 'status-fail' : 'status-info'}`}
                        >
                          {job.status}
                        </span>
                      </td>
                      <td>{formatDateTime(job.startedAt)}</td>
                      <td className="font-mono">{job.exitCode ?? '—'}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : (
            <p className="p-5 text-[0.82rem] muted">No jobs have been started from the control center yet.</p>
          )}
        </SectionCard>

        <Callout tone="info" title="Why the documented totals differ">
          <span className="inline-flex items-center gap-1.5">
            <TerminalSquare size={13} /> The Flutter JSON reporter emits placeholder "loading …" entries. Counting raw
            events gives 455; counting actual tests gives 419. The dashboard counts actual test cases. The Python suite
            is 345 items, not the 344 sometimes quoted, and the skip is shown rather than hidden.
          </span>
        </Callout>
      </div>
    </>
  );
}
