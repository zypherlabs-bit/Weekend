import Link from 'next/link';
import { AlertTriangle, CheckCircle2, ExternalLink, Lock, Mail, Smartphone, ShieldCheck, XCircle } from 'lucide-react';
import { loadDashboard } from '@/lib/dashboard';
import { formatDateTime } from '@/lib/format';
import { Callout, EmptyState, PageHeader, SectionCard, StatCard, StatusBadge } from '@/components/ui';
import { ManualVerificationForm } from '@/components/readiness-explorer';

export const dynamic = 'force-dynamic';

function Verdict({ ok }: { ok: boolean | null }) {
  if (ok == null) return <span className="text-blocked">unprobed</span>;
  return ok ? (
    <span className="inline-flex items-center gap-1 text-success">
      <CheckCircle2 size={13} className="mt-0.5" /> valid page
    </span>
  ) : (
    <span className="inline-flex items-center gap-1 text-danger">
      <XCircle size={13} className="mt-0.5" /> not usable
    </span>
  );
}

export default async function PlayCompliancePage() {
  const { snapshot, readiness } = await loadDashboard();
  if (!snapshot) {
    return (
      <>
        <PageHeader eyebrow="Evidence" title="Google Play compliance" description="Policy URLs, listing assets, declarations and target API." />
        <EmptyState title="No compliance evidence" description="Generate the evidence snapshot first." />
      </>
    );
  }
  const { play } = snapshot;
  const privacyCheck = readiness.checks.find((entry) => entry.id === 'privacy-policy');
  const deletionCheck = readiness.checks.find((entry) => entry.id === 'account-deletion');
  const firebaseCheck = readiness.checks.find((entry) => entry.id === 'firebase-push');
  const listingCheck = readiness.checks.find((entry) => entry.id === 'play-listing');

  return (
    <>
      <PageHeader
        eyebrow="Evidence"
        title="Google Play compliance"
        description="Play Console declarations cannot be read from the repository. This view shows what is verifiable here and what remains an owner action."
        actions={
          <span className="chip">
            <Smartphone size={12} />
            Play listing
          </span>
        }
      />

      <div className="space-y-5">
        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          <StatCard
            label="Privacy policy"
            value={privacyCheck?.status ?? '—'}
            sub={
              play?.privacyProbe
                ? `HTTP ${play.privacyProbe.statusCode ?? '—'} · ${play.privacyProbe.bytes ?? '—'} B · parked ${play.privacyProbe.parked ? 'yes' : 'no'}`
                : 'Not probed'
            }
            tone={privacyCheck?.status === 'PASS' ? 'success' : 'danger'}
            icon={<Lock size={16} />}
          />
          <StatCard
            label="Account deletion"
            value={deletionCheck?.status ?? '—'}
            sub={
              play?.accountDeletionProbe
                ? `HTTP ${play.accountDeletionProbe.statusCode ?? '—'} · ${play.accountDeletionProbe.bytes ?? '—'} B`
                : 'Not probed'
            }
            tone={deletionCheck?.status === 'PASS' ? 'success' : 'danger'}
            icon={<Mail size={16} />}
          />
          <StatCard
            label="Store assets"
            value={`${play.storeAssets.screenshots} screenshots`}
            sub={
              `feature graphic ${play.storeAssets.featureGraphic ? 'present' : 'missing'} · icon ${play.storeAssets.icon ? 'present' : 'missing'}`
            }
            tone={play.storeAssets.screenshots >= 2 ? 'accent' : 'warning'}
            icon={<ShieldCheck size={16} />}
          />
          <StatCard
            label="Firebase / FCM"
            value={firebaseCheck?.status ?? '—'}
            sub={`google-services.json ${play.googleServicesFile ? 'present' : 'missing'} · options placeholder ${!play.firebaseConfigured ? 'yes' : 'no'}`}
            tone={firebaseCheck?.status === 'PASS' ? 'success' : 'danger'}
            icon={<Smartphone size={16} />}
          />
        </div>

        <Callout tone="danger" title="The privacy policy is not usable">
          <span className="inline-flex items-start gap-3">
            <AlertTriangle size={13} className="mt-0.5 shrink-0 text-danger" />
            <div>
              <div className="text-[0.82rem] font-semibold">Parked-domain redirect stub</div>
              <p className="mt-1 leading-relaxed text-[var(--text-secondary)]">
                <code>{play.privacyPolicyUrl}</code> returns HTTP 200 but only a 114-byte JavaScript redirect to
                <code>/lander</code>. An HTTP 200 is not sufficient proof of a privacy policy page. Play requires a
                real, publicly accessible privacy policy on the production domain.
              </p>
              <div className="mt-2 font-mono text-[0.68rem] faint">
                {play.privacyProbe ? (
                  <>
                    checked {formatDateTime(play.privacyProbe.checkedAt)} · final URL{' '}
                    {play.privacyProbe.finalUrl ?? '—'} · body markers found:{' '}
                    {play.privacyProbe.bodyMarkers.join(', ') || 'none'}
                  </>
                ) : (
                  'not probed yet'
                )}
              </div>
            </div>
          </span>
        </Callout>

        <div className="grid gap-4 xl:grid-cols-[1.15fr_1fr]">
          <SectionCard title="Policy URLs probed live" description="Each URL is fetched and its body inspected, not only its status code." padded={false}>
            <div className="table-wrap border-0">
              <table className="table">
                <thead>
                  <tr>
                    <th>URL</th>
                    <th>Result</th>
                    <th>HTTP</th>
                    <th>Bytes</th>
                    <th>Parked</th>
                    <th>Final URL</th>
                  </tr>
                </thead>
                <tbody>
                  {([play.privacyProbe, ...play.accountDeletionCandidates].filter(
                    (p): p is NonNullable<typeof p> => p !== null,
                  )).map((probe, index) => {
                    const key = probe.url === play.privacyPolicyUrl ? 'privacy' : `deletion-${index}`;
                    return (
                      <tr key={`${key}-${index}`}>
                        <td>
                          <div className="strong break-all">{probe.url}</div>
                          <div className="mt-0.5 text-[0.66rem] faint">
                            {probe.url === play.privacyPolicyUrl ? 'privacy policy' : 'account-deletion candidate'}
                          </div>
                        </td>
                        <td><Verdict ok={probe.ok} /></td>
                        <td className="font-mono">{probe.statusCode ?? '—'}</td>
                        <td className="font-mono">{probe.bytes ?? '—'} B</td>
                        <td>
                          <span className={`status-badge ${probe.parked ? 'status-fail' : 'status-neutral'}`}>
                            {probe.parked ? 'yes' : 'no'}
                          </span>
                        </td>
                        <td className="max-w-[180px] truncate font-mono text-[0.66rem]">{probe.finalUrl ?? '—'}</td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
            {play.accountDeletionCandidates.length > 0 ? (
              <div className="border-t border-[var(--border)] pt-4 text-[0.72rem] leading-relaxed muted">
                <div className="font-semibold mb-1">Account-deletion candidates</div>
                <p>
                  The control center probes <code>{play.accountDeletionUrl}</code> and several path candidates
                  (delete-account, account-deletion, support). None returned a usable page in this environment.
                </p>
              </div>
            ) : null}
          </SectionCard>

          <SectionCard title="Listing assets found in the repository" description="Screenshots, feature graphic and icon.">
            <div className="grid gap-2 sm:grid-cols-2 xl:grid-cols-4">
              {[
                {
                  label: 'Screenshots',
                  value: play.storeAssets.screenshots.toString(),
                  detail: `${play.storeAssets.screenshotFiles.length || 0} required for a Play listing draft`,
                  tone: play.storeAssets.screenshots >= 2 ? 'success' : 'warning',
                },
                {
                  label: 'Feature graphic',
                  value: play.storeAssets.featureGraphic ? 'present' : 'missing',
                  detail: play.storeAssets.featureGraphic ? 'play-feature-graphic-1024x500.png' : 'docs/store-assets/',
                  tone: play.storeAssets.featureGraphic ? 'success' : 'warning',
                },
                {
                  label: 'Icon',
                  value: play.storeAssets.icon ? 'present' : 'missing',
                  detail: play.storeAssets.icon ? 'play-icon-512.png' : 'docs/store-assets/',
                  tone: play.storeAssets.icon ? 'success' : 'warning',
                },
                {
                  label: 'Firebase configured',
                  value: play.firebaseConfigured ? 'yes' : 'no',
                  detail: 'google-services.json + real firebase_options.dart',
                  tone: play.firebaseConfigured ? 'success' : 'danger',
                },
              ].map((asset) => (
                <div key={asset.label} className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
                  <div className="eyebrow mb-1">{asset.label}</div>
                  <div className="mt-1 flex items-end gap-2">
                    <span className={`status-badge status-${asset.tone === 'success' ? 'pass' : asset.tone === 'warning' ? 'warning' : 'danger'}`}>
                      {asset.value}
                    </span>
                    <span className="text-[0.66rem] faint">{asset.detail}</span>
                  </div>
                </div>
              ))}
            </div>
            <div className="border-t border-[var(--border)] pt-3 text-[0.72rem] leading-relaxed muted">
              Assets found in <code>docs/screenshots/</code>:{' '}
              {play.storeAssets.screenshotFiles.join(', ') || 'none'}
            </div>
          </SectionCard>
        </div>

        <div className="space-y-4">
          <SectionCard title="Manual verification" description="Owner records the Play Console declarations outside the control center.">
            <p className="text-[0.78rem] leading-relaxed muted">
              Neither the privacy policy nor the account-deletion URL can be marked PASS from automated evidence
              alone: they require a real page on the production domain and a completed deletion flow.
            </p>
            {privacyCheck && <ManualVerificationForm check={privacyCheck} />}
            {deletionCheck && <ManualVerificationForm check={deletionCheck} />}
            <p className="mt-3 text-[0.74rem] leading-relaxed muted">
              Play Console declarations (Data safety, content rating, ads, account deletion) must be submitted by
              the release owner and recorded here with evidence.
            </p>
          </SectionCard>

          <SectionCard title="Declarations checklist (owner action)" description="Confirm each item in Play Console.">
            <ul className="space-y-2">
              {[
                ['Privacy policy URL', 'Set the URL in Play Console and confirm it returns the real policy.'],
                ['Account deletion', 'Publish a public deletion request page reachable without the app.'],
                ['Content rating', 'Complete the rating questionnaire in Play Console.'],
                ['Data safety', 'Declare data collection and sharing matching the privacy policy.'],
                ['Ads declaration', 'Declare advertising ID usage if applicable.'],
                ['Target API 36', 'Confirm targetSdkVersion is 36 in this release build.'],
              ].map(([item, detail]) => (
                <li key={item} className="flex items-start gap-2.5 rounded-xl border border-[var(--border)] bg-[var(--surface)] p-2.5">
                  <span className="mt-0.5 size-1.5 shrink-0 rounded-full bg-[var(--muted)]" />
                  <div>
                    <div className="text-[0.78rem] font-semibold">{item}</div>
                    <div className="text-[0.73rem] leading-relaxed muted">{detail}</div>
                  </div>
                </li>
              ))}
            </ul>
            <p className="mt-2 rounded-xl border border-[var(--warning)] bg-[var(--warning-soft)] p-3 text-[0.72rem] leading-relaxed text-warning">
              <AlertTriangle size={13} className="mt-0.5 shrink-0" />
              Publishing before the privacy policy and deletion URL are real pages risks Play rejection or listing
              suspension. Record a screenshot of each submitted declaration as evidence.
            </p>
          </SectionCard>

          <div className="flex flex-wrap gap-2">
            <Link href="/readiness" className="btn btn-sm">
              Review readiness checks
            </Link>
            <a href={play.privacyPolicyUrl} target="_blank" rel="noreferrer noopener" className="btn btn-sm">
              <ExternalLink size={12} /> Open policy URL
            </a>
          </div>
        </div>
      </div>
    </>
  );
}
