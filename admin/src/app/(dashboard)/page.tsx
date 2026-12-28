import Link from 'next/link';
import {
  Activity,
  AlertTriangle,
  ArrowRight,
  CheckCircle2,
  CircleSlash,
  FileWarning,
  FlaskConical,
  GitCommitHorizontal,
  Package,
  ShieldCheck,
  Smartphone,
  Sparkles,
} from 'lucide-react';
import { loadDashboard } from '@/lib/dashboard';
import { formatBytes, formatDateTime, relativeTime } from '@/lib/format';
import { Callout, DecisionBanner, EmptyState, PageHeader, SectionCard, StatCard, StatusBadge } from '@/components/ui';
import { CategoryBars, ReadinessDonut } from '@/components/charts';

export const dynamic = 'force-dynamic';

export default async function OverviewPage() {
  const data = await loadDashboard();
  const { snapshot, readiness, recommendations, issues, audit, findings } = data;

  if (!snapshot) {
    return (
      <>
        <PageHeader
          eyebrow="Release control"
          title="Release overview"
          description="A single evidence-driven view of whether Weekend is ready to ship."
        />
        <EmptyState
          title="No evidence snapshot yet"
          description={data.error ?? 'Generate the evidence snapshot to populate every view.'}
          action={
            <code className="rounded-lg border border-[var(--border)] bg-[var(--surface)] px-3 py-2 font-mono text-[0.76rem]">
              cd admin && npm run evidence
            </code>
          }
        />
      </>
    );
  }

  const totalTests = (snapshot.tests.flutter?.total ?? 0) + (snapshot.tests.python?.total ?? 0);
  const failedTests = (snapshot.tests.flutter?.failed ?? 0) + (snapshot.tests.python?.failed ?? 0);
  const release = snapshot.artifacts.release;
  const latestRelease = snapshot.performance.releases.at(-1);
  const criticalFindings = findings.filter((finding) => finding.severity === 'critical');
  const openIssues = issues.filter((issue) => !['VERIFIED', 'ACCEPTED_RISK'].includes(issue.status));
  const topRecommendations = recommendations.slice(0, 4);

  return (
    <>
      <PageHeader
        eyebrow="Release control"
        title="Release overview"
        description="Evidence, not assertion. Every status on this dashboard is traceable to a repository fact, a published artifact, a recorded test run or a live probe."
        actions={
          <>
            <span className="chip">
              <GitCommitHorizontal size={12} />
              {snapshot.repo.head.shortSha ?? 'unknown'}
            </span>
            <Link href="/reports" className="btn btn-sm">
              Generate report
            </Link>
            <Link href="/readiness" className="btn btn-primary btn-sm">
              Review 26 checks <ArrowRight size={14} />
            </Link>
          </>
        }
      />

      <div className="animate-in space-y-5">
        <DecisionBanner
          decision={readiness.decision}
          label={readiness.decisionLabel}
          reason={readiness.decisionReason}
          coverage={readiness.evidenceCoverage}
        />

        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          <StatCard
            label="Mandatory checks passed"
            value={`${readiness.counts.PASS}/${readiness.checks.length}`}
            sub={`${readiness.counts.FAIL} FAIL · ${readiness.counts.BLOCKED} BLOCKED · ${readiness.counts.NOT_TESTED} NOT TESTED`}
            tone={readiness.counts.PASS === readiness.checks.length ? 'success' : 'warning'}
            icon={<ShieldCheck size={17} />}
            href="/readiness"
          />
          <StatCard
            label="Critical findings"
            value={criticalFindings.length}
            sub={
              criticalFindings.length
                ? criticalFindings
                    .slice(0, 2)
                    .map((finding) => finding.title)
                    .join(' · ')
                : 'No critical findings in the current snapshot.'
            }
            tone={criticalFindings.length ? 'danger' : 'success'}
            icon={<AlertTriangle size={17} />}
            href="/issues"
          />
          <StatCard
            label="Automated tests"
            value={totalTests.toLocaleString('en-GB')}
            sub={`${failedTests} failed · Flutter ${snapshot.tests.flutter?.passed ?? 0} pass · Python ${snapshot.tests.python?.passed ?? 0} pass`}
            tone={failedTests ? 'danger' : 'success'}
            icon={<FlaskConical size={17} />}
            href="/tests"
          />
          <StatCard
            label="Published release"
            value={snapshot.artifacts.releaseTag ?? snapshot.repo.version.name ?? '—'}
            sub={
              release
                ? `${formatBytes(release.sizeBytes)} AAB · verified ${release.versionName}+${release.versionCode}`
                : 'Published artifact not verified.'
            }
            tone={release ? 'accent' : 'blocked'}
            icon={<Package size={17} />}
            href="/builds"
          />
        </div>

        <div className="grid gap-4 xl:grid-cols-[1.15fr_1fr]">
          <SectionCard
            title="Readiness by category"
            description="Coverage counts PASS only. A category with a failure cannot appear healthy."
            action={
              <Link href="/readiness" className="btn btn-sm">
                All checks
              </Link>
            }
          >
            <div className="grid gap-4 md:grid-cols-[240px_1fr] md:items-center">
              <ReadinessDonut counts={readiness.counts} />
              <CategoryBars
                data={readiness.categories.map((category) => ({
                  category: category.category,
                  passed: category.passed,
                  total: category.total,
                  percent: Math.round((category.passed / Math.max(1, category.total)) * 100),
                }))}
              />
            </div>
            <div className="mt-3 flex flex-wrap gap-1.5 border-t border-[var(--border)] pt-3">
              {readiness.categories.map((category) => (
                <span key={category.category} className="chip">
                  <span className={`size-1.5 rounded-full ${category.status === 'PASS' ? 'bg-[var(--success)]' : category.status === 'FAIL' ? 'bg-[var(--danger)]' : 'bg-[var(--blocked)]'}`} />
                  {category.category} · {category.passed}/{category.total}
                </span>
              ))}
            </div>
          </SectionCard>

          <SectionCard
            title="Release integrity"
            description="The exact artifact, the exact commit, and the exact evidence time."
          >
            <dl className="space-y-0">
              <div className="flex items-center justify-between gap-3 border-b border-[var(--border)] py-2.5">
                <dt className="text-[0.76rem] muted">Evidence snapshot</dt>
                <dd className="text-right font-mono text-[0.72rem]">{formatDateTime(snapshot.generatedAt)}</dd>
              </div>
              <div className="flex items-center justify-between gap-3 border-b border-[var(--border)] py-2.5">
                <dt className="text-[0.76rem] muted">Release workflow</dt>
                <dd className="flex items-center gap-2 text-[0.76rem]">
                  {snapshot.github?.workflowRuns.find((run) => run.conclusion === 'success') ? (
                    <>
                      <CheckCircle2 size={14} className="text-success" /> succeeded
                    </>
                  ) : (
                    <>
                      <CircleSlash size={14} className="text-blocked" /> unavailable
                    </>
                  )}
                </dd>
              </div>
              <div className="flex items-center justify-between gap-3 border-b border-[var(--border)] py-2.5">
                <dt className="text-[0.76rem] muted">Artifact SHA-256</dt>
                <dd className="max-w-[220px] truncate font-mono text-[0.68rem]" title={release?.sha256 ?? undefined}>
                  {release?.sha256 ?? '—'}
                </dd>
              </div>
              <div className="flex items-center justify-between gap-3 border-b border-[var(--border)] py-2.5">
                <dt className="text-[0.76rem] muted">Signing certificate</dt>
                <dd className="flex items-center gap-2 text-[0.76rem]">
                  <StatusBadge status={readiness.checks.find((c) => c.id === 'release-signing')?.status ?? 'BLOCKED'} />
                </dd>
              </div>
              <div className="flex items-center justify-between gap-3 border-b border-[var(--border)] py-2.5">
                <dt className="text-[0.76rem] muted">Privacy policy</dt>
                <dd className="flex items-center gap-2 text-[0.76rem]">
                  <StatusBadge status={readiness.checks.find((c) => c.id === 'privacy-policy')?.status ?? 'BLOCKED'} />
                  <span className="font-mono text-[0.66rem] faint">
                    {snapshot.play.privacyProbe?.bytes ?? '—'} B
                  </span>
                </dd>
              </div>
              <div className="flex items-center justify-between gap-3 py-2.5">
                <dt className="text-[0.76rem] muted">Open issues</dt>
                <dd className="text-[0.76rem]">
                  {openIssues.length} tracked · {findings.length} derived
                </dd>
              </div>
            </dl>
            {snapshot.warnings.length ? (
              <div className="mt-3 rounded-xl border border-[var(--warning)] bg-[var(--warning-soft)] p-3 text-[0.72rem] leading-relaxed">
                <div className="mb-1 flex items-center gap-1.5 font-semibold text-warning">
                  <FileWarning size={13} /> {snapshot.warnings.length} collector warning(s)
                </div>
                <ul className="list-disc space-y-0.5 pl-4 text-[var(--text-secondary)]">
                  {snapshot.warnings.slice(0, 3).map((warning) => (
                    <li key={warning}>{warning}</li>
                  ))}
                </ul>
              </div>
            ) : null}
          </SectionCard>
        </div>

        <div className="grid gap-4 xl:grid-cols-[1.4fr_1fr]">
          <SectionCard
            title="Recommended next actions"
            description="Ranked by release impact, not by ease. Owner approval is required where marked."
            action={
              <Link href="/issues" className="btn btn-sm">
                All remediation
              </Link>
            }
          >
            <ol className="space-y-2.5">
              {topRecommendations.map((recommendation) => (
                <li key={recommendation.id} className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3.5">
                  <div className="flex items-start gap-3">
                    <span className="grid size-7 shrink-0 place-items-center rounded-lg bg-[var(--accent-soft)] font-display text-[0.78rem] font-bold text-accent">
                      {recommendation.rank}
                    </span>
                    <div className="min-w-0 flex-1">
                      <div className="flex flex-wrap items-center gap-2">
                        <h3 className="text-[0.84rem] font-semibold leading-snug">{recommendation.title}</h3>
                        <span className="status-badge status-neutral">{recommendation.priority}</span>
                        {recommendation.ownerApproval ? (
                          <span className="chip text-[var(--warning)]">owner approval</span>
                        ) : null}
                      </div>
                      <p className="mt-1 text-[0.76rem] leading-relaxed muted">{recommendation.why}</p>
                      <Link
                        href={recommendation.actionHref}
                        className="mt-2 inline-flex items-center gap-1 text-[0.72rem] font-semibold text-accent hover:underline"
                      >
                        {recommendation.actionLabel} <ArrowRight size={12} />
                      </Link>
                    </div>
                  </div>
                </li>
              ))}
              {topRecommendations.length === 0 ? (
                <p className="rounded-xl border border-dashed border-[var(--border-strong)] p-6 text-center text-[0.8rem] muted">
                  No recommendations are pending.
                </p>
              ) : null}
            </ol>
          </SectionCard>

          <div className="space-y-4">
            <SectionCard title="Live evidence probes" description="Checks that talk to the outside world.">
              <div className="space-y-2.5">
                {[
                  {
                    label: 'Privacy policy',
                    status: snapshot.play.privacyProbe?.ok ? ('PASS' as const) : ('FAIL' as const),
                    detail: `HTTP ${snapshot.play.privacyProbe?.statusCode ?? '—'} · ${snapshot.play.privacyProbe?.bytes ?? '—'} bytes · parked ${snapshot.play.privacyProbe?.parked ? 'yes' : 'no'}`,
                    href: '/play-compliance',
                    icon: <Smartphone size={14} />,
                  },
                  {
                    label: 'Supabase reachability',
                    status:
                      snapshot.backend.probes.find((probe) => probe.status === 'PASS')?.status ??
                      ('BLOCKED' as const),
                    detail: snapshot.backend.configured
                      ? `${snapshot.backend.probes.length} probes · ${snapshot.backend.host ?? 'unknown host'}`
                      : 'No monitoring credentials configured.',
                    href: '/backend-health',
                    icon: <Activity size={14} />,
                  },
                  {
                    label: 'Dependency advisories',
                    status: snapshot.security.dependencyScan.status,
                    detail: `${snapshot.security.dependencyScan.vulnerabilities.length} vulnerabilities · ${snapshot.security.dependencyScan.packagesScanned} packages`,
                    href: '/security',
                    icon: <ShieldCheck size={14} />,
                  },
                  {
                    label: 'GitHub integration',
                    status: snapshot.github?.available ? ('PASS' as const) : ('BLOCKED' as const),
                    detail: snapshot.github?.available
                      ? `${snapshot.github.releases.length} releases · ${snapshot.github.workflowRuns.length} release runs`
                      : snapshot.github?.error ?? 'Not configured.',
                    href: '/builds',
                    icon: <GitCommitHorizontal size={14} />,
                  },
                ].map((probe) => (
                  <Link
                    key={probe.label}
                    href={probe.href}
                    className="flex items-start gap-2.5 rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3 transition-colors hover:border-[var(--border-strong)]"
                  >
                    <span className="mt-0.5 faint">{probe.icon}</span>
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center justify-between gap-2">
                        <span className="text-[0.79rem] font-semibold">{probe.label}</span>
                        <StatusBadge status={probe.status} />
                      </div>
                      <p className="mt-0.5 text-[0.72rem] leading-relaxed muted">{probe.detail}</p>
                    </div>
                  </Link>
                ))}
              </div>
            </SectionCard>

            <SectionCard title="Latest activity" description="Audited administrative actions.">
              <ul className="space-y-2.5">
                {audit.slice(0, 5).map((entry) => (
                  <li key={entry.id} className="flex items-start gap-2.5">
                    <span className="mt-1.5 size-1.5 shrink-0 rounded-full bg-[var(--accent)]" />
                    <div className="min-w-0">
                      <div className="text-[0.78rem] font-medium">{entry.action}</div>
                      <div className="text-[0.7rem] muted">
                        {entry.actor} · {relativeTime(entry.timestamp)} · {entry.outcome}
                      </div>
                    </div>
                  </li>
                ))}
                {audit.length === 0 ? (
                  <li className="text-[0.78rem] muted">No administrative actions recorded yet.</li>
                ) : null}
              </ul>
              <Link href="/settings#audit" className="mt-3 inline-flex items-center gap-1 text-[0.72rem] font-semibold text-accent hover:underline">
                Open audit log <ArrowRight size={12} />
              </Link>
            </SectionCard>
          </div>
        </div>

        <Callout tone="info" title="How to read this dashboard">
          A percentage never upgrades a failed mandatory check. PASS requires direct evidence; BLOCKED means the
          evidence cannot be collected in this environment; NOT TESTED means no one has executed the check. The
          latest release documentation claims GO, but the live privacy policy is a parked-domain redirect, so the
          control center records FAIL and removes the GO claim.
        </Callout>

        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {[
            {
              href: '/builds',
              label: 'Build history',
              value: latestRelease ? `${latestRelease.tag} · ${formatBytes(latestRelease.aabBytes)}` : 'No releases',
              icon: <Package size={15} />,
            },
            {
              href: '/tests',
              label: 'Test results',
              value: `${totalTests} cases · ${failedTests} failing`,
              icon: <FlaskConical size={15} />,
            },
            {
              href: '/security',
              label: 'Security centre',
              value: `${snapshot.security.secretScan.findings.length} secret findings · ${snapshot.security.dependencyScan.vulnerabilities.length} advisories`,
              icon: <ShieldCheck size={15} />,
            },
            {
              href: '/play-compliance',
              label: 'Play compliance',
              value: `${snapshot.play.storeAssets.screenshots} screenshots · ${snapshot.play.firebaseConfigured ? 'FCM ready' : 'FCM missing'}`,
              icon: <Smartphone size={15} />,
            },
          ].map((entry) => (
            <Link
              key={entry.href}
              href={entry.href}
              className="card card-hover flex items-center gap-3 p-4"
            >
              <span className="grid size-9 place-items-center rounded-xl bg-[var(--accent-soft)] text-accent">
                {entry.icon}
              </span>
              <div className="min-w-0">
                <div className="eyebrow">{entry.label}</div>
                <div className="mt-0.5 truncate text-[0.8rem] font-medium">{entry.value}</div>
              </div>
              <Sparkles size={14} className="ml-auto shrink-0 faint" />
            </Link>
          ))}
        </div>
      </div>
    </>
  );
}
