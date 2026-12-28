import Link from 'next/link';
import { AlertTriangle, CheckCircle2, CloudOff, Database, RadioTower, RefreshCw, ServerCog } from 'lucide-react';
import { loadDashboard } from '@/lib/dashboard';
import { formatDateTime } from '@/lib/format';
import { Callout, EmptyState, PageHeader, SectionCard, StatCard, StatusBadge } from '@/components/ui';
import { LatencyChart } from '@/components/charts';
import { getAuthConfigurationStatus } from '@/lib/env';
import { requireSession } from '@/lib/auth/session';
import { startJobAction } from '@/app/(dashboard)/actions';
import { ROLE_RANK } from '@/lib/types';

export const dynamic = 'force-dynamic';

export default async function BackendPage() {
  const [session, { snapshot, readiness }] = await Promise.all([
    requireSession('/backend-health'),
    loadDashboard(),
  ]);
  if (!snapshot) {
    return (
      <>
        <PageHeader eyebrow="Evidence" title="Backend health" description="Live Supabase reachability, migrations and functions." />
        <EmptyState title="No backend evidence" description="Generate the evidence snapshot first." />
      </>
    );
  }
  const { backend } = snapshot;
  const check = readiness.checks.find((entry) => entry.id === 'backend-health');
  const rlsCheck = readiness.checks.find((entry) => entry.id === 'rls-live');
  const canWrite = ROLE_RANK[session.role] >= ROLE_RANK.admin;

  return (
    <>
      <PageHeader
        eyebrow="Evidence"
        title="Backend health"
        description="What can be proven from here, and what cannot. Reachability is not database health, and anon-key access cannot prove RLS."
        actions={
          canWrite ? (
            <form action={startJobAction}>
              <input type="hidden" name="kind" value="audit" />
              <button type="submit" className="btn btn-sm">
                <RefreshCw size={13} /> Re-run evidence probes
              </button>
            </form>
          ) : null
        }
      />

      <div className="space-y-5">
        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          <StatCard label="Monitoring connector" value={backend.configured ? 'Configured' : 'BLOCKED'} sub={backend.configured ? 'Read-only anon key present' : 'SUPABASE_URL + SUPABASE_ANON_KEY absent'} tone={backend.configured ? 'success' : 'blocked'} icon={<ServerCog size={16} />} />
          <StatCard label="Live probes" value={`${backend.probes.filter((probe) => probe.status === 'PASS').length}/${backend.probes.length}`} sub={backend.probes.length ? 'Only reachability is asserted.' : 'No probe executed.'} tone={backend.probes.some((probe) => probe.status === 'PASS') ? 'success' : 'blocked'} icon={<RadioTower size={16} />} />
          <StatCard label="Migration files" value={backend.migrations.count} sub={`latest ${backend.migrations.latest ?? '—'}`} tone="accent" icon={<Database size={16} />} />
          <StatCard label="Applied migrations verified" value={backend.migrations.appliedVerified ? 'Yes' : 'No'} sub={`Reported pending: ${backend.migrations.pendingReported.join(', ') || 'none'}`} tone={backend.migrations.appliedVerified ? 'success' : 'blocked'} icon={<CloudOff size={16} />} />
        </div>

        {!backend.configured ? (
          <Callout tone="warning" title="No Supabase monitoring credential configured">
            Set <code>SUPABASE_URL</code> and <code>SUPABASE_ANON_KEY</code> in the server environment to enable
            read-only reachability probes. An anon key cannot verify RLS, table policies, storage policies, Realtime
            or Edge Function runtime behaviour. Those remain BLOCKED until a disposable-user test is executed.
          </Callout>
        ) : null}

        <div className="grid gap-4 xl:grid-cols-[1.15fr_1fr]">
          <SectionCard title="Probe results" description={`Backend host: ${backend.host ?? 'not resolved'}`} padded={false}>
            {backend.probes.length ? (
              <div className="table-wrap border-0">
                <table className="table">
                  <thead>
                    <tr>
                      <th>Probe</th>
                      <th>Status</th>
                      <th>HTTP</th>
                      <th>Latency</th>
                      <th>Checked</th>
                    </tr>
                  </thead>
                  <tbody>
                    {backend.probes.map((probe) => (
                      <tr key={probe.name}>
                        <td>
                          <div className="strong">{probe.name}</div>
                          <div className="mt-0.5 max-w-[340px] text-[0.7rem] leading-relaxed muted">{probe.detail}</div>
                        </td>
                        <td><StatusBadge status={probe.status} /></td>
                        <td className="font-mono">{probe.httpStatus ?? '—'}</td>
                        <td className="font-mono">{probe.latencyMs ?? '—'} ms</td>
                        <td className="whitespace-nowrap text-[0.72rem]">{formatDateTime(probe.checkedAt)}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            ) : (
              <p className="p-5 text-[0.82rem] muted">No live probe was executed.</p>
            )}
            <div className="border-t border-[var(--border)] p-4">
              {backend.probes.length ? (
                <LatencyChart probes={backend.probes} />
              ) : (
                <p className="text-[0.78rem] muted">Latency data will appear after a probe succeeds.</p>
              )}
            </div>
          </SectionCard>

          <div className="space-y-4">
            <SectionCard title="Readiness assessment" description="The live backend check cannot pass on reachability alone.">
              <div className="flex items-start gap-2.5">
                <StatusBadge status={check?.status ?? 'BLOCKED'} />
                <p className="text-[0.8rem] leading-relaxed muted">{check?.summary}</p>
              </div>
              <p className="mt-2 text-[0.76rem] leading-relaxed muted">{backend.note}</p>
              <div className="mt-3 rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
                <div className="eyebrow mb-1">RLS live verification</div>
                <div className="flex items-center gap-2">
                  <StatusBadge status={rlsCheck?.status ?? 'BLOCKED'} />
                  <span className="text-[0.74rem] muted">No cross-user test recorded.</span>
                </div>
                <p className="mt-1.5 text-[0.73rem] leading-relaxed muted">
                  {rlsCheck?.summary}
                </p>
              </div>
              <Link href="/readiness" className="mt-3 inline-flex text-[0.73rem] font-semibold text-accent hover:underline">
                Record a manual backend verification →
              </Link>
            </SectionCard>

            <SectionCard title="Edge functions" description="Functions present in the repository, deployment state unknown.">
              <div className="flex flex-wrap gap-1.5">
                {backend.edgeFunctions.map((fn) => (
                  <span key={fn} className="chip font-mono text-[0.64rem]">
                    {fn}
                  </span>
                ))}
              </div>
              <p className="mt-3 flex items-start gap-2 text-[0.74rem] leading-relaxed muted">
                <AlertTriangle size={13} className="mt-0.5 shrink-0 text-warning" />
                Presence in the repo does not prove deployment or runtime authorization. The security audit records
                Edge Function auth as PASS by design and BLOCKED at runtime.
              </p>
            </SectionCard>
          </div>
        </div>

        <SectionCard title="Migration ledger" description="37+ SQL files in the repository. Application to the live project is not proven." padded={false}>
          <div className="grid gap-0 lg:grid-cols-[1fr_320px]">
            <div className="max-h-[300px] overflow-y-auto border-b border-[var(--border)] p-4 lg:border-b-0 lg:border-r">
              <div className="grid gap-1.5 sm:grid-cols-2 xl:grid-cols-3">
                {backend.migrations.files.map((file) => (
                  <div key={file} className="rounded-lg border border-[var(--border)] bg-[var(--surface)] px-2.5 py-1.5 font-mono text-[0.64rem]">
                    {file}
                  </div>
                ))}
              </div>
            </div>
            <div className="p-4">
              <div className="eyebrow mb-2">Reported pending</div>
              <div className="flex flex-wrap gap-1.5">
                {backend.migrations.pendingReported.map((migration) => (
                  <span key={migration} className="status-badge status-warning">
                    {migration}
                  </span>
                ))}
              </div>
              <p className="mt-3 text-[0.74rem] leading-relaxed muted">{backend.migrations.note}</p>
              <div className="mt-3 flex items-center gap-2 text-[0.72rem]">
                <CheckCircle2 size={13} className="text-blocked" />
                No migration was applied by this dashboard.
              </div>
            </div>
          </div>
        </SectionCard>

        <SectionCard title="What a complete backend verification needs" description="This is the evidence an owner must supply.">
          <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
            {[
              ['Read-only project monitoring', 'A restricted token that can read project health, not service-role access.'],
              ['Migration ledger', 'Applied migration timestamps from the Supabase dashboard or CLI.'],
              ['Two-account RLS test', 'Cross-user select/insert/update/delete attempts with responses and denied results.'],
              ['Storage policies', 'Signed-photo URL access tested with a second account.'],
              ['Realtime channels', 'Confirm conversation membership is enforced for subscriptions.'],
              ['Edge Function runtime', 'Invoke each function with and without a valid caller JWT.'],
            ].map(([title, detail]) => (
              <div key={title} className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
                <div className="text-[0.78rem] font-semibold">{title}</div>
                <div className="mt-1 text-[0.72rem] leading-relaxed muted">{detail}</div>
              </div>
            ))}
          </div>
        </SectionCard>
      </div>
    </>
  );
}
