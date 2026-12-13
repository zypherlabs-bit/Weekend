import Link from 'next/link';
import { AlertTriangle, CheckCircle2, Fingerprint, KeyRound, Lock, ScanSearch, ShieldCheck, ShieldQuestion, XCircle } from 'lucide-react';
import { loadDashboard } from '@/lib/dashboard';
import { formatDateTime } from '@/lib/format';
import { Callout, EmptyState, PageHeader, SectionCard, StatCard, StatusBadge } from '@/components/ui';

export const dynamic = 'force-dynamic';

export default async function SecurityPage() {
  const { snapshot, readiness } = await loadDashboard();
  if (!snapshot) {
    return (
      <>
        <PageHeader eyebrow="Evidence" title="Security centre" description="Secrets, dependencies, manifest and live authorization posture." />
        <EmptyState title="No security evidence" description="Generate the snapshot to run the secret and dependency scans." />
      </>
    );
  }
  const { security, repo } = snapshot;
  const secretCheck = readiness.checks.find((check) => check.id === 'secret-scan');
  const dependencyCheck = readiness.checks.find((check) => check.id === 'dependency-scan');
  const manifestCheck = readiness.checks.find((check) => check.id === 'manifest-security');
  const rlsCheck = readiness.checks.find((check) => check.id === 'rls-live');
  const authCheck = readiness.checks.find((check) => check.id === 'auth-mfa');
  const findings = security.secretScan.findings;
  const vulnerabilities = security.dependencyScan.vulnerabilities;
  const severe = vulnerabilities.filter((vulnerability) => ['critical', 'high'].includes(vulnerability.severity));

  return (
    <>
      <PageHeader
        eyebrow="Evidence"
        title="Security centre"
        description="Repository and release security evidence, with live authorization gaps stated plainly instead of converted into a score."
        actions={
          <span className="chip">
            <ScanSearch size={12} /> scanned {formatDateTime(security.secretScan.scannedAt)}
          </span>
        }
      />

      <div className="space-y-5">
        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          <StatCard label="Secret scan" value={secretCheck?.status ?? '—'} sub={`${security.secretScan.scannedFiles} files · ${findings.length} findings`} tone={secretCheck?.status === 'PASS' ? 'success' : 'danger'} icon={<KeyRound size={16} />} />
          <StatCard label="Dependency advisories" value={dependencyCheck?.status ?? '—'} sub={`${vulnerabilities.length} total · ${severe.length} critical/high`} tone={dependencyCheck?.status === 'PASS' ? 'success' : dependencyCheck?.status === 'BLOCKED' ? 'blocked' : 'danger'} icon={<ShieldCheck size={16} />} />
          <StatCard label="Android manifest" value={manifestCheck?.status ?? '—'} sub={`cleartext ${security.manifest.cleartextTraffic === false ? 'off' : 'unknown'} · backups ${security.manifest.allowBackup === false ? 'off' : 'unknown'}`} tone={manifestCheck?.status === 'PASS' ? 'success' : 'danger'} icon={<Fingerprint size={16} />} />
          <StatCard label="Live RLS" value={rlsCheck?.status ?? 'BLOCKED'} sub="Policies exist in migrations; no cross-user live test." tone="blocked" icon={<ShieldQuestion size={16} />} />
        </div>

        <Callout tone="danger" title="The GO claim is not supported by the security evidence">
          The repository still contains <code>docs/PLAY_STORE_PRODUCTION_READINESS_CERTIFICATION.md</code> claiming GO.
          The snapshot records 2 failing Python security tests, no live RLS proof, no deletion test, and a parked
          privacy URL. The control center therefore records NO-GO. Existing documents are treated as claims, not
          evidence.
        </Callout>

        <div className="grid gap-4 xl:grid-cols-[1.2fr_1fr]">
          <SectionCard title="Secret and credential scan" description="Tracked text files plus the published binary." padded={false}>
            {findings.length ? (
              <div className="table-wrap border-0">
                <table className="table">
                  <thead>
                    <tr>
                      <th>Severity</th>
                      <th>Rule</th>
                      <th>Location</th>
                      <th>Detail</th>
                    </tr>
                  </thead>
                  <tbody>
                    {findings.map((finding) => (
                      <tr key={`${finding.rule}-${finding.path}-${finding.line}`}>
                        <td>
                          <span className={`status-badge ${['critical', 'high'].includes(finding.severity) ? 'status-fail' : 'status-neutral'}`}>
                            {finding.severity}
                          </span>
                        </td>
                        <td className="font-mono text-[0.72rem]">{finding.rule}</td>
                        <td className="break-all font-mono text-[0.68rem]">
                          {finding.path}:{finding.line}
                        </td>
                        <td>{finding.detail}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            ) : (
              <div className="flex items-start gap-3 p-5">
                <CheckCircle2 size={18} className="mt-0.5 shrink-0 text-success" />
                <div>
                  <div className="text-[0.84rem] font-semibold">No complete private key or live token was found</div>
                  <p className="mt-1 text-[0.78rem] leading-relaxed muted">
                    {security.secretScan.note} The binary scan reports{' '}
                    {security.secretScan.binaryFindings.length} credential finding(s). A Python contract still fails on
                    the PEM header constant; that is a test-policy failure, not a leaked key, and it remains visible on
                    the Test Results page.
                  </p>
                </div>
              </div>
            )}
          </SectionCard>

          <SectionCard title="Admin surface controls" description="How the control center itself is protected.">
            <ul className="space-y-2.5">
              {[
                ['Password hashing', 'scrypt (N=16384, r=8, p=1), 64-byte derived key, per-account salt.'],
                ['Second factor', 'TOTP required for every login; sessions refuse an amr without totp.'],
                ['Session', 'HS256 JWT in an HttpOnly, SameSite=Strict cookie, 8-hour expiry, Secure in production.'],
                ['RBAC', 'viewer reads; admin records verification/issues/jobs; owner signs release decisions and freezes.'],
                ['Auditing', 'Login, logout, manual verification, issue, job, release and report actions are appended to an audit log.'],
                ['Rate limiting', '5 failed logins per 15 minutes, then a 15-minute lockout, keyed by account + IP.'],
                ['Secrets', 'No service-role key, signing key or GitHub token is ever sent to the browser.'],
              ].map(([label, detail]) => (
                <li key={label} className="flex items-start gap-2.5">
                  <Lock size={13} className="mt-1 shrink-0 text-success" />
                  <div>
                    <div className="text-[0.78rem] font-semibold">{label}</div>
                    <div className="text-[0.73rem] leading-relaxed muted">{detail}</div>
                  </div>
                </li>
              ))}
            </ul>
            <Link href="/settings" className="mt-3 inline-flex text-[0.73rem] font-semibold text-accent hover:underline">
              Review administrator settings →
            </Link>
          </SectionCard>
        </div>

        <SectionCard title="Dependency advisories (OSV)" description="Locked Pub packages queried against Google's OSV database." padded={false}>
          {vulnerabilities.length ? (
            <div className="table-wrap border-0">
              <table className="table">
                <thead>
                  <tr>
                    <th>Severity</th>
                    <th>Advisory</th>
                    <th>Package</th>
                    <th>Summary</th>
                  </tr>
                </thead>
                <tbody>
                  {vulnerabilities.map((vulnerability) => (
                    <tr key={`${vulnerability.id}-${vulnerability.package}`}>
                      <td>
                        <span className={`status-badge ${['critical', 'high'].includes(vulnerability.severity) ? 'status-fail' : 'status-neutral'}`}>
                          {vulnerability.severity}
                        </span>
                      </td>
                      <td>
                        {vulnerability.url ? (
                          <a href={vulnerability.url} target="_blank" rel="noreferrer noopener" className="link font-mono text-[0.7rem]">
                            {vulnerability.id}
                          </a>
                        ) : (
                          vulnerability.id
                        )}
                      </td>
                      <td className="font-mono text-[0.7rem]">
                        {vulnerability.package}@{vulnerability.version}
                      </td>
                      <td>{vulnerability.summary}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : (
            <p className="p-5 text-[0.82rem] muted">
              {security.dependencyScan.note ?? 'No advisories were returned.'}
            </p>
          )}
        </SectionCard>

        <div className="grid gap-4 xl:grid-cols-2">
          <SectionCard title="Android manifest posture" description={security.manifest.source}>
            <dl className="grid grid-cols-2 gap-3">
              <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
                <dt className="eyebrow">Cleartext traffic</dt>
                <dd className="mt-1 flex items-center gap-1.5 text-[0.82rem] font-semibold">
                  {security.manifest.cleartextTraffic === false ? (
                    <><CheckCircle2 size={14} className="text-success" /> disabled</>
                  ) : (
                    <><XCircle size={14} className="text-danger" /> not disabled</>
                  )}
                </dd>
              </div>
              <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
                <dt className="eyebrow">Backups</dt>
                <dd className="mt-1 flex items-center gap-1.5 text-[0.82rem] font-semibold">
                  {security.manifest.allowBackup === false ? (
                    <><CheckCircle2 size={14} className="text-success" /> disabled</>
                  ) : (
                    <><XCircle size={14} className="text-danger" /> not disabled</>
                  )}
                </dd>
              </div>
            </dl>
            <div className="mt-3">
              <div className="eyebrow mb-1.5">Declared permissions</div>
              <div className="flex flex-wrap gap-1.5">
                {security.manifest.permissions.map((permission) => (
                  <span key={permission} className="chip font-mono text-[0.62rem]">
                    {permission.replace('android.permission.', '')}
                  </span>
                ))}
              </div>
            </div>
            <div className="mt-3">
              <div className="eyebrow mb-1.5">Exported components</div>
              <div className="flex flex-wrap gap-1.5">
                {security.manifest.exportedComponents.map((component) => (
                  <span key={component} className="chip font-mono text-[0.62rem]">
                    {component}
                  </span>
                ))}
                {security.manifest.exportedComponents.length === 0 ? (
                  <span className="text-[0.76rem] muted">None detected.</span>
                ) : null}
              </div>
            </div>
            {security.manifest.findings.length ? (
              <ul className="mt-3 list-disc space-y-1 pl-4 text-[0.76rem] text-warning">
                {security.manifest.findings.map((finding) => (
                  <li key={finding}>{finding}</li>
                ))}
              </ul>
            ) : (
              <p className="mt-3 flex items-center gap-1.5 text-[0.76rem] text-success">
                <CheckCircle2 size={13} /> No manifest findings in the current policy.
              </p>
            )}
          </SectionCard>

          <SectionCard title="Source review" description="What exists in the app, and what remains unverified.">
            <ul className="space-y-2">
              {[
                ['Authentication', security.sourceReview.authenticationImplemented, 'Supabase auth provider and sign-in screen.'],
                ['In-app account deletion', security.sourceReview.accountDeletionImplemented, 'Settings → delete account → password re-auth. Destructive live test still pending.'],
                ['Photo moderation gate', security.sourceReview.photoModerationImplemented, 'Only approved photos are returned; moderation live drill NOT TESTED.'],
                ['RLS policies in migrations', security.sourceReview.rlsPoliciesPresent, 'Migration 002 onward. Live enforcement BLOCKED.'],
                ['Adult-only migration', security.sourceReview.adultOnlyMigrationPresent, 'Migration 028 exists; live application unverified.'],
              ].map(([label, present, detail]) => (
                <li key={String(label)} className="flex items-start gap-2.5 rounded-xl border border-[var(--border)] bg-[var(--surface)] p-2.5">
                  {present ? <CheckCircle2 size={14} className="mt-0.5 shrink-0 text-success" /> : <AlertTriangle size={14} className="mt-0.5 shrink-0 text-warning" />}
                  <div>
                    <div className="text-[0.78rem] font-semibold">{label}</div>
                    <div className="text-[0.72rem] leading-relaxed muted">{detail}</div>
                  </div>
                </li>
              ))}
            </ul>
            <p className="mt-3 text-[0.74rem] leading-relaxed muted">{security.sourceReview.sessionStorageNote}</p>
            <div className="mt-3 flex flex-wrap gap-2">
              <StatusBadge status={authCheck?.status ?? 'NOT_TESTED'} />
              <span className="text-[0.72rem] muted">auth + MFA contract status</span>
            </div>
          </SectionCard>
        </div>

        <SectionCard title="Release binary credential scan" description="The published AAB, not the repository, is what users install.">
          {security.secretScan.binaryFindings.length ? (
            <ul className="space-y-2">
              {security.secretScan.binaryFindings.map((finding) => (
                <li key={finding.rule} className="rounded-xl border border-[var(--danger)] bg-[var(--danger-soft)] p-3 text-[0.78rem]">
                  <div className="font-semibold text-danger">{finding.rule}</div>
                  <div className="mt-1 muted">{finding.detail}</div>
                  <div className="mt-1 font-mono text-[0.66rem] faint">{finding.path}</div>
                </li>
              ))}
            </ul>
          ) : (
            <div className="flex items-start gap-3">
              <CheckCircle2 size={18} className="mt-0.5 shrink-0 text-success" />
              <p className="text-[0.8rem] leading-relaxed muted">
                No <code>service_role</code> marker, placeholder host or localhost host was found in the published
                binary. The production Supabase host was found where expected. This is a positive finding, but it does
                not replace a live RLS test.
              </p>
            </div>
          )}
          <p className="mt-3 font-mono text-[0.66rem] faint">
            commit {repo.head.shortSha ?? 'unknown'} · scan {formatDateTime(security.secretScan.scannedAt)}
          </p>
        </SectionCard>
      </div>
    </>
  );
}
