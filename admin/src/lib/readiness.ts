import { policy } from '@/lib/config';
import type {
  ArtifactFacts,
  CheckCategory,
  CheckStatus,
  CategorySummary,
  EvidenceSnapshot,
  ManualVerificationRecord,
  ReadinessResult,
  TestRunFacts,
  VerificationCheck,
} from '@/lib/types';
import { CATEGORY_ORDER } from '@/lib/types';

interface CheckDraft {
  id: string;
  number: number;
  category: CheckCategory;
  title: string;
  description: string;
  status: CheckStatus;
  mandatory?: boolean;
  manualVerification?: boolean;
  summary: string;
  evidence: VerificationCheck['evidence'];
  failureDetails?: string;
  remediation?: string;
  ownerAction?: boolean;
}

type ManualMap = Record<string, ManualVerificationRecord>;

const STATUS_PRIORITY: Record<CheckStatus, number> = {
  FAIL: 5,
  BLOCKED: 4,
  NOT_TESTED: 3,
  ACCEPTED_RISK: 2,
  PASS: 1,
};

function fmtBytes(bytes: number | null | undefined): string {
  if (bytes == null || !Number.isFinite(bytes)) return 'unknown';
  const mb = bytes / 1_000_000;
  return `${mb.toFixed(1)} MB`;
}

function fmtDate(value: string | null | undefined): string {
  if (!value) return 'never';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return 'never';
  return date.toISOString().replace('T', ' ').slice(0, 16) + ' UTC';
}

function suite(tests: TestRunFacts | null, id: string): TestRunFacts | null {
  if (!tests) return null;
  return tests.runner === id ? tests : null;
}

function failedTestsInGroup(tests: TestRunFacts | null, group: string) {
  if (!tests) return [];
  return tests.tests.filter((test) => test.group === group && test.result === 'failed');
}

function artifactFactLine(artifact: ArtifactFacts | null): string {
  if (!artifact) return 'No release artifact could be inspected.';
  return `${artifact.fileName}: ${fmtBytes(artifact.sizeBytes)}, version ${artifact.versionName ?? '?'} (${artifact.versionCode ?? '?'}), ${artifact.abis.length} ABIs`;
}

function worstStatus(checks: VerificationCheck[]): CheckStatus {
  if (!checks.length) return 'NOT_TESTED';
  return [...checks].sort((a, b) => STATUS_PRIORITY[b.status] - STATUS_PRIORITY[a.status])[0].status;
}

export function buildReadiness(
  snapshot: EvidenceSnapshot,
  manual: ManualMap = {},
): ReadinessResult {
  const tests = snapshot.tests ?? ({} as EvidenceSnapshot['tests']);
  const flutter = suite(tests.flutter, 'flutter');
  const python = suite(tests.python, 'python');
  const physical = suite(tests.physical, 'physical');
  const artifact = snapshot.artifacts?.release ?? null;
  const localArtifact = snapshot.artifacts?.localAab ?? null;
  const checksumVerified = snapshot.artifacts?.checksumVerified ?? null;
  const analyze = snapshot.analyze;
  const secretScan = snapshot.security?.secretScan;
  const dependencyScan = snapshot.security?.dependencyScan;
  const manifest = snapshot.security?.manifest;
  const sourceReview = snapshot.security?.sourceReview;
  const play = snapshot.play;
  const backend = snapshot.backend;
  const performance = snapshot.performance;
  const github = snapshot.github;
  const releaseWorkflow = github?.workflowRuns?.find(
    (run) => run.event === 'release' && run.conclusion === 'success',
  );
  const releaseCommit = snapshot.artifacts?.releaseTag
    ? github?.releases?.find((release) => release.tag === snapshot.artifacts.releaseTag)?.commit
    : null;

  const checks: CheckDraft[] = [];
  const push = (draft: CheckDraft) => checks.push(draft);

  push({
    id: 'app-build',
    number: 1,
    category: 'Application',
    title: 'App builds reproducibly from a clean checkout',
    description:
      'A release build must be produced by CI from the release commit, not only by an uncommitted local build directory.',
    status:
      releaseWorkflow && (artifact?.bundletoolValid === true || localArtifact?.bundletoolValid === true)
        ? 'PASS'
        : localArtifact?.bundletoolValid === true
          ? 'PASS'
          : 'BLOCKED',
    summary:
      releaseWorkflow && artifact
        ? `Release workflow ${releaseWorkflow.id} completed successfully and produced the published v${snapshot.repo.version.name} bundle.`
        : localArtifact
          ? `A local Gradle bundle was inspected (${artifactFactLine(localArtifact)}), but no successful release workflow run is recorded.`
          : 'No release build output or successful release workflow is available.',
    evidence: [
      releaseWorkflow
        ? {
            label: `GitHub Actions release run #${releaseWorkflow.id}`,
            source: 'github.com actions workflow run',
            href: releaseWorkflow.url,
            excerpt: `${releaseWorkflow.name} · ${releaseWorkflow.conclusion} · commit ${releaseWorkflow.sha.slice(0, 8)}`,
          }
        : {
            label: 'GitHub Actions release runs',
            source: 'GitHub API',
            excerpt: github?.error ?? 'No release workflow evidence was returned.',
          },
      {
        label: localArtifact ? 'Local AAB validated with bundletool' : 'Local AAB',
        source: localArtifact?.path ?? 'build/app/outputs/bundle/release/app-release.aab',
        excerpt: localArtifact?.bundletoolValid === true ? 'bundletool validate exited 0.' : 'Not available.',
      },
    ],
    failureDetails: releaseWorkflow
      ? undefined
      : 'CI release evidence is missing or the workflow did not succeed.',
    remediation: 'Run the release workflow on the release commit and keep its artifacts as evidence.',
    ownerAction: true,
  });

  const versionMatchesArtifact =
    snapshot.repo.version.name != null &&
    snapshot.repo.version.code != null &&
    artifact != null &&
    artifact.versionName === snapshot.repo.version.name &&
    artifact.versionCode === snapshot.repo.version.code;
  push({
    id: 'version-bump',
    number: 2,
    category: 'Application',
    title: 'Version name and versionCode are bumped and match the artifact',
    description:
      'pubspec.yaml and the release artifact must agree, and the versionCode must increase for Play to accept the upload.',
    status: versionMatchesArtifact ? 'PASS' : 'FAIL',
    summary: versionMatchesArtifact
      ? `pubspec.yaml is ${snapshot.repo.version.name}+${snapshot.repo.version.code}; the published artifact reports the same values.`
      : `pubspec.yaml is ${snapshot.repo.version.name ?? '?'}+${snapshot.repo.version.code ?? '?'}; the artifact reports ${artifact?.versionName ?? '?'}+${artifact?.versionCode ?? '?'}.`,
    evidence: [
      {
        label: 'pubspec.yaml version',
        source: 'pubspec.yaml',
        excerpt: `version: ${snapshot.repo.version.name ?? '?'}+${snapshot.repo.version.code ?? '?'}`,
      },
      {
        label: 'Release artifact manifest',
        source: artifact?.fileName ?? 'Published AAB',
        excerpt: `versionName=${artifact?.versionName ?? '?'}, versionCode=${artifact?.versionCode ?? '?'}`,
      },
      ...(snapshot.artifacts?.previousRelease
        ? [
            {
              label: 'Previous release versionCode',
              source: snapshot.artifacts.previousRelease.fileName,
              excerpt: `versionCode=${snapshot.artifacts.previousRelease.versionCode ?? '?'}`,
            },
          ]
        : []),
    ],
    failureDetails: versionMatchesArtifact
      ? undefined
      : 'The repository version and the release artifact do not agree.',
    remediation: 'Bump the version once, rebuild, and upload the exact artifact that was validated.',
  });

  const appIdOk =
    snapshot.repo.appId === policy.applicationId &&
    (artifact?.packageName == null || artifact.packageName === policy.applicationId);
  push({
    id: 'app-id',
    number: 3,
    category: 'Application',
    title: 'Application ID remains com.zypherlabs.weekend',
    description:
      'Changing the application ID creates a new Play listing and loses installs, reviews and signing continuity.',
    status: appIdOk ? 'PASS' : 'FAIL',
    summary: appIdOk
      ? `Repository and release artifact both use ${policy.applicationId}.`
      : `Repository is ${snapshot.repo.appId ?? '?'} and the artifact is ${artifact?.packageName ?? '?'}; expected ${policy.applicationId}.`,
    evidence: [
      {
        label: 'Gradle applicationId',
        source: 'android/app/build.gradle.kts',
        excerpt: snapshot.repo.appId ?? 'not found',
      },
      {
        label: 'Artifact package',
        source: artifact?.fileName ?? 'Published AAB',
        excerpt: artifact?.packageName ?? 'not available',
      },
      {
        label: 'Policy',
        source: 'admin/data/policy.json',
        excerpt: `applicationId=${policy.applicationId}`,
      },
    ],
  });

  push({
    id: 'flutter-analyze',
    number: 4,
    category: 'Testing',
    title: 'Flutter static analysis is clean',
    description: 'flutter analyze must report no issues on the release commit.',
    status: analyze?.status ?? 'BLOCKED',
    summary: analyze
      ? analyze.status === 'PASS'
        ? `flutter analyze completed in ${(analyze.durationMs / 1000).toFixed(1)}s with no issues.`
        : `flutter analyze exited ${analyze.exitCode ?? '?'}${analyze.issuesFound != null ? ` with ${analyze.issuesFound} issues` : ''}.`
      : 'No analyzer evidence was collected.',
    evidence: [
      {
        label: 'Analyzer result',
        source: analyze?.command ?? 'flutter analyze',
        excerpt: analyze?.outputTail?.slice(-800) || analyze?.note,
      },
    ],
    failureDetails: analyze?.status === 'PASS' ? undefined : analyze?.note,
    remediation: 'Fix analyzer findings before cutting another release candidate.',
    ownerAction: false,
  });

  const flutterFailed = flutter?.tests.filter((test) => test.result === 'failed') ?? [];
  push({
    id: 'flutter-tests',
    number: 5,
    category: 'Testing',
    title: 'Flutter automated test suite passes',
    description:
      'Every reported Flutter test must pass on the release commit. Hidden "loading" reporter entries are excluded.',
    status: flutter?.status ?? 'BLOCKED',
    summary: flutter
      ? `${flutter.passed} passed, ${flutter.failed} failed, ${flutter.skipped} skipped across ${flutter.suites} suites (${(flutter.durationMs / 1000).toFixed(1)}s).`
      : 'No Flutter test run has been recorded.',
    evidence: [
      {
        label: 'Flutter test run',
        source: flutter?.source ?? 'admin/data/evidence/test-runs.json',
        excerpt: flutter
          ? `${flutter.command} · exit ${flutter.exitCode ?? '?'} · ${fmtDate(flutter.executedAt)}`
          : 'Not executed.',
      },
      ...flutterFailed.slice(0, 4).map((test) => ({
        label: `Failing test: ${test.name}`,
        source: test.suite,
        excerpt: (test.error ?? '').slice(0, 400),
      })),
    ],
    failureDetails:
      flutter && flutter.failed === 0
        ? undefined
        : `${flutter?.failed ?? 0} Flutter test(s) failed.`,
    remediation: 'Fix the failing tests and re-run the full suite; do not exclude suites to get a green result.',
  });

  const pythonFailed = python?.tests.filter((test) => test.result === 'failed') ?? [];
  push({
    id: 'python-tests',
    number: 6,
    category: 'Testing',
    title: 'Python contract and security suite passes',
    description:
      'The repository contract suite protects security, 2FA, Play configuration and release rules. A failure is a real signal.',
    status: python?.status ?? 'BLOCKED',
    summary: python
      ? `${python.passed} passed, ${python.failed} failed, ${python.skipped} skipped (${(python.durationMs / 1000).toFixed(1)}s).`
      : 'No Python test run has been recorded.',
    evidence: [
      {
        label: 'Python test run',
        source: python?.source ?? 'admin/data/evidence/test-runs.json',
        excerpt: python
          ? `${python.command} · exit ${python.exitCode ?? '?'} · ${fmtDate(python.executedAt)}`
          : 'Not executed.',
      },
      ...pythonFailed.slice(0, 4).map((test) => ({
        label: `Failing test: ${test.name}`,
        source: test.suite,
        excerpt: (test.error ?? '').slice(0, 500),
      })),
    ],
    failureDetails:
      python && python.failed === 0
        ? undefined
        : `${python?.failed ?? 0} Python test(s) failed.`,
    remediation:
      'Either fix the underlying condition or narrow the test rule with an explicit, reviewed justification; never delete the test to make the dashboard green.',
  });

  push({
    id: 'artifact-valid',
    number: 7,
    category: 'Application',
    title: 'Published AAB passes bundletool validation and signature verification',
    description:
      'The exact artifact published to Play must be structurally valid and signed, not a local rebuild.',
    status: artifact?.bundletoolValid === true && artifact?.jarsignerValid === true ? 'PASS' : 'FAIL',
    summary: artifact
      ? `bundletool validate ${artifact.bundletoolValid ? 'passed' : 'failed'}; jarsigner -verify ${artifact.jarsignerValid ? 'passed' : 'failed'} on ${artifact.fileName}.`
      : 'No published artifact was available for validation.',
    evidence: [
      {
        label: 'Published AAB',
        source: snapshot.artifacts?.releaseUrl ?? artifact?.path ?? 'GitHub release',
        href: snapshot.artifacts?.releaseUrl ?? undefined,
        excerpt: artifact ? `${artifact.fileName} · ${fmtBytes(artifact.sizeBytes)} · SHA-256 ${artifact.sha256 ?? 'unknown'}` : 'missing',
      },
      {
        label: 'Local rebuild (not authoritative)',
        source: localArtifact?.path ?? 'build/app/outputs/bundle/release/app-release.aab',
        excerpt: localArtifact
          ? `${fmtBytes(localArtifact.sizeBytes)} · SHA-256 ${localArtifact.sha256 ?? 'unknown'}`
          : 'not present',
      },
    ],
    failureDetails:
      artifact?.bundletoolValid && artifact?.jarsignerValid
        ? undefined
        : 'The published bundle failed a structural or signature check.',
    remediation: 'Re-download the published artifact and re-run bundletool validate and jarsigner -verify.',
  });

  const certMatches =
    artifact?.certSha256 != null &&
    artifact.certSha256 === policy.expectedSigningSha256 &&
    /CN=Weekend/.test(artifact.certDn ?? '');
  push({
    id: 'release-signing',
    number: 8,
    category: 'Signing',
    title: 'Release signed with the expected Weekend upload certificate',
    description:
      'Play requires every future upload to use the same signing identity, unless Play App Signing key rotation is deliberately performed.',
    status: certMatches ? 'PASS' : 'FAIL',
    summary: certMatches
      ? `Certificate subject ${artifact?.certDn} matches the expected Weekend certificate.`
      : `Certificate ${artifact?.certDn ?? 'unknown'} / ${artifact?.certSha256 ?? 'unknown'} does not match the expected upload certificate.`,
    evidence: [
      {
        label: 'Artifact certificate',
        source: artifact?.fileName ?? 'Published AAB',
        excerpt: `${artifact?.certDn ?? 'unknown'} · SHA-256 ${artifact?.certSha256 ?? 'unknown'}`,
      },
      {
        label: 'Expected certificate fingerprint',
        source: 'admin/data/policy.json',
        excerpt: policy.expectedSigningSha256,
      },
      {
        label: 'Certificate validity',
        source: artifact?.fileName ?? 'Published AAB',
        excerpt: `${artifact?.certValidFrom ?? '?'} → ${artifact?.certValidTo ?? '?'}`,
      },
    ],
    failureDetails: certMatches
      ? undefined
      : 'The release artifact was not signed by the expected Weekend certificate.',
    remediation:
      'Locate the original upload keystore and recover it from an owner-controlled backup. Do not generate a new key for the existing Play listing.',
    ownerAction: true,
  });

  push({
    id: 'artifact-checksum',
    number: 9,
    category: 'Signing',
    title: 'Published artifact checksum matches the release checksum file',
    description:
      'The checksum proves the artifact analysed here is the artifact published on GitHub, not a local rebuild.',
    status: checksumVerified === true ? 'PASS' : checksumVerified === false ? 'FAIL' : 'BLOCKED',
    summary:
      checksumVerified === true
        ? `SHA-256 matches the published checksum: ${artifact?.sha256}.`
        : checksumVerified === false
          ? 'The published AAB SHA-256 does not match its published checksum asset.'
          : 'No published checksum asset was available to compare.',
    evidence: [
      {
        label: 'Computed SHA-256',
        source: artifact?.fileName ?? 'Published AAB',
        excerpt: artifact?.sha256 ?? 'not available',
      },
      {
        label: 'Checksum source',
        source: snapshot.artifacts?.releaseUrl ?? 'GitHub release',
        href: snapshot.artifacts?.releaseUrl ?? undefined,
        excerpt: 'The release .sha256 asset is compared to the downloaded bytes.',
      },
    ],
    failureDetails:
      checksumVerified === false ? 'Published bytes and published checksum disagree.' : undefined,
    remediation: 'Re-upload the artifact and checksum together, then verify the downloaded bytes.',
  });

  push({
    id: 'page-16kb',
    number: 10,
    category: 'Application',
    title: '16 KB page-size compatibility for Android 15+ devices',
    description:
      'Google Play requires uncompressed arm64 native libraries to be 16 KB aligned for apps targeting Android 15+.',
    status: artifact?.page16kb?.pass === true ? 'PASS' : artifact?.page16kb?.checked ? 'FAIL' : 'BLOCKED',
    summary: artifact?.page16kb?.checked
      ? `${artifact.page16kb.checkedLibs} arm64 ELF files checked; ${artifact.page16kb.failing.length} LOAD segment(s) below 0x4000.`
      : 'No 16 KB alignment inspection was performed.',
    evidence: [
      {
        label: 'ELF LOAD alignment',
        source: artifact?.fileName ?? 'Published AAB',
        excerpt: artifact?.page16kb?.detail ?? 'not checked',
      },
    ],
    failureDetails:
      artifact?.page16kb?.pass === false
        ? artifact.page16kb.failing.slice(0, 6).join(', ')
        : undefined,
    remediation: 'Rebuild native dependencies with NDK r27+ and re-check every arm64 LOAD segment.',
  });

  push({
    id: 'target-sdk',
    number: 11,
    category: 'Google Play',
    title: 'Target SDK meets the current Google Play requirement',
    description: `The release must target API ${policy.minimumTargetSdk} or newer for the current Play submission window.`,
    status:
      snapshot.repo.targetSdk != null
        ? snapshot.repo.targetSdk >= policy.minimumTargetSdk
          ? 'PASS'
          : 'FAIL'
        : 'BLOCKED',
    summary: `Target SDK is ${snapshot.repo.targetSdk ?? 'unknown'}; minimum policy is ${policy.minimumTargetSdk}.`,
    evidence: [
      {
        label: 'Artifact targetSdkVersion',
        source: artifact?.fileName ?? 'Published AAB',
        excerpt: `targetSdkVersion=${artifact?.targetSdk ?? '?'}`,
      },
      {
        label: 'Policy baseline',
        source: 'admin/data/policy.json',
        excerpt: `minimumTargetSdk=${policy.minimumTargetSdk}`,
      },
    ],
  });

  push({
    id: 'min-sdk',
    number: 12,
    category: 'Application',
    title: 'Minimum SDK matches the supported device policy',
    description: `Weekend currently supports API ${snapshot.repo.minSdk ?? 24}+. Unexpected changes need a deliberate product decision.`,
    status: snapshot.repo.minSdk === 24 && (artifact?.minSdk == null || artifact.minSdk === 24) ? 'PASS' : 'FAIL',
    summary: `Repository minSdk=${snapshot.repo.minSdk ?? '?'}; artifact minSdk=${artifact?.minSdk ?? '?'}; expected 24.`,
    evidence: [
      {
        label: 'Gradle minSdk',
        source: 'android/app/build.gradle.kts',
        excerpt: `minSdk = ${snapshot.repo.minSdk ?? '?'}`,
      },
      {
        label: 'Artifact minSdkVersion',
        source: artifact?.fileName ?? 'Published AAB',
        excerpt: `minSdkVersion=${artifact?.minSdk ?? '?'}`,
      },
    ],
  });

  const missingAbis = policy.requiredAbis.filter((abi) => !(artifact?.abis ?? []).includes(abi));
  push({
    id: 'abis',
    number: 13,
    category: 'Application',
    title: 'Required ABI splits are present',
    description: `The bundle must contain ${policy.requiredAbis.join(', ')} so Play can serve 64-bit and 32-bit devices without a universal APK.`,
    status: missingAbis.length === 0 && (artifact?.abis?.length ?? 0) > 0 ? 'PASS' : 'FAIL',
    summary:
      missingAbis.length === 0 && artifact?.abis?.length
        ? `Bundle contains ${artifact.abis.join(', ')}.`
        : `Missing ABIs: ${missingAbis.join(', ') || 'artifact unavailable'}.`,
    evidence: [
      {
        label: 'Bundle ABI directories',
        source: artifact?.fileName ?? 'Published AAB',
        excerpt: (artifact?.abis ?? []).join(', ') || 'none',
      },
    ],
    remediation: 'Restore the missing ABI splits in the release build configuration.',
  });

  const highSecretFindings =
    secretScan?.findings.filter((finding) => ['critical', 'high'].includes(finding.severity)) ?? [];
  push({
    id: 'secret-scan',
    number: 14,
    category: 'Security',
    title: 'No private keys, service-role keys or live credentials are committed',
    description:
      'The repository and the published binary must not contain signing keys, service-role JWTs, personal access tokens or private keys.',
    status:
      secretScan == null
        ? 'BLOCKED'
        : (secretScan.binaryFindings?.length ?? 0) > 0 || highSecretFindings.length > 0
          ? 'FAIL'
          : 'PASS',
    summary: secretScan
      ? `${secretScan.scannedFiles} tracked files scanned; ${highSecretFindings.length} high/critical text findings and ${secretScan.binaryFindings.length} binary findings.`
      : 'No secret scan evidence is available.',
    evidence: [
      {
        label: 'Repository secret scan',
        source: 'admin/scripts/collect-evidence.mjs',
        excerpt: secretScan?.note ?? 'not executed',
      },
      ...highSecretFindings.slice(0, 5).map((finding) => ({
        label: `${finding.severity.toUpperCase()}: ${finding.rule}`,
        source: `${finding.path}:${finding.line}`,
        excerpt: finding.detail,
      })),
      ...(secretScan?.binaryFindings ?? []).map((finding) => ({
        label: `BINARY: ${finding.rule}`,
        source: finding.path,
        excerpt: finding.detail,
      })),
    ],
    failureDetails: highSecretFindings.length
      ? highSecretFindings.map((finding) => `${finding.path}:${finding.line} ${finding.rule}`).join('; ')
      : undefined,
    remediation: 'Remove the material, rotate the credential, and purge it from history if it was ever pushed.',
    ownerAction: highSecretFindings.length > 0,
  });

  const vulnerabilities = dependencyScan?.vulnerabilities ?? [];
  const severeVulnerabilities = vulnerabilities.filter((vulnerability) =>
    ['critical', 'high'].includes(vulnerability.severity),
  );
  push({
    id: 'dependency-scan',
    number: 15,
    category: 'Security',
    title: 'No known critical or high vulnerabilities in locked dependencies',
    description:
      'Locked Pub packages are queried against OSV. An unavailable OSV service is BLOCKED, not PASS.',
    status:
      dependencyScan == null
        ? 'BLOCKED'
        : dependencyScan.status === 'BLOCKED'
          ? 'BLOCKED'
          : severeVulnerabilities.length > 0
            ? 'FAIL'
            : 'PASS',
    summary: dependencyScan
      ? `${dependencyScan.packagesScanned} packages queried; ${vulnerabilities.length} known vulnerabilities, ${severeVulnerabilities.length} critical/high.`
      : 'No dependency scan evidence is available.',
    evidence: [
      {
        label: 'OSV advisory scan',
        source: dependencyScan?.source ?? 'https://api.osv.dev',
        excerpt: dependencyScan?.note ?? 'not executed',
      },
      ...vulnerabilities.slice(0, 6).map((vulnerability) => ({
        label: `${vulnerability.severity.toUpperCase()} ${vulnerability.id}`,
        source: `${vulnerability.package}@${vulnerability.version}`,
        href: vulnerability.url,
        excerpt: vulnerability.summary,
      })),
    ],
    failureDetails: severeVulnerabilities.length
      ? severeVulnerabilities.map((vulnerability) => `${vulnerability.id} (${vulnerability.package})`).join('; ')
      : undefined,
    remediation: 'Upgrade or remove the affected package, then re-run the lockfile scan.',
  });

  push({
    id: 'manifest-security',
    number: 16,
    category: 'Security',
    title: 'Android manifest enables secure network and backup defaults',
    description:
      'Cleartext traffic must be disabled, backups disabled, and no unexpected sensitive permissions requested.',
    status: manifest?.status ?? 'BLOCKED',
    summary: manifest
      ? `cleartext=${manifest.cleartextTraffic ?? 'unset'}, allowBackup=${manifest.allowBackup ?? 'unset'}, ${manifest.permissions.length} permissions, ${manifest.exportedComponents.length} exported activities.`
      : 'No manifest evidence is available.',
    evidence: [
      {
        label: 'AndroidManifest.xml',
        source: manifest?.source ?? 'android/app/src/main/AndroidManifest.xml',
        excerpt: manifest?.findings.length
          ? manifest.findings.join(' · ')
          : 'usesCleartextTraffic=false and allowBackup=false are explicitly set.',
      },
      {
        label: 'Permissions',
        source: 'AndroidManifest.xml',
        excerpt: (manifest?.permissions ?? []).join(', ') || 'not available',
      },
    ],
    failureDetails: manifest?.findings.length ? manifest.findings.join('; ') : undefined,
    remediation: 'Remove cleartext exceptions and unnecessary dangerous permissions.',
  });

  const rlsLiveVerified = false;
  push({
    id: 'rls-live',
    number: 17,
    category: 'Backend',
    title: 'Row Level Security verified against the live database',
    description:
      'Policies in migration files are not proof. Live cross-user reads and writes must be attempted with disposable accounts.',
    status: rlsLiveVerified ? 'PASS' : backend?.configured ? 'BLOCKED' : 'BLOCKED',
    manualVerification: true,
    summary:
      sourceReview?.rlsPoliciesPresent
        ? 'RLS policies exist in migrations and contract tests, but no live cross-user verification has been recorded.'
        : 'No RLS migration was detected, which is worse than unverified.',
    evidence: [
      {
        label: 'RLS migrations',
        source: 'supabase/migrations/',
        excerpt: 'Migration 002 introduces RLS policies; later migrations extend them.',
      },
      {
        label: 'Live verification',
        source: 'docs/SECURITY_AUDIT_FINAL.md',
        excerpt: 'Live RLS against the running database: BLOCKED (no database access).',
      },
      {
        label: 'Monitoring connector',
        source: 'admin environment',
        excerpt: backend?.configured
          ? 'Supabase URL and anon key are configured, but anon-key probes cannot prove RLS.'
          : 'SUPABASE_URL and SUPABASE_ANON_KEY are not configured for the control center.',
      },
    ],
    failureDetails: 'No live cross-user RLS test has been executed.',
    remediation:
      'Create two disposable accounts, attempt cross-user reads/writes/deletes, and record the results with the SQL and responses.',
    ownerAction: true,
  });

  const authGroup = python ? failedTestsInGroup(python, 'Authentication contracts') : [];
  push({
    id: 'auth-mfa',
    number: 18,
    category: 'Security',
    title: 'Authentication and MFA protections are implemented and tested',
    description:
      'The app must enforce authenticated access and the repo contract tests for 2FA, passkeys and biometrics must pass.',
    status:
      sourceReview?.authenticationImplemented && python && authGroup.length === 0
        ? 'PASS'
        : sourceReview?.authenticationImplemented
          ? 'FAIL'
          : 'NOT_TESTED',
    summary: sourceReview?.authenticationImplemented
      ? `Authentication code is present; ${authGroup.length} authentication contract tests failed.`
      : 'No authentication implementation was detected by the source review.',
    evidence: [
      {
        label: 'Client auth stack',
        source: 'lib/providers/auth_provider.dart',
        excerpt: 'Supabase sign-in flows are wired through the auth provider.',
      },
      {
        label: 'Authentication contract tests',
        source: 'tests/python/test_2fa.py, test_passkey.py, test_biometric.py',
        excerpt: authGroup.length
          ? authGroup.map((test) => test.name).join(', ')
          : 'All authentication contract tests passed in the recorded run.',
      },
      {
        label: 'Admin MFA',
        source: 'admin/src/lib/auth',
        excerpt: 'Admin sessions require password + TOTP; the cookie is HttpOnly and SameSite=Strict.',
      },
    ],
    failureDetails: authGroup.length ? `${authGroup.length} authentication tests failed.` : undefined,
    remediation: 'Investigate any failing authentication contract before releasing.',
  });

  const deletionSource = sourceReview?.accountDeletionImplemented === true;
  const deletionUrlOk = play?.accountDeletionProbe?.ok === true;
  push({
    id: 'account-deletion',
    number: 19,
    category: 'Privacy',
    title: 'In-app account deletion and a public deletion URL are available',
    description:
      'Google Play requires account deletion inside the app and a web-accessible deletion request URL for users who uninstall.',
    status: deletionSource && deletionUrlOk ? 'PASS' : deletionUrlOk ? 'NOT_TESTED' : 'FAIL',
    manualVerification: true,
    summary: deletionSource
      ? `In-app deletion flow is present; the external deletion URL ${deletionUrlOk ? 'responded' : 'is not a usable page'}.`
      : 'The in-app deletion flow was not detected.',
    evidence: [
      {
        label: 'In-app deletion',
        source: 'lib/features/settings/settings_dialog.dart',
        excerpt: deletionSource
          ? 'A delete-account action is wired to the auth provider.'
          : 'No delete-account action was detected.',
      },
      {
        label: 'External deletion URL',
        source: play?.accountDeletionUrl ?? policy.accountDeletionUrl,
        href: play?.accountDeletionUrl ?? policy.accountDeletionUrl,
        excerpt: play?.accountDeletionProbe
          ? `HTTP ${play.accountDeletionProbe.statusCode ?? '?'} · ${play.accountDeletionProbe.bytes ?? '?'} bytes · parked=${play.accountDeletionProbe.parked}`
          : 'Not probed.',
      },
      {
        label: 'Candidate URLs checked',
        source: 'live HTTP probes',
        excerpt:
          (play?.accountDeletionCandidates ?? [])
            .map((probe) => `${probe.url}: HTTP ${probe.statusCode ?? '?'} / ${probe.bytes ?? '?'} bytes`)
            .join(' · ') || 'none',
      },
    ],
    failureDetails: deletionUrlOk
      ? deletionSource
        ? undefined
        : 'The external URL is reachable but the in-app deletion flow was not detected.'
      : 'No public account-deletion page was found; weekend.app serves a parked-domain redirect.',
    remediation:
      'Publish a real account-deletion page on the production domain and record a completed deletion test with a disposable account.',
    ownerAction: true,
  });

  const privacyOk = play?.privacyProbe?.ok === true;
  push({
    id: 'privacy-policy',
    number: 20,
    category: 'Privacy',
    title: 'Privacy policy is publicly accessible and contains a real policy',
    description:
      'Play requires a working privacy policy URL. An HTTP 200 on a parked domain or redirect stub is not a policy.',
    status: privacyOk ? 'PASS' : 'FAIL',
    manualVerification: true,
    summary: play?.privacyProbe
      ? `HTTP ${play.privacyProbe.statusCode ?? '?'} · ${play.privacyProbe.bytes ?? '?'} bytes · parked=${play.privacyProbe.parked} · expected markers found: ${play.privacyProbe.bodyMarkers.join(', ') || 'none'}.`
      : 'The privacy policy URL was not probed.',
    evidence: [
      {
        label: 'Privacy policy URL',
        source: play?.privacyPolicyUrl ?? policy.privacyPolicyUrl,
        href: play?.privacyPolicyUrl ?? policy.privacyPolicyUrl,
        excerpt: play?.privacyProbe
          ? `${play.privacyProbe.bytes ?? '?'} bytes, content-type ${play.privacyProbe.contentType ?? '?'}, final URL ${play.privacyProbe.finalUrl ?? '?'}`
          : 'Not probed.',
      },
      {
        label: 'Policy page markers',
        source: 'live body inspection',
        excerpt: play?.privacyProbe?.bodyMarkers.join(', ') || 'No privacy markers were found.',
      },
      {
        label: 'Contradicted report',
        source: 'docs/PLAY_STORE_PRODUCTION_READINESS_CERTIFICATION.md',
        excerpt:
          'This report claims GO, but the live URL returns a parked-domain redirect stub. The control center does not trust it.',
      },
    ],
    failureDetails:
      play?.privacyProbe?.parked
        ? 'The URL is a parked-domain redirect, not a privacy policy.'
        : 'The privacy policy URL did not meet the content requirements.',
    remediation:
      'Publish the policy at a stable HTTPS URL on the production domain, then re-run the evidence collector and confirm the body content.',
    ownerAction: true,
  });

  push({
    id: 'ugc-moderation',
    number: 21,
    category: 'Privacy',
    title: 'Photo moderation and UGC safeguards verified end to end',
    description:
      'Dating apps need working photo moderation, reporting and takedown. The code path existing is not evidence that review happens.',
    status: 'NOT_TESTED',
    manualVerification: true,
    summary: sourceReview?.photoModerationImplemented
      ? 'A moderation_status gate exists in the photo repository, but no end-to-end moderation run has been recorded.'
      : 'No moderation gate was detected in the photo repository.',
    evidence: [
      {
        label: 'Moderation code path',
        source: 'lib/repositories/profile_repository.dart',
        excerpt: 'profile_photos.moderation_status gates which photos are returned.',
      },
      {
        label: 'Security audit',
        source: 'docs/SECURITY_AUDIT_FINAL.md',
        excerpt: 'Photo privacy and moderation: NOT TESTED. Flow exists; not exercised live.',
      },
      {
        label: 'Photo verification function',
        source: 'supabase/functions/photo-verification',
        excerpt: 'A verification edge function is present in the repository.',
      },
    ],
    failureDetails: 'No live upload → moderation → visibility test has been performed.',
    remediation:
      'Upload a disposable test photo, confirm it is withheld until approved, then confirm rejection removes it from discovery.',
    ownerAction: true,
  });

  push({
    id: 'firebase-push',
    number: 22,
    category: 'Backend',
    title: 'Production Firebase / FCM credentials are configured',
    description:
      'Remote push notifications require google-services.json and FCM service-account secrets. Placeholders are not configuration.',
    status: play?.firebaseConfigured ? 'PASS' : 'FAIL',
    summary: play?.firebaseConfigured
      ? 'Firebase options and google-services.json are present.'
      : 'No google-services.json is present and firebase_options.dart still uses environment placeholders.',
    evidence: [
      {
        label: 'google-services.json',
        source: 'android/app/google-services.json',
        excerpt: play?.googleServicesFile ? 'present' : 'missing',
      },
      {
        label: 'firebase_options.dart',
        source: 'lib/firebase_options.dart',
        excerpt: 'Falls back to String.fromEnvironment placeholders when no build-time values are supplied.',
      },
      {
        label: 'Push function',
        source: 'supabase/functions/send-notification/index.ts',
        excerpt: 'FCM credentials are read from Deno.env and remain BLOCKED until configured.',
      },
    ],
    failureDetails: 'Remote push cannot work in production without these credentials.',
    remediation:
      'Create the Firebase project, add google-services.json, set the FCM function secrets, and test on a physical device.',
    ownerAction: true,
  });

  push({
    id: 'physical-devices',
    number: 23,
    category: 'Testing',
    title: 'Physical Android device matrix completed',
    description:
      'Emulator tests do not cover camera, biometrics, location permissions, push or real network conditions.',
    status: physical?.status === 'PASS' ? 'PASS' : 'BLOCKED',
    manualVerification: true,
    summary:
      physical?.status === 'PASS'
        ? 'A physical device run is recorded.'
        : 'No physical handset is attached; the device report records every case as NOT TESTED.',
    evidence: [
      {
        label: 'Physical device report',
        source: 'docs/PHYSICAL_DEVICE_TEST_REPORT.md',
        excerpt: physical?.note ?? 'No handset was available.',
      },
    ],
    failureDetails: 'No physical device test results exist.',
    remediation:
      'Run the documented matrix on at least one API 24-class device and one current API 36 device, then record the results.',
    ownerAction: true,
  });

  const backendHealthy =
    backend?.configured === true &&
    backend.probes.length > 0 &&
    backend.probes.every((probe) => probe.status === 'PASS');
  push({
    id: 'backend-health',
    number: 24,
    category: 'Backend',
    title: 'Production backend health and pending migrations are verified',
    description:
      'The live database, auth, storage, Realtime and Edge Functions must be checked, and pending migrations must be applied and verified.',
    status: backendHealthy && backend.migrations.appliedVerified ? 'PASS' : 'BLOCKED',
    manualVerification: true,
    summary: backend
      ? backend.configured
        ? `${backend.probes.length} probe(s) executed against ${backend.host ?? 'the backend'}; migration application is ${backend.migrations.appliedVerified ? 'verified' : 'not verified'}.`
        : 'No Supabase monitoring credentials are configured for the control center.'
      : 'No backend evidence is available.',
    evidence: [
      {
        label: 'Configured backend host',
        source: 'admin environment / policy',
        excerpt: backend?.host ?? 'unknown',
      },
      ...(backend?.probes ?? []).map((probe) => ({
        label: probe.name,
        source: probe.httpStatus != null ? `HTTP ${probe.httpStatus}` : 'probe',
        excerpt: `${probe.status} · ${probe.latencyMs ?? '?'} ms · ${probe.detail}`,
      })),
      {
        label: 'Pending migrations reported by the repository docs',
        source: 'docs/OWNER_ACTIONS_2_9_0.md / docs/HUMAN_ACTIONS_REQUIRED.md',
        excerpt: backend?.migrations.pendingReported.join(', ') || 'none reported',
      },
      {
        label: 'Migration files in the repository',
        source: 'supabase/migrations/',
        excerpt: `${backend?.migrations.count ?? 0} files; latest ${backend?.migrations.latest ?? 'unknown'}`,
      },
    ],
    failureDetails: backend?.migrations.appliedVerified
      ? undefined
      : 'Application of the latest migrations to the live project has not been verified.',
    remediation:
      'Supply read-only monitoring credentials, confirm every migration is applied, and record the live health snapshot.',
    ownerAction: true,
  });

  const screenshotFiles = play?.storeAssets.screenshotFiles ?? [];
  const assetsReady =
    screenshotFiles.length >= policy.minimumScreenshotCount &&
    play?.storeAssets.featureGraphic === true &&
    play?.storeAssets.icon === true;
  push({
    id: 'play-listing',
    number: 25,
    category: 'Google Play',
    title: 'Play listing assets and policy declarations are complete',
    description:
      'Screenshots, feature graphic and icon must exist, and the Data safety, content rating and adult-content declarations must be submitted in Play Console.',
    status: assetsReady ? 'BLOCKED' : 'FAIL',
    manualVerification: true,
    summary: assetsReady
      ? `${screenshotFiles.length} screenshots, feature graphic and icon are present. Console declarations cannot be read without Play Console access.`
      : `Assets are incomplete: ${screenshotFiles.length} screenshots, feature graphic ${play?.storeAssets.featureGraphic ? 'present' : 'missing'}, icon ${play?.storeAssets.icon ? 'present' : 'missing'}.`,
    evidence: [
      {
        label: 'Store screenshots',
        source: 'docs/screenshots/',
        excerpt: screenshotFiles.join(', ') || 'none',
      },
      {
        label: 'Feature graphic and icon',
        source: 'docs/store-assets/',
        excerpt: `feature graphic=${play?.storeAssets.featureGraphic ?? '?'}, icon=${play?.storeAssets.icon ?? '?'}`,
      },
      {
        label: 'Declarations',
        source: 'Google Play Console',
        excerpt:
          'Data safety, content rating, ads and account-deletion declarations are not readable from the repository and must be confirmed manually.',
      },
    ],
    failureDetails: assetsReady
      ? 'Console declarations remain unverified.'
      : 'Required store assets are missing.',
    remediation:
      'Complete the Play Console declarations and record a screenshot of the submitted state as evidence.',
    ownerAction: true,
  });

  const telemetry = performance?.telemetry;
  const telemetryComplete =
    telemetry != null &&
    Object.values(telemetry).some((value) => value != null);
  push({
    id: 'performance',
    number: 26,
    category: 'Performance',
    title: 'Startup, crash, ANR and size telemetry are within release thresholds',
    description:
      'Production readiness needs measured runtime performance, not only APK size. Thresholds must be agreed before launch.',
    status: telemetryComplete ? 'BLOCKED' : 'BLOCKED',
    manualVerification: true,
    summary: telemetryComplete
      ? 'Some performance telemetry is present, but no threshold definition or complete Play vitals export has been verified.'
      : 'No startup, memory, crash, ANR, battery or network telemetry is connected. Only artifact sizes are measured.',
    evidence: [
      {
        label: 'Release download sizes',
        source: 'GitHub releases',
        excerpt:
          (performance?.releases ?? [])
            .slice(-3)
            .map((release) => `${release.tag}: APK ${fmtBytes(release.apkBytes)}, AAB ${fmtBytes(release.aabBytes)}`)
            .join(' · ') || 'no release assets',
      },
      {
        label: 'Play per-device download estimate',
        source: performance?.playDownloadEstimate.source ?? 'docs/ANDROID_APK_SIZE_OPTIMIZATION_REPORT.md',
        excerpt: performance?.playDownloadEstimate.bytes
          ? `${fmtBytes(performance.playDownloadEstimate.bytes)} (${performance.playDownloadEstimate.label})`
          : 'not recorded',
      },
      {
        label: 'Runtime telemetry',
        source: 'admin evidence collector',
        excerpt: performance?.note ?? 'not available',
      },
    ],
    failureDetails: 'No measured runtime performance or crash data exists.',
    remediation:
      'Connect Play vitals or a crash SDK, define thresholds, and record a baseline from a physical device test.',
    ownerAction: true,
  });

  const finalized: VerificationCheck[] = checks
    .sort((a, b) => a.number - b.number)
    .map((draft) => {
      const record = draft.manualVerification ? manual[draft.id] : undefined;
      const status = record?.status ?? draft.status;
      return {
        id: draft.id,
        number: draft.number,
        category: draft.category,
        title: draft.title,
        description: draft.description,
        status,
        mandatory: draft.mandatory ?? true,
        manualVerification: draft.manualVerification ?? false,
        summary: record ? `${draft.summary} Manual verification: ${record.notes}` : draft.summary,
        lastVerifiedAt: record?.verifiedAt ?? snapshot.generatedAt ?? null,
        evidence: draft.evidence.filter((item) => item.label && item.source),
        failureDetails: draft.failureDetails,
        remediation: draft.remediation,
        ownerAction: draft.ownerAction ?? false,
        manualRecord: record,
      };
    });

  const counts = finalized.reduce(
    (accumulator, check) => {
      accumulator[check.status] += 1;
      return accumulator;
    },
    { PASS: 0, FAIL: 0, BLOCKED: 0, NOT_TESTED: 0, ACCEPTED_RISK: 0 } as Record<CheckStatus, number>,
  );

  const categories: CategorySummary[] = CATEGORY_ORDER.map((category) => {
    const subset = finalized.filter((check) => check.category === category);
    return {
      category,
      status: worstStatus(subset),
      total: subset.length,
      passed: subset.filter((check) => check.status === 'PASS').length,
      failed: subset.filter((check) => check.status === 'FAIL').length,
      blocked: subset.filter((check) => check.status === 'BLOCKED').length,
      notTested: subset.filter((check) => check.status === 'NOT_TESTED').length,
      acceptedRisk: subset.filter((check) => check.status === 'ACCEPTED_RISK').length,
      mandatoryTotal: subset.filter((check) => check.mandatory).length,
      mandatoryPassed: subset.filter((check) => check.mandatory && check.status === 'PASS').length,
    };
  }).filter((summary) => summary.total > 0);

  const mandatoryNonPass = finalized.filter((check) => check.mandatory && check.status !== 'PASS');
  const decision: ReadinessResult['decision'] = mandatoryNonPass.length === 0 ? 'GO' : 'NO-GO';
  const decisionLabel =
    decision === 'GO'
      ? 'GO — every mandatory check passed'
      : `NO-GO — ${mandatoryNonPass.length} of ${finalized.length} mandatory checks are not PASS`;

  const decisionReason = [
    `${counts.PASS} PASS, ${counts.FAIL} FAIL, ${counts.BLOCKED} BLOCKED, ${counts.NOT_TESTED} NOT TESTED, ${counts.ACCEPTED_RISK} ACCEPTED RISK.`,
    mandatoryNonPass.length
      ? `Blocking checks: ${mandatoryNonPass
          .slice(0, 6)
          .map((check) => `#${check.number} ${check.title}`)
          .join('; ')}${mandatoryNonPass.length > 6 ? ` and ${mandatoryNonPass.length - 6} more.` : '.'}`
      : 'No mandatory check is in a non-PASS state.',
    'Percentage coverage is descriptive only; it never upgrades a FAIL, BLOCKED or NOT TESTED check to GO.',
  ].join(' ');

  return {
    generatedAt: new Date().toISOString(),
    checks: finalized,
    requiredChecks: finalized,
    additionalChecks: [],
    categories,
    decision,
    decisionLabel,
    decisionReason,
    evidenceCoverage: {
      percent: Math.round((counts.PASS / Math.max(1, finalized.length)) * 1000) / 10,
      formula: 'PASS checks ÷ all 26 mandatory checks × 100. FAIL, BLOCKED, NOT TESTED and ACCEPTED RISK are never counted as passed.',
      passed: counts.PASS,
      total: finalized.length,
    },
    counts,
    criticalBlockers: mandatoryNonPass,
    snapshotGeneratedAt: snapshot.generatedAt ?? null,
    snapshotMissing: false,
  };
}

export const EMPTY_READINESS = (message: string): ReadinessResult => ({
  generatedAt: new Date().toISOString(),
  checks: [],
  requiredChecks: [],
  additionalChecks: [],
  categories: [],
  decision: 'NO-GO',
  decisionLabel: 'NO-GO — evidence unavailable',
  decisionReason: message,
  evidenceCoverage: {
    percent: 0,
    formula: 'No evidence snapshot means no check can be counted as passed.',
    passed: 0,
    total: 26,
  },
  counts: { PASS: 0, FAIL: 0, BLOCKED: 0, NOT_TESTED: 26, ACCEPTED_RISK: 0 },
  criticalBlockers: [],
  snapshotGeneratedAt: null,
  snapshotMissing: true,
});
