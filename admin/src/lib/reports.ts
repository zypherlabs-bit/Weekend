import 'server-only';
import { promises as fs } from 'node:fs';
import { randomUUID } from 'node:crypto';
import path from 'node:path';
import { createTwoFilesPatch } from 'diff';
import { dataPath, ensureDataDir, readJsonFile, writeJsonFile } from './data/store';
import type {
  AuditEntry,
  CheckStatus,
  EvidenceSnapshot,
  Issue,
  ReadinessResult,
  Role,
} from '@/lib/types';

export type ReportType =
  | 'release-readiness'
  | 'security'
  | 'backend'
  | 'play-compliance'
  | 'performance'
  | 'full-audit';

export interface ReportRecord {
  id: string;
  type: ReportType;
  title: string;
  createdAt: string;
  createdBy: string;
  role: Role;
  decision: 'GO' | 'NO-GO';
  evidenceGeneratedAt: string | null;
  checkCounts: Record<CheckStatus, number>;
  markdown: string;
  fileName: string;
}

export interface ReportMeta extends Omit<ReportRecord, 'markdown'> {}

export const REPORT_TYPES: { id: ReportType; label: string; description: string }[] = [
  {
    id: 'release-readiness',
    label: 'Release readiness',
    description: 'Decision, all 26 checks, blockers and evidence coverage.',
  },
  {
    id: 'security',
    label: 'Security centre',
    description: 'Secret scan, dependencies, manifest, RLS and auth posture.',
  },
  {
    id: 'backend',
    label: 'Backend health',
    description: 'Live probes, migration status and configuration gaps.',
  },
  {
    id: 'play-compliance',
    label: 'Google Play compliance',
    description: 'Policy URLs, assets, declarations and target API.',
  },
  {
    id: 'performance',
    label: 'Performance',
    description: 'Artifact sizes, delivery estimates and telemetry gaps.',
  },
  {
    id: 'full-audit',
    label: 'Full release audit',
    description: 'Everything above plus issues, recommendations and audit trail.',
  },
];

const REPORT_DIR = () => dataPath('reports');

function fileSafe(value: string) {
  return value.replace(/[^a-z0-9-]+/gi, '-').toLowerCase();
}

export async function listReports(): Promise<ReportMeta[]> {
  const index = await readJsonFile<ReportMeta[]>(dataPath('reports', 'index.json'), []);
  return index.sort((a, b) => b.createdAt.localeCompare(a.createdAt));
}

export async function getReport(id: string): Promise<ReportRecord | null> {
  if (!/^RPT-[A-Z0-9-]+$/i.test(id)) return null;
  return readJsonFile<ReportRecord | null>(dataPath('reports', `${id}.json`), null);
}

function table(headers: string[], rows: string[][]): string {
  return [
    `| ${headers.join(' | ')} |`,
    `| ${headers.map(() => '---').join(' | ')} |`,
    ...rows.map(
      (row) =>
        `| ${row
          .map((cell) => String(cell).replace(/[\r\n]+/g, ' ').replaceAll('|', '\\|'))
          .join(' | ')} |`,
    ),
  ].join('\n');
}

function checkSection(check: ReadinessResult['checks'][number]): string {
  return [
    `### ${check.number}. ${check.title} — ${check.status}`,
    '',
    check.description,
    '',
    `**Assessment:** ${check.summary}`,
    check.failureDetails ? `**Failure detail:** ${check.failureDetails}` : '',
    check.remediation ? `**Remediation:** ${check.remediation}` : '',
    check.manualRecord
      ? `**Manual verification:** ${check.manualRecord.verifiedBy} at ${check.manualRecord.verifiedAt} — ${check.manualRecord.notes}`
      : '',
    '',
    '**Evidence**',
    ...check.evidence.map(
      (ref) =>
        `- ${ref.label} — \`${ref.source}\`${ref.href ? ` (${ref.href})` : ''}${
          ref.excerpt ? `\n  > ${ref.excerpt.replaceAll('\n', ' ')}` : ''
        }`,
    ),
    '',
  ]
    .filter(Boolean)
    .join('\n');
}

function commonHeader(record: {
  title: string;
  createdAt: string;
  createdBy: string;
  role: Role;
}, snapshot: EvidenceSnapshot | null, readiness: ReadinessResult): string {
  return [
    `# ${record.title}`,
    '',
    `Generated **${record.createdAt.replace('T', ' ').slice(0, 19)} UTC** by **${record.createdBy}** (${record.role}).`,
    '',
    `Evidence snapshot: **${snapshot?.generatedAt ?? 'missing'}** · collector ${snapshot?.collectorVersion ?? '—'} · commit ${snapshot?.repo.head.shortSha ?? '—'} · version ${snapshot?.repo.version.name ?? '?'}+${snapshot?.repo.version.code ?? '?'}`,
    '',
    `## Release decision: ${readiness.decision}`,
    '',
    readiness.decisionLabel,
    '',
    readiness.decisionReason,
    '',
    `Coverage: **${readiness.evidenceCoverage.percent}%** (${readiness.evidenceCoverage.passed}/${readiness.evidenceCoverage.total}). ${readiness.evidenceCoverage.formula}`,
    '',
    '> This report is generated from recorded evidence. It does not execute tests, and it never upgrades a failed or unverified check because of a percentage.',
    '',
  ].join('\n');
}

function section(title: string, body: string): string {
  return `## ${title}\n\n${body.trim()}\n`;
}

export function renderReport(
  type: ReportType,
  snapshot: EvidenceSnapshot | null,
  readiness: ReadinessResult,
  issues: Issue[],
  audit: AuditEntry[],
): string {
  const title =
    REPORT_TYPES.find((entry) => entry.id === type)?.label ?? 'Release audit';
  const createdAt = new Date().toISOString();
  const header = commonHeader(
    { title: `${title} report`, createdAt, createdBy: 'report renderer', role: 'owner' },
    snapshot,
    readiness,
  );

  const checksTable = table(
    ['#', 'Check', 'Category', 'Status', 'Owner action'],
    readiness.checks.map((check) => [
      String(check.number),
      check.title,
      check.category,
      check.status,
      check.ownerAction ? 'Yes' : 'No',
    ]),
  );

  const blockers = readiness.criticalBlockers
    .map((check) => `- **${check.status}** #${check.number} ${check.title} — ${check.summary}`)
    .join('\n');

  const allChecks = readiness.checks.map(checkSection).join('\n');

  const security = snapshot?.security;
  const securityBody = security
    ? [
        `- Secret scan: **${security.secretScan.status}** — ${security.secretScan.note ?? ''}`,
        `- Dependency scan: **${security.dependencyScan.status}** — ${security.dependencyScan.note ?? ''}`,
        `- Manifest: **${security.manifest.status}** — ${security.manifest.findings.join('; ') || 'no findings'}`,
        '',
        security.secretScan.findings.length
          ? table(
              ['Severity', 'Rule', 'Path', 'Line', 'Detail'],
              security.secretScan.findings.map((finding) => [
                finding.severity,
                finding.rule,
                finding.path,
                String(finding.line),
                finding.detail,
              ]),
            )
          : 'No text secret findings were reported.',
        '',
        security.dependencyScan.vulnerabilities.length
          ? table(
              ['Advisory', 'Package', 'Severity', 'Summary'],
              security.dependencyScan.vulnerabilities.map((vulnerability) => [
                vulnerability.id,
                `${vulnerability.package}@${vulnerability.version}`,
                vulnerability.severity,
                vulnerability.summary,
              ]),
            )
          : 'No OSV vulnerabilities were returned for the locked packages.',
      ].join('\n')
    : 'No security evidence was collected.';

  const backendBody = snapshot?.backend
    ? [
        `- Host: \`${snapshot.backend.host ?? 'not configured'}\``,
        `- Monitoring configured: **${snapshot.backend.configured ? 'yes' : 'no'}**`,
        `- Migrations in repo: **${snapshot.backend.migrations.count}**, latest \`${snapshot.backend.migrations.latest ?? '—'}\``,
        `- Reported pending: ${snapshot.backend.migrations.pendingReported.join(', ') || 'none'}`,
        `- Applied verified: **${snapshot.backend.migrations.appliedVerified ? 'yes' : 'no'}**`,
        '',
        snapshot.backend.probes.length
          ? table(
              ['Probe', 'Status', 'HTTP', 'Latency', 'Detail'],
              snapshot.backend.probes.map((probe) => [
                probe.name,
                probe.status,
                String(probe.httpStatus ?? '—'),
                `${probe.latencyMs ?? '—'} ms`,
                probe.detail,
              ]),
            )
          : 'No live probe was executed.',
        '',
        `> ${snapshot.backend.note}`,
      ].join('\n')
    : 'No backend evidence was collected.';

  const play = snapshot?.play;
  const playBody = play
    ? [
        `- Privacy policy: \`${play.privacyPolicyUrl}\` — HTTP ${play.privacyProbe?.statusCode ?? '—'}, ${play.privacyProbe?.bytes ?? '—'} bytes, parked=${play.privacyProbe?.parked ?? '—'}`,
        `- Account deletion: \`${play.accountDeletionUrl}\` — HTTP ${play.accountDeletionProbe?.statusCode ?? '—'}, ${play.accountDeletionProbe?.bytes ?? '—'} bytes, parked=${play.accountDeletionProbe?.parked ?? '—'}`,
        `- Screenshots in repo: **${play.storeAssets.screenshots}**`,
        `- Feature graphic: **${play.storeAssets.featureGraphic ? 'present' : 'missing'}**, icon: **${play.storeAssets.icon ? 'present' : 'missing'}**`,
        `- Firebase configured: **${play.firebaseConfigured ? 'yes' : 'no'}** (google-services.json ${play.googleServicesFile ? 'present' : 'missing'})`,
        '',
        '> Play Console declarations (Data safety, content rating, ads, account deletion) cannot be read from the repository and remain BLOCKED until an owner records them.',
      ].join('\n')
    : 'No Play compliance evidence was collected.';

  const performance = snapshot?.performance;
  const performanceBody = performance
    ? [
        table(
          ['Release', 'Published', 'APK', 'AAB', 'Commit'],
          performance.releases.map((release) => [
            release.tag,
            release.publishedAt?.slice(0, 10) ?? '—',
            release.apkBytes ? `${(release.apkBytes / 1_000_000).toFixed(1)} MB` : '—',
            release.aabBytes ? `${(release.aabBytes / 1_000_000).toFixed(1)} MB` : '—',
            release.commit?.slice(0, 8) ?? '—',
          ]),
        ),
        '',
        `- Play per-device estimate: ${
          performance.playDownloadEstimate.bytes
            ? `${(performance.playDownloadEstimate.bytes / 1_000_000).toFixed(1)} MB`
            : 'not recorded'
        }`,
        `- Runtime telemetry: startup ${performance.telemetry.startupMs ?? 'not measured'}, crash ${performance.telemetry.crashRate ?? 'not measured'}, ANR ${performance.telemetry.anrRate ?? 'not measured'}.`,
        '',
        `> ${performance.note}`,
      ].join('\n')
    : 'No performance evidence was collected.';

  const issuesBody = issues.length
    ? table(
        ['ID', 'Priority', 'Severity', 'Status', 'Title', 'Owner'],
        issues.map((issue) => [
          issue.id,
          issue.priority,
          issue.severity,
          issue.status,
          issue.title,
          issue.assignedTo,
        ]),
      )
    : 'No issues have been recorded yet. Derived findings appear on the Issues & Remediation page.';

  const auditBody = audit.length
    ? table(
        ['Timestamp', 'Actor', 'Role', 'Action', 'Outcome'],
        audit.slice(0, 40).map((entry) => [
          entry.timestamp,
          entry.actor,
          entry.role,
          entry.action,
          entry.outcome,
        ]),
      )
    : 'No audit entries have been recorded yet.';

  const readinessBody = [checksTable, '', '### Blocking checks', blockers || 'None.', '', allChecks].join('\n');

  const parts: string[] = [header];
  if (type === 'release-readiness' || type === 'full-audit') {
    parts.push(section('26 required checks', readinessBody));
  }
  if (type === 'security' || type === 'full-audit') {
    parts.push(section('Security centre', securityBody));
  }
  if (type === 'backend' || type === 'full-audit') {
    parts.push(section('Backend health', backendBody));
  }
  if (type === 'play-compliance' || type === 'full-audit') {
    parts.push(section('Google Play compliance', playBody));
  }
  if (type === 'performance' || type === 'full-audit') {
    parts.push(section('Performance', performanceBody));
  }
  if (type === 'full-audit') {
    parts.push(section('Issues and remediation', issuesBody));
    parts.push(section('Audit trail (latest 40 events)', auditBody));
    parts.push(
      section(
        'Evidence warnings',
        snapshot?.warnings.length ? snapshot.warnings.map((warning) => `- ${warning}`).join('\n') : 'None recorded.',
      ),
    );
  }
  parts.push(
    section(
      'Method and limitations',
      [
        '- Evidence is collected by `admin/scripts/collect-evidence.mjs` from the repository, the published GitHub release artifact, live HTTP probes, OSV and the GitHub API.',
        '- Test results come from the recorded Flutter and Python runs; hidden Flutter reporter "loading" entries are excluded.',
        '- Anything that could not be verified is recorded as BLOCKED or NOT TESTED. No value is inferred.',
        '- This report is not a substitute for Google Play Console declarations, live RLS testing or physical device testing.',
      ].join('\n'),
    ),
  );
  return parts.join('\n\n');
}

export async function generateReport(input: {
  type: ReportType;
  snapshot: EvidenceSnapshot | null;
  readiness: ReadinessResult;
  issues: Issue[];
  audit: AuditEntry[];
  actor: { email: string; name: string; role: Role };
}): Promise<ReportRecord> {
  const createdAt = new Date().toISOString();
  const label = REPORT_TYPES.find((entry) => entry.id === input.type)?.label ?? 'Release audit';
  const title = `${label} — ${input.snapshot?.repo.version.name ?? 'Weekend'} (${createdAt.slice(0, 10)})`;
  const markdown = renderReport(
    input.type,
    input.snapshot,
    input.readiness,
    input.issues,
    input.audit,
  );
  const id = `RPT-${createdAt.slice(0, 10).replaceAll('-', '')}-${randomUUID().slice(0, 6).toUpperCase()}`;
  const fileName = `${fileSafe(title)}-${id}.md`;
  const record: ReportRecord = {
    id,
    type: input.type,
    title,
    createdAt,
    createdBy: input.actor.name,
    role: input.actor.role,
    decision: input.readiness.decision,
    evidenceGeneratedAt: input.snapshot?.generatedAt ?? null,
    checkCounts: input.readiness.counts,
    markdown,
    fileName,
  };
  await ensureDataDir('reports');
  await writeJsonFile(path.join(REPORT_DIR(), `${id}.json`), record);
  const index = await listReports();
  index.unshift({
    id: record.id,
    type: record.type,
    title: record.title,
    createdAt: record.createdAt,
    createdBy: record.createdBy,
    role: record.role,
    decision: record.decision,
    evidenceGeneratedAt: record.evidenceGeneratedAt,
    checkCounts: record.checkCounts,
    fileName: record.fileName,
  });
  await writeJsonFile(path.join(REPORT_DIR(), 'index.json'), index.slice(0, 200));
  await fs.writeFile(path.join(REPORT_DIR(), fileName), markdown, 'utf8').catch(() => undefined);
  return record;
}

export async function reportDiff(id: string): Promise<{ current: ReportRecord | null; diff: string }> {
  const report = await getReport(id);
  if (!report) return { current: null, diff: '' };
  const latestMarkdown = renderReport(
    report.type,
    null,
    {
      generatedAt: new Date().toISOString(),
      checks: [],
      requiredChecks: [],
      additionalChecks: [],
      categories: [],
      decision: 'NO-GO',
      decisionLabel: 'Comparison baseline unavailable',
      decisionReason: 'This static comparison is generated from the stored report only.',
      evidenceCoverage: { percent: 0, formula: '', passed: 0, total: 0 },
      counts: { PASS: 0, FAIL: 0, BLOCKED: 0, NOT_TESTED: 0, ACCEPTED_RISK: 0 },
      criticalBlockers: [],
      snapshotGeneratedAt: null,
      snapshotMissing: true,
    },
    [],
    [],
  );
  return {
    current: report,
    diff: createTwoFilesPatch('stored-report.md', 'baseline.md', report.markdown, latestMarkdown, '', ''),
  };
}

export function markdownToPlainText(markdown: string): string {
  return markdown
    .replace(/^#{1,6}\s+/gm, '')
    .replace(/\*\*(.+?)\*\*/g, '$1')
    .replace(/`([^`]+)`/g, '$1')
    .replace(/^>\s?/gm, '')
    .replace(/^\|\s?/gm, '')
    .replace(/\s?\|\s?/g, '  ')
    .replace(/^-{3,}\s*$/gm, '')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}
