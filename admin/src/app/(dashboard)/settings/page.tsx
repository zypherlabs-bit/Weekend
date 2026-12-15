import Link from 'next/link';
import { redirect } from 'next/navigation';
import { Database, Lock, LogOut, ShieldCheck, TerminalSquare, UserCheck } from 'lucide-react';
import { requireSession } from '@/lib/auth/session';
import { loadDashboard } from '@/lib/dashboard';
import { getAuthConfigurationStatus } from '@/lib/env';
import { listAuditEntries } from '@/lib/data/audit';
import {
  handleFreezeRelease,
  handleSignRelease,
  handleStartJob,
  handleUnfreezeRelease,
} from './actions';
import { STATUS_OPTIONS } from '@/lib/types';
import { formatDateTime, relativeTime } from '@/lib/format';
import { Callout, PageHeader, SectionCard, StatCard, StatusBadge } from '@/components/ui';
import { ROLE_RANK, type Role } from '@/lib/types';

export const dynamic = 'force-dynamic';

export default async function SettingsPage() {
  const session = await requireSession('/settings');
  // A6: this page renders the full audit log and the account roster.
  // Viewers must not see operator identities/roles/history; the mutating
  // actions already enforced their own roles server-side.
  if (ROLE_RANK[session.role] < ROLE_RANK.admin) redirect('/');
  const dashboard = await loadDashboard();
  const auth = getAuthConfigurationStatus();
  const audit = await listAuditEntries(60);
  const canWrite = ROLE_RANK[session.role] >= ROLE_RANK.admin;
  const canOwn = ROLE_RANK[session.role] >= ROLE_RANK.owner;

  return (
    <>
      <PageHeader
        eyebrow="Operations"
        title="Administrator settings"
        description="Authentication, RBAC, audit log, release freeze and signature records. Secrets are never shown."
        actions={
          <>
            <span className="chip">
              <UserCheck size={12} />
              {session.role}
            </span>
          </>
        }
      />

      <div className="space-y-5">
        <SectionCard title="Authentication status" description="Server-configured admin accounts and MFA.">
          <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
            <StatCard
              label="Session secret"
              value={auth.sessionSecretConfigured ? 'Configured' : 'Missing'}
              sub="Must be at least 32 characters."
              tone={auth.sessionSecretConfigured ? 'success' : 'danger'}
              icon={<Lock size={16} />}
            />
            <StatCard
              label="Admin accounts"
              value={auth.accountCount.toString()}
              sub={auth.allAccountsHaveMfa ? 'All have TOTP' : 'Missing MFA on one or more accounts'}
              tone={auth.allAccountsHaveMfa ? 'success' : 'danger'}
              icon={<UserCheck size={16} />}
            />
            <StatCard
              label="MFA requirement"
              value={auth.allAccountsHaveMfa ? 'Enforced' : 'Not enforced'}
              sub="TOTP is mandatory for every admin session."
              tone={auth.allAccountsHaveMfa ? 'success' : 'danger'}
              icon={<ShieldCheck size={16} />}
            />
          </div>
          <div className="table-wrap border-0 mt-4">
            <table className="table">
              <thead>
                <tr>
                  <th>Email</th>
                  <th>Name</th>
                  <th>Role</th>
                </tr>
              </thead>
              <tbody>
                {auth.roles.map((account) => (
                  <tr key={account.email}>
                    <td className="font-mono text-[0.68rem]">{account.email}</td>
                    <td>{account.name}</td>
                    <td>{account.role}</td>
                  </tr>
                ))}
                {auth.roles.length === 0 && (
                  <tr>
                    <td colSpan={3} className="py-8 text-center muted">
                      No accounts configured. Create admin/.env.local and run npm run admin:create.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
          <p className="mt-3 text-[0.72rem] leading-relaxed muted">
            Configure <code className="font-mono text-[0.66rem]">ADMIN_SESSION_SECRET</code>,{' '}
            <code className="font-mono text-[0.66rem]">ADMIN_EMAIL</code>,{' '}
            <code className="font-mono text-[0.66rem]">ADMIN_PASSWORD_HASH</code> and{' '}
            <code className="font-mono text-[0.66rem]">ADMIN_TOTP_SECRET</code> in{' '}
            <code className="font-mono text-[0.66rem]">admin/.env.local</code>. Use{' '}
            <code className="font-mono text-[0.66rem]">npm run admin:create</code> to generate the hash and TOTP secret.
            Never commit .env.local.
          </p>
        </SectionCard>

        <SectionCard title="Persistence" description="File-based JSON stores under admin/.data (gitignored).">
          <dl className="grid gap-3 sm:grid-cols-2">
            <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
              <dt className="eyebrow mb-1">Issues</dt>
              <dd className="mt-1 font-mono text-[0.68rem]">admin/.data/issues.json</dd>
            </div>
            <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
              <dt className="eyebrow mb-1">Manual verifications</dt>
              <dd className="mt-1 font-mono text-[0.68rem]">admin/.data/manual-verifications.json</dd>
            </div>
            <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
              <dt className="eyebrow mb-1">Audit log</dt>
              <dd className="mt-1 font-mono text-[0.68rem]">admin/.data/audit-log.jsonl</dd>
            </div>
            <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
              <dt className="eyebrow mb-1">Reports</dt>
              <dd className="mt-1 font-mono text-[0.68rem]">admin/.data/reports/</dd>
            </div>
            <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
              <dt className="eyebrow mb-1">Release state</dt>
              <dd className="mt-1 font-mono text-[0.68rem]">admin/.data/release-state.json</dd>
            </div>
            <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
              <dt className="eyebrow mb-1">Jobs</dt>
              <dd className="mt-1 font-mono text-[0.68rem]">admin/.data/jobs.json</dd>
            </div>
          </dl>
          <Callout tone="warning" title="Serverless deployments need durable storage">
            These file-based stores work for a single persistent server. For serverless or multi-instance
            deployment, replace the store layer with a database and keep the audit append-only semantics.
          </Callout>
        </SectionCard>

        <SectionCard title="Audit log (latest 60)" description="Append-only administrative actions." padded={false}>
          <div className="table-wrap max-h-[460px] overflow-y-auto border-0">
            <table className="table">
              <thead>
                <tr>
                  <th>Timestamp</th>
                  <th>Actor</th>
                  <th>Role</th>
                  <th>Action</th>
                  <th>Target</th>
                  <th>Outcome</th>
                  <th>Detail</th>
                </tr>
              </thead>
              <tbody>
                {audit.map((entry) => (
                  <tr key={entry.id}>
                    <td className="font-mono text-[0.66rem]">{formatDateTime(entry.timestamp)}</td>
                    <td className="text-[0.72rem]">{entry.actor}</td>
                    <td className="font-mono text-[0.66rem]">{entry.role}</td>
                    <td className="text-[0.72rem]">{entry.action}</td>
                    <td className="max-w-[160px] truncate font-mono text-[0.66rem]">{entry.target}</td>
                    <td>
                      <span
                        className={`status-badge ${
                          entry.outcome === 'success'
                            ? 'status-pass'
                            : entry.outcome === 'denied'
                              ? 'status-fail'
                              : 'status-neutral'
                        }`}
                      >
                        {entry.outcome}
                      </span>
                    </td>
                    <td className="max-w-[220px] break-all text-[0.7rem] leading-relaxed muted">
                      {entry.detail}
                    </td>
                  </tr>
                ))}
                {audit.length === 0 && (
                  <tr>
                    <td colSpan={7} className="py-10 text-center muted">
                      No administrative actions recorded yet.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
          <p className="mt-2 text-[0.7rem] faint">
            Audit entries include login, logout, manual verification, issue creation/update, job starts, release
            freeze/sign and report generation. IP and user-agent are recorded server-side.
          </p>
        </SectionCard>

        {canOwn ? (
          <div className="space-y-4">
            <SectionCard title="Release freeze" description="Freeze blocks new release decisions until lifted by an owner.">
              <p className="text-[0.78rem] leading-relaxed muted">
                {dashboard.releaseState.frozen
                  ? `Frozen by ${dashboard.releaseState.frozenBy ?? 'an owner'} at ${formatDateTime(dashboard.releaseState.frozenAt)}. Reason: ${dashboard.releaseState.frozenReason ?? 'none recorded'}.`
                  : 'The release is not frozen.'}
              </p>
              {!dashboard.releaseState.frozen ? (
                <form action={handleFreezeRelease} className="space-y-2">
                  <label className="label">Reason</label>
                  <input name="reason" className="input" placeholder="Why freeze the release?" required minLength={5} maxLength={500} />
                  <label className="label">Type FREEZE to confirm</label>
                  <input name="confirm" className="input w-auto min-w-[160px]" placeholder="FREEZE" required autoComplete="off" />
                  <button type="submit" className="btn btn-danger">
                    Freeze release
                  </button>
                </form>
              ) : (
                <form action={handleUnfreezeRelease} className="space-y-2">
                  <label className="label">Reason for lifting freeze</label>
                  <input name="reason" className="input" placeholder="Why lift the freeze?" required minLength={5} maxLength={500} />
                  <label className="label">Type UNFREEZE to confirm</label>
                  <input name="confirm" className="input w-auto min-w-[160px]" placeholder="UNFREEZE" required autoComplete="off" />
                  <button type="submit" className="btn btn-primary">
                    Lift freeze
                  </button>
                </form>
              )}
            </SectionCard>

            <SectionCard title="Record a release decision" description="Owner only. No Play upload or signing operation is performed.">
              <form action={handleSignRelease} className="space-y-3">
                <div className="grid gap-3 sm:grid-cols-2">
                  <div>
                    <label className="label">Version</label>
                    <input name="version" className="input" defaultValue="2.9.1" required minLength={1} maxLength={60} />
                  </div>
                  <div>
                    <label className="label">Decision</label>
                    <select name="decision" className="select w-full" required>
                      {STATUS_OPTIONS.map((o) => (
                        <option key={o.value} value={o.value}>
                          {o.label}
                        </option>
                      ))}
                    </select>
                  </div>
                </div>
                <div>
                  <label className="label">Decision note</label>
                  <textarea name="note" className="textarea min-h-[90px]" required minLength={10} maxLength={1000} />
                </div>
                <div className="flex items-start gap-2">
                  <label className="label mt-1">Confirm version</label>
                  <input name="confirm" className="input w-auto min-w-[120px]" placeholder="Type version again" required />
                </div>
                <button type="submit" className="btn btn-primary">
                  <><ShieldCheck size={14} className="mr-1.5" /> Record decision</>
                </button>
                <p className="mt-2 text-[0.72rem] leading-relaxed muted">
                  The decision is recorded with the version, evidence snapshot timestamp and check counts. It never
                  publishes to Play or replaces signing keys.
                </p>
              </form>
              <div className="border-t border-[var(--border)] mt-4 pt-3">
                <div className="eyebrow mb-2">Recent release signatures</div>
                <ul className="space-y-1.5 max-h-[180px] overflow-y-auto font-mono text-[0.66rem]">
                  {dashboard.releaseState.signatures.slice(0, 8).map((sig) => (
                    <li key={sig.id} className="flex items-start gap-2">
                      <span className={`status-badge ${sig.decision === 'GO' ? 'status-pass' : 'status-fail'}`}>
                        {sig.decision}
                      </span>
                      <div className="min-w-0 flex-1">
                        <div className="text-[0.72rem] font-medium">{sig.version}</div>
                        <div className="text-[0.62rem] leading-relaxed muted">
                          {sig.signedBy} ({sig.role}) · {relativeTime(sig.createdAt)}
                        </div>
                      </div>
                    </li>
                  ))}
                  {dashboard.releaseState.signatures.length === 0 && (
                    <li className="py-2 text-center muted">No release decisions recorded yet.</li>
                  )}
                </ul>
              </div>
            </SectionCard>
          </div>
        ) : null}

        <SectionCard title="Server jobs" description="Start an evidence collection or test run from this server.">
          <p className="text-[0.78rem] leading-relaxed muted">
            Jobs run in the background and stream to <code className="font-mono text-[0.66rem]">admin/.data/jobs/</code> logs.
            Long jobs are capped at 20 minutes.
          </p>
          <div className="grid gap-2 sm:grid-cols-2">
            {[
              { kind: 'audit', label: 'Evidence collector', desc: 'Collects repo, artifact, GitHub, privacy and backend evidence.' },
              { kind: 'flutter-tests', label: 'Flutter suite', desc: 'Runs flutter test --reporter json on the repo.' },
              { kind: 'python-tests', label: 'Python suite', desc: 'Runs pytest with JUnit XML output.' },
            ].map((job) => (
              <div key={job.kind} className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
                <div className="text-[0.82rem] font-semibold">{job.label}</div>
                <div className="mt-1 text-[0.72rem] leading-relaxed muted">{job.desc}</div>
                <form action={handleStartJob} className="mt-3">
                  <input type="hidden" name="kind" value={job.kind} />
                  <button type="submit" className="btn btn-sm">
                    Start <Database size={12} className="ml-1" />
                  </button>
                </form>
              </div>
            ))}
          </div>
        </SectionCard>

        <SectionCard title="Security reminders" padded={false}>
          <ul className="space-y-2">
            {[
              'No service-role key, signing key or GitHub token is ever sent to the browser.',
              'Sessions are signed HS256 JWTs in an HttpOnly, SameSite=Strict cookie with an 8-hour expiry.',
              '5 failed logins per 15 minutes trigger a 15-minute lockout, keyed by account and IP.',
              'Manual verification records expire after 30 days and require admin or owner role.',
              'Release decisions and freezes require owner role and are audited.',
              'File-based stores are gitignored; back up admin/.data separately from the repository.',
            ].map((item) => (
              <li key={item} className="flex items-start gap-2 text-[0.76rem] leading-relaxed muted">
                <ShieldCheck size={13} className="mt-0.5 shrink-0 text-success" />
                {item}
              </li>
            ))}
          </ul>
        </SectionCard>

        <Link href="/login" className="btn btn-sm">
          <LogOut size={13} className="mr-1" /> Sign out
        </Link>
      </div>
    </>
  );
}
