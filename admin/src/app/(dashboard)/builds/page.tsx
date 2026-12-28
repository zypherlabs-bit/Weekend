import Link from 'next/link';
import { CheckCircle2, Download, ExternalLink, GitBranch, HardDrive, Package, ShieldCheck, XCircle } from 'lucide-react';
import { loadDashboard } from '@/lib/dashboard';
import { formatBytes, formatDateTime, formatDuration, relativeTime } from '@/lib/format';
import { Callout, EmptyState, PageHeader, SectionCard, StatCard, StatusBadge } from '@/components/ui';

export const dynamic = 'force-dynamic';

function Fact({ label, value, mono = false }: { label: string; value: React.ReactNode; mono?: boolean }) {
  return (
    <div className="flex items-start justify-between gap-3 border-b border-[var(--border)] py-2 last:border-0">
      <dt className="text-[0.75rem] muted">{label}</dt>
      <dd className={`text-right text-[0.78rem] ${mono ? 'break-all font-mono text-[0.7rem]' : ''}`}>{value}</dd>
    </div>
  );
}

function Bool({ value }: { value: boolean | null | undefined }) {
  if (value == null) return <span className="text-blocked">unknown</span>;
  return value ? (
    <span className="inline-flex items-center gap-1 text-success">
      <CheckCircle2 size={13} /> yes
    </span>
  ) : (
    <span className="inline-flex items-center gap-1 text-danger">
      <XCircle size={13} /> no
    </span>
  );
}

export default async function BuildsPage() {
  const { snapshot, readiness } = await loadDashboard();
  if (!snapshot) {
    return (
      <>
        <PageHeader eyebrow="Evidence" title="Build history" description="Published artifacts and CI runs." />
        <EmptyState title="No build evidence" description="Run npm run evidence to inspect the published release." />
      </>
    );
  }
  const { artifacts, github, repo } = snapshot;
  const release = artifacts.release;
  const local = artifacts.localAab;
  const previous = artifacts.previousRelease;
  const artifactCheck = readiness.checks.find((check) => check.id === 'artifact-valid');
  const signingCheck = readiness.checks.find((check) => check.id === 'release-signing');
  const checksumCheck = readiness.checks.find((check) => check.id === 'artifact-checksum');
  const page16 = readiness.checks.find((check) => check.id === 'page-16kb');

  return (
    <>
      <PageHeader
        eyebrow="Evidence"
        title="Build history"
        description="The published bundle is the source of truth. Local rebuilds, however convenient, are never treated as proof of what users receive."
        actions={
          <span className="chip">
            <GitBranch size={12} /> {repo.branch ?? 'detached'}
          </span>
        }
      />

      <div className="space-y-5">
        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          <StatCard
            label="Published release"
            value={artifacts.releaseTag ?? '—'}
            sub={release ? `${formatBytes(release.sizeBytes)} · ${relativeTime(release.modifiedAt)}` : 'not available'}
            tone="accent"
            icon={<Package size={17} />}
          />
          <StatCard
            label="Artifact validation"
            value={artifactCheck?.status ?? 'BLOCKED'}
            sub={release ? `bundletool ${release.bundletoolValid ? 'valid' : 'failed'} · jarsigner ${release.jarsignerValid ? 'valid' : 'failed'}` : 'No artifact.'}
            tone={artifactCheck?.status === 'PASS' ? 'success' : 'danger'}
            icon={<ShieldCheck size={17} />}
          />
          <StatCard
            label="Signing identity"
            value={signingCheck?.status ?? 'BLOCKED'}
            sub={release?.certDn ?? 'No certificate read.'}
            tone={signingCheck?.status === 'PASS' ? 'success' : 'danger'}
            icon={<HardDrive size={17} />}
          />
          <StatCard
            label="Checksum + 16 KB"
            value={`${checksumCheck?.status ?? '—'} / ${page16?.status ?? '—'}`}
            sub={release?.page16kb.checked ? `${release.page16kb.checkedLibs} arm64 libs · LOAD ≥ 0x4000` : 'No ELF inspection'}
            tone={checksumCheck?.status === 'PASS' && page16?.status === 'PASS' ? 'success' : 'warning'}
          />
        </div>

        {!release ? (
          <Callout tone="warning" title="Published AAB not available">
            Enable network access and run <code>npm run evidence:download</code>. Until then the published artifact
            checks stay BLOCKED; the local rebuild cannot substitute for them.
          </Callout>
        ) : null}

        <div className="grid gap-4 xl:grid-cols-[1.15fr_1fr]">
          <SectionCard
            title="Published artifact"
            description="Downloaded from the GitHub release and analysed byte-for-byte."
            action={
              artifacts.releaseUrl ? (
                <a href={artifacts.releaseUrl} target="_blank" rel="noreferrer noopener" className="btn btn-sm">
                  Release <ExternalLink size={12} />
                </a>
              ) : null
            }
          >
            {release ? (
              <>
                <div className="mb-3 flex flex-wrap items-center gap-2">
                  <span className="font-mono text-[0.76rem]">{release.fileName}</span>
                  <StatusBadge status={artifactCheck?.status ?? 'BLOCKED'} />
                  {artifacts.checksumVerified ? (
                    <span className="chip text-success">checksum verified</span>
                  ) : (
                    <span className="chip text-warning">checksum not verified</span>
                  )}
                </div>
                <dl>
                  <Fact label="Size" value={`${formatBytes(release.sizeBytes)} (${release.sizeBytes?.toLocaleString('en-GB') ?? '—'} bytes)`} />
                  <Fact label="SHA-256" value={release.sha256 ?? '—'} mono />
                  <Fact label="Package" value={release.packageName ?? '—'} mono />
                  <Fact label="Version" value={`${release.versionName ?? '?'} (versionCode ${release.versionCode ?? '?'})`} />
                  <Fact label="SDK" value={`min ${release.minSdk ?? '?'} · target ${release.targetSdk ?? '?'}`} />
                  <Fact label="ABIs" value={release.abis.join(', ') || '—'} />
                  <Fact label="Certificate subject" value={release.certDn ?? '—'} />
                  <Fact label="Certificate SHA-256" value={release.certSha256 ?? '—'} mono />
                  <Fact label="Certificate validity" value={`${release.certValidFrom ?? '?'} → ${release.certValidTo ?? '?'}`} />
                  <Fact label="bundletool validate" value={<Bool value={release.bundletoolValid} />} />
                  <Fact label="jarsigner -verify" value={<Bool value={release.jarsignerValid} />} />
                  <Fact label="16 KB page compatibility" value={<Bool value={release.page16kb.pass} />} />
                  <Fact label="Production Supabase host embedded" value={<Bool value={release.containsProductionSupabaseUrl} />} />
                  <Fact label="Placeholder / localhost host embedded" value={<Bool value={release.containsPlaceholderSupabaseUrl} />} />
                  <Fact label="service_role marker" value={<Bool value={release.containsServiceRoleMarker} />} />
                </dl>
                <p className="mt-3 rounded-lg border border-[var(--border)] bg-[var(--surface)] px-3 py-2 text-[0.72rem] leading-relaxed muted">
                  {release.page16kb.detail}
                </p>
              </>
            ) : (
              <p className="text-[0.82rem] muted">No published artifact has been downloaded and inspected.</p>
            )}
          </SectionCard>

          <div className="space-y-4">
            <SectionCard
              title="Local rebuild vs published"
              description="A rebuild is useful for development and dangerous as release proof."
            >
              <div className="table-wrap">
                <table className="table">
                  <thead>
                    <tr>
                      <th>Artifact</th>
                      <th>Size</th>
                      <th>SHA-256</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr>
                      <td className="strong">Published AAB</td>
                      <td>{formatBytes(release?.sizeBytes)}</td>
                      <td className="font-mono text-[0.66rem]">{release?.sha256?.slice(0, 16) ?? '—'}…</td>
                    </tr>
                    <tr>
                      <td className="strong">Local AAB</td>
                      <td>{formatBytes(local?.sizeBytes)}</td>
                      <td className="font-mono text-[0.66rem]">{local?.sha256?.slice(0, 16) ?? '—'}…</td>
                    </tr>
                    {previous ? (
                      <tr>
                        <td className="strong">v{previous.versionName} APK</td>
                        <td>{formatBytes(previous.sizeBytes)}</td>
                        <td className="font-mono text-[0.66rem]">{previous.sha256?.slice(0, 16) ?? '—'}…</td>
                      </tr>
                    ) : null}
                  </tbody>
                </table>
              </div>
              {release && local && release.sha256 !== local.sha256 ? (
                <p className="mt-3 text-[0.74rem] leading-relaxed text-warning">
                  The local AAB is not byte-identical to the published artifact. That is expected for a rebuild, and it
                  is exactly why the published bytes are used for signing, checksum and page-size checks.
                </p>
              ) : null}
            </SectionCard>

            <SectionCard title="Repository facts" description="Version and identity come from the release commit.">
              <dl>
                <Fact label="Commit" value={repo.head.shortSha ?? '—'} mono />
                <Fact label="Commit date" value={formatDateTime(repo.head.date)} />
                <Fact label="Subject" value={repo.head.subject ?? '—'} />
                <Fact label="pubspec version" value={`${repo.version.name ?? '?'}+${repo.version.code ?? '?'}`} />
                <Fact label="applicationId" value={repo.appId ?? '—'} mono />
                <Fact label="namespace" value={repo.namespace ?? '—'} mono />
                <Fact
                  label="Key properties present"
                  value={<Bool value={repo.files.keyProperties} />}
                />
                <Fact label="Keystore in repo" value={<Bool value={repo.files.keystore} />} />
              </dl>
              <p className="mt-2 text-[0.72rem] leading-relaxed muted">
                A keystore present in the working tree is not automatically committed; the security scan and git
                tracking determine what is exposed. Signing keys must never be committed.
              </p>
            </SectionCard>
          </div>
        </div>

        <SectionCard
          title="GitHub release history"
          description="Asset sizes and target commits as published by GitHub, not from documentation."
          padded={false}
        >
          {github?.releases?.length ? (
            <div className="table-wrap border-0">
              <table className="table">
                <thead>
                  <tr>
                    <th>Release</th>
                    <th>Published</th>
                    <th>Target commit</th>
                    <th>Assets</th>
                    <th />
                  </tr>
                </thead>
                <tbody>
                  {github.releases.map((releaseEntry) => (
                    <tr key={releaseEntry.tag}>
                      <td className="strong">{releaseEntry.tag}</td>
                      <td>{formatDateTime(releaseEntry.publishedAt)}</td>
                      <td className="font-mono text-[0.68rem]">{releaseEntry.commit?.slice(0, 12) ?? '—'}</td>
                      <td>
                        {releaseEntry.assets.map((asset) => (
                          <div key={asset.name} className="flex items-center gap-1.5 text-[0.72rem]">
                            <Download size={11} className="faint" />
                            {asset.name} · {formatBytes(asset.size)}
                          </div>
                        ))}
                      </td>
                      <td>
                        <a href={releaseEntry.url} target="_blank" rel="noreferrer noopener" className="btn btn-sm">
                          Open <ExternalLink size={11} />
                        </a>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : (
            <div className="p-5">
              <p className="text-[0.82rem] muted">
                GitHub release data is unavailable. {github?.error ?? 'Configure GITHUB_TOKEN for higher rate limits.'}
              </p>
            </div>
          )}
        </SectionCard>

        <div className="grid gap-4 xl:grid-cols-2">
          <SectionCard title="Release workflow runs" description="The CI that produced the published artifacts." padded={false}>
            {github?.workflowRuns?.length ? (
              <div className="table-wrap border-0">
                <table className="table">
                  <thead>
                    <tr>
                      <th>Run</th>
                      <th>Branch</th>
                      <th>Result</th>
                      <th>Duration</th>
                      <th />
                    </tr>
                  </thead>
                  <tbody>
                    {github.workflowRuns.slice(0, 8).map((run) => (
                      <tr key={run.id}>
                        <td>
                          <div className="strong">#{run.id}</div>
                          <div className="font-mono text-[0.64rem] faint">{run.sha.slice(0, 8)}</div>
                        </td>
                        <td>{run.branch || '—'}</td>
                        <td>
                          <span
                            className={`status-badge ${run.conclusion === 'success' ? 'status-pass' : run.conclusion === 'failure' ? 'status-fail' : 'status-neutral'}`}
                          >
                            {run.conclusion ?? run.status}
                          </span>
                        </td>
                        <td>{formatDuration(run.durationMs)}</td>
                        <td>
                          <a href={run.url} target="_blank" rel="noreferrer noopener" className="link text-[0.72rem]">
                            logs
                          </a>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            ) : (
              <p className="p-5 text-[0.82rem] muted">No workflow runs were returned.</p>
            )}
          </SectionCard>

          <SectionCard title="CI runs" description="Main branch health, separate from release execution." padded={false}>
            {github?.ciRuns?.length ? (
              <div className="table-wrap border-0">
                <table className="table">
                  <thead>
                    <tr>
                      <th>Run</th>
                      <th>Branch</th>
                      <th>Result</th>
                      <th>When</th>
                      <th />
                    </tr>
                  </thead>
                  <tbody>
                    {github.ciRuns.slice(0, 8).map((run) => (
                      <tr key={run.id}>
                        <td className="strong">#{run.id}</td>
                        <td className="max-w-[150px] truncate" title={run.branch}>
                          {run.branch || '—'}
                        </td>
                        <td>
                          <span
                            className={`status-badge ${run.conclusion === 'success' ? 'status-pass' : run.conclusion === 'failure' ? 'status-fail' : 'status-neutral'}`}
                          >
                            {run.conclusion ?? run.status}
                          </span>
                        </td>
                        <td>{relativeTime(run.updatedAt)}</td>
                        <td>
                          <a href={run.url} target="_blank" rel="noreferrer noopener" className="link text-[0.72rem]">
                            logs
                          </a>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            ) : (
              <p className="p-5 text-[0.82rem] muted">No CI runs were returned.</p>
            )}
          </SectionCard>
        </div>

        <Callout tone="danger" title="Signing continuity is still an owner action">
          The published v2.9.1 bundle verifies against the expected Weekend certificate. That proves the certificate,
          not that the original upload keystore can be recovered. If the keystore is lost, Play App Signing must be
          handled explicitly by the owner — never by generating a replacement key silently.
        </Callout>

        <div className="flex flex-wrap gap-2">
          <Link href="/security" className="btn btn-sm">
            Security evidence
          </Link>
          <Link href="/tests" className="btn btn-sm">
            Test results
          </Link>
          <Link href="/readiness" className="btn btn-sm">
            Readiness checks
          </Link>
        </div>
      </div>
    </>
  );
}
