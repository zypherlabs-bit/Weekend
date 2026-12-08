import Link from 'next/link';
import { AlertTriangle, Download, ExternalLink, Gauge, Package, TrendingDown } from 'lucide-react';
import { loadDashboard } from '@/lib/dashboard';
import { formatBytes, formatDateTime } from '@/lib/format';
import { Callout, EmptyState, PageHeader, SectionCard, StatCard, StatusBadge } from '@/components/ui';
import { ReleaseSizeChart } from '@/components/charts';
import { ManualVerificationForm } from '@/components/readiness-explorer';

export const dynamic = 'force-dynamic';

function Fact({ label, value, mono = false }: { label: string; value: React.ReactNode; mono?: boolean }) {
  return (
    <div className="flex items-start justify-between gap-3 border-b border-[var(--border)] py-2 last:border-0">
      <dt className="text-[0.75rem] muted">{label}</dt>
      <dd className={`text-right text-[0.78rem] ${mono ? 'break-all font-mono text-[0.7rem]' : ''}`}>{value}</dd>
    </div>
  );
}

export default async function PerformancePage() {
  const { snapshot, readiness } = await loadDashboard();
  if (!snapshot) {
    return (
      <>
        <PageHeader eyebrow="Evidence" title="Performance" description="Release sizes, Play delivery estimates and telemetry gaps." />
        <EmptyState title="No performance evidence" description="Generate the evidence snapshot first." />
      </>
    );
  }
  const { performance, artifacts } = snapshot;
  const performanceCheck = readiness.checks.find((entry) => entry.id === 'performance');
  const telemetry = performance?.telemetry ?? {};
  const release = artifacts.release;

  return (
    <>
      <PageHeader
        eyebrow="Evidence"
        title="Performance"
        description="Artifact sizes and Play delivery estimates are measured. Runtime telemetry is intentionally blank until Play vitals or a crash SDK is connected."
        actions={
          <span className="chip">
            <Gauge size={12} />
            Size telemetry
          </span>
        }
      />

      <div className="space-y-5">
        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          <StatCard
            label="Published AAB"
            value={release ? formatBytes(release.sizeBytes) : '—'}
            sub={
              release
                ? `${release.fileName} · SHA-256 ${release.sha256?.slice(0, 12)}…`
                : 'Published artifact not verified.'
            }
            tone={release ? 'accent' : 'blocked'}
            icon={<Package size={16} />}
          />
          <StatCard
            label="Play per-device estimate"
            value={performance?.playDownloadEstimate.bytes ? `${Math.round((performance.playDownloadEstimate.bytes / 1_000_000) * 10) / 10} MB` : '—'}
            sub={performance?.playDownloadEstimate.label ?? 'not recorded'}
            tone={performance?.playDownloadEstimate.bytes ? 'accent' : 'blocked'}
            icon={<Download size={16} />}
          />
          <StatCard
            label="Local universal APK"
            value={formatBytes(performance?.localUniversalApkBytes)}
            sub="A local rebuild — not release evidence."
            tone="warning"
          />
          <StatCard
            label="Local AAB"
            value={formatBytes(performance?.localAabBytes)}
            sub="Compared against the published artifact."
            tone="warning"
          />
        </div>

        <Callout tone="danger" title="Runtime telemetry is blank by design">
          <span className="inline-flex items-start gap-3">
            <AlertTriangle size={13} className="mt-0.5 shrink-0 text-danger" />
            <div>
              <div className="text-[0.82rem] font-semibold">Nothing is measured yet</div>
              <p className="mt-1 leading-relaxed text-[var(--text-secondary)]">
                Startup time, memory, crash rate, ANR rate, battery impact, network bytes and installed size have no
                monitoring SDK or Play vitals export connected. The dashboard does not fabricate them.
              </p>
              <div className="mt-2 font-mono text-[0.68rem] faint">
                {performance?.note}
              </div>
            </div>
          </span>
        </Callout>

        <div className="grid gap-4 xl:grid-cols-[1.15fr_1fr]">
          <SectionCard
            title="Release size trend"
            description="APK and AAB bytes across GitHub releases. Sizes alone do not prove performance health."
          >
            <ReleaseSizeChart releases={performance?.releases ?? []} />
            {performance?.releases.length ? (
              <div className="mt-4 border-t border-[var(--border)] pt-3">
                <div className="table-wrap">
                  <table className="table">
                    <thead>
                      <tr>
                        <th>Release</th>
                        <th>Published</th>
                        <th>APK</th>
                        <th>AAB</th>
                        <th>Commit</th>
                      </tr>
                    </thead>
                    <tbody>
                      {performance.releases.map((entry) => (
                        <tr key={entry.tag}>
                          <td className="strong">{entry.tag}</td>
                          <td>{formatDateTime(entry.publishedAt)}</td>
                          <td className="font-mono text-[0.68rem]">{entry.apkBytes ? formatBytes(entry.apkBytes) : '—'}</td>
                          <td className="font-mono text-[0.68rem]">{entry.aabBytes ? formatBytes(entry.aabBytes) : '—'}</td>
                          <td className="font-mono text-[0.64rem] faint">{entry.commit?.slice(0, 8) ?? '—'}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>
            ) : (
              <p className="mt-4 p-4 rounded-xl border border-dashed border-[var(--border-strong)] bg-[var(--surface)] text-[0.78rem] muted text-center">
                No release asset data available.
              </p>
            )}
          </SectionCard>

          <div className="space-y-4">
            <SectionCard title="Artifact comparison" description="The local build, splits and published artifact side by side.">
              <dl className="space-y-2">
                <Fact label="Published AAB" value={formatBytes(release?.sizeBytes)} />
                <Fact label="Local AAB" value={formatBytes(performance?.localAabBytes)} />
                <Fact label="Local universal APK" value={formatBytes(performance?.localUniversalApkBytes)} />
                <Fact label="Play per-device download" value={formatBytes(performance?.playDownloadEstimate.bytes)} />
                {performance.splitApks.length ? (
                  <>
                    <Fact label={`Split ${performance.splitApks.map((s) => s.abi).join(' / ')}`} value={performance.splitApks.map((s) => formatBytes(s.bytes)).join(' / ')} />
                  </>
                ) : null}
              </dl>
              <div className="mt-3 rounded-lg border border-[var(--border)] bg-[var(--surface)] p-3 text-[0.72rem] leading-relaxed muted">
                Local and published artifacts are not byte-identical by design: the published AAB was built on the
                release CI and is used as the authoritative evidence.
              </div>
            </SectionCard>

            <SectionCard title="Manual verification" description="Owner records runtime baselines on physical hardware." padded={false}>
            {performanceCheck && <ManualVerificationForm check={performanceCheck} />}
              <ul className="mt-4 space-y-2">
                {[
                  ['Startup time', 'Measure cold and warm start on an API 24-class and API 36 device.'],
                  ['Memory', 'Record resident set size after discovery and after chat flows.'],
                  ['Crash rate', 'Connect Play vitals or a crash reporter and record the baseline.'],
                  ['ANR rate', 'Record main-thread blocked traces from a physical device run.'],
                  ['Battery', 'Measure mAh impact over a 30-minute usage session.'],
                  ['Installed size', 'Compare install size against the Play delivery estimate.'],
                ].map(([item, detail]) => (
                  <li key={item} className="flex items-start gap-2.5 text-[0.78rem]">
                    <span className="mt-0.5 size-1.5 shrink-0 rounded-full bg-[var(--muted)]" />
                    <div>
                      <div className="text-[0.78rem] font-semibold">{item}</div>
                      <div className="text-[0.73rem] leading-relaxed muted">{detail}</div>
                    </div>
                  </li>
                ))}
              </ul>
              <p className="mt-3 text-[0.74rem] leading-relaxed muted">
                Each baseline must be recorded here with the device, OS version, build and measurement method before
                it is treated as evidence.
              </p>
            </SectionCard>

            <div className="flex flex-wrap gap-2">
              <Link href="/readiness" className="btn btn-sm">
                Review performance check
              </Link>
              <Link href="/tests" className="btn btn-sm">
                Test results
              </Link>
            </div>
          </div>
        </div>

        <SectionCard title="Release sizes" description={performance?.note ?? 'No release asset data.'}>
          <p className="text-[0.82rem] muted">
            Asset sizes are read from the GitHub release assets and the local build outputs. No download performance
            or device install measurement has been connected.
          </p>
        </SectionCard>
      </div>
    </>
  );
}
