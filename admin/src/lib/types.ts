export type CheckStatus =
  | 'PASS'
  | 'FAIL'
  | 'BLOCKED'
  | 'NOT_TESTED'
  | 'ACCEPTED_RISK';

export type CheckCategory =
  | 'Application'
  | 'Testing'
  | 'Security'
  | 'Backend'
  | 'Privacy'
  | 'Google Play'
  | 'Signing'
  | 'Performance';

export const CATEGORY_ORDER: CheckCategory[] = [
  'Application',
  'Testing',
  'Security',
  'Backend',
  'Privacy',
  'Google Play',
  'Signing',
  'Performance',
];

export type Role = 'viewer' | 'admin' | 'owner';

export interface EvidenceRef {
  label: string;
  source: string;
  href?: string;
  excerpt?: string;
}

export interface VerificationCheck {
  id: string;
  number?: number;
  category: CheckCategory;
  title: string;
  description: string;
  status: CheckStatus;
  mandatory: boolean;
  manualVerification: boolean;
  summary: string;
  lastVerifiedAt: string | null;
  evidence: EvidenceRef[];
  failureDetails?: string;
  remediation?: string;
  ownerAction: boolean;
  manualRecord?: ManualVerificationRecord;
}

export interface ManualVerificationRecord {
  checkId: string;
  status: Extract<CheckStatus, 'PASS' | 'FAIL' | 'BLOCKED' | 'ACCEPTED_RISK'>;
  verifiedAt: string;
  verifiedBy: string;
  evidence: string;
  notes: string;
  expiresAt?: string;
}

export interface CategorySummary {
  category: CheckCategory;
  status: CheckStatus;
  total: number;
  passed: number;
  failed: number;
  blocked: number;
  notTested: number;
  acceptedRisk: number;
  mandatoryTotal: number;
  mandatoryPassed: number;
}

export interface ReadinessResult {
  generatedAt: string;
  checks: VerificationCheck[];
  requiredChecks: VerificationCheck[];
  additionalChecks: VerificationCheck[];
  categories: CategorySummary[];
  decision: 'GO' | 'NO-GO';
  decisionLabel: string;
  decisionReason: string;
  evidenceCoverage: {
    percent: number;
    formula: string;
    passed: number;
    total: number;
  };
  counts: Record<CheckStatus, number>;
  criticalBlockers: VerificationCheck[];
  snapshotGeneratedAt: string | null;
  snapshotMissing: boolean;
}

export interface TestCaseResult {
  id: string;
  name: string;
  suite: string;
  group: string;
  result: 'passed' | 'failed' | 'skipped' | 'not_run';
  durationMs: number;
  error?: string;
  stackTrace?: string;
}

export interface TestRunFacts {
  runner: 'flutter' | 'python' | 'android' | 'physical' | 'manual';
  label: string;
  status: CheckStatus;
  total: number;
  passed: number;
  failed: number;
  skipped: number;
  notRun: number;
  durationMs: number;
  executedAt: string | null;
  command: string;
  source: string;
  exitCode: number | null;
  suites: number;
  tests: TestCaseResult[];
  note?: string;
}

export interface TestsFacts {
  flutter: TestRunFacts | null;
  python: TestRunFacts | null;
  androidBuild: TestRunFacts | null;
  physical: TestRunFacts | null;
  categories: TestRunFacts[];
}

export interface SecretFinding {
  rule: string;
  path: string;
  line: number;
  severity: 'critical' | 'high' | 'medium' | 'low';
  detail: string;
}

export interface DependencyVulnerability {
  id: string;
  package: string;
  version: string;
  ecosystem: string;
  severity: 'critical' | 'high' | 'medium' | 'low' | 'unknown';
  summary: string;
  aliases: string[];
  fixedVersion?: string;
  url?: string;
}

export interface SecurityFacts {
  secretScan: {
    status: CheckStatus;
    scannedAt: string;
    scannedFiles: number;
    findings: SecretFinding[];
    binaryFindings: SecretFinding[];
    note?: string;
  };
  dependencyScan: {
    status: CheckStatus;
    scannedAt: string;
    packagesScanned: number;
    vulnerabilities: DependencyVulnerability[];
    source: string;
    note?: string;
  };
  manifest: {
    status: CheckStatus;
    cleartextTraffic: boolean | null;
    allowBackup: boolean | null;
    permissions: string[];
    exportedComponents: string[];
    findings: string[];
    source: string;
  };
  sourceReview: {
    accountDeletionImplemented: boolean;
    authenticationImplemented: boolean;
    photoModerationImplemented: boolean;
    rlsPoliciesPresent: boolean;
    adultOnlyMigrationPresent: boolean;
    sessionStorageNote: string;
  };
}

export interface UrlProbe {
  url: string;
  ok: boolean;
  statusCode: number | null;
  bytes: number | null;
  contentType: string | null;
  durationMs: number | null;
  checkedAt: string;
  finalUrl: string | null;
  bodyMarkers: string[];
  parked: boolean;
  error: string | null;
}

export interface PlayFacts {
  privacyPolicyUrl: string;
  accountDeletionUrl: string;
  privacyProbe: UrlProbe | null;
  accountDeletionProbe: UrlProbe | null;
  accountDeletionCandidates: UrlProbe[];
  storeAssets: {
    screenshots: number;
    featureGraphic: boolean;
    icon: boolean;
    screenshotFiles: string[];
  };
  firebaseConfigured: boolean;
  googleServicesFile: boolean;
  manifestSource: string;
}

export interface BackendProbe {
  name: string;
  status: CheckStatus;
  latencyMs: number | null;
  checkedAt: string;
  detail: string;
  httpStatus: number | null;
}

export interface BackendFacts {
  configured: boolean;
  supabaseUrlConfigured: boolean;
  anonKeyConfigured: boolean;
  host: string | null;
  probes: BackendProbe[];
  migrations: {
    count: number;
    latest: string | null;
    files: string[];
    pendingReported: string[];
    appliedVerified: boolean;
    note: string;
  };
  edgeFunctions: string[];
  note: string;
}

export interface PerformancePoint {
  tag: string;
  version: string;
  publishedAt: string;
  apkBytes: number | null;
  aabBytes: number | null;
  commit: string | null;
}

export interface PerformanceFacts {
  releases: PerformancePoint[];
  localUniversalApkBytes: number | null;
  localAabBytes: number | null;
  splitApks: { abi: string; bytes: number }[];
  playDownloadEstimate: {
    bytes: number | null;
    label: string;
    source: string;
  };
  videoAssetsBytes: number | null;
  imageAssetsBytes: number | null;
  telemetry: {
    startupMs: number | null;
    memoryMb: number | null;
    crashRate: number | null;
    anrRate: number | null;
    batteryMah: number | null;
    networkBytes: number | null;
    installedSizeBytes: number | null;
  };
  note: string;
}

export interface RepoFacts {
  root: string;
  projectName: string;
  remote: string | null;
  branch: string | null;
  head: {
    sha: string | null;
    shortSha: string | null;
    date: string | null;
    subject: string | null;
    source: string;
  };
  version: { name: string | null; code: number | null; source: string };
  appId: string | null;
  namespace: string | null;
  targetSdk: number | null;
  minSdk: number | null;
  compileSdk: number | null;
  abis: string[];
  files: {
    pubspec: boolean;
    gradle: boolean;
    manifest: boolean;
    keyProperties: boolean;
    keystore: boolean;
    googleServices: boolean;
    firebaseOptions: string;
    migrationsCount: number;
    latestMigration: string | null;
  };
}

export interface ArtifactFacts {
  fileName: string;
  path: string | null;
  sizeBytes: number | null;
  sha256: string | null;
  modifiedAt: string | null;
  packageName: string | null;
  versionName: string | null;
  versionCode: number | null;
  minSdk: number | null;
  targetSdk: number | null;
  abis: string[];
  signed: boolean | null;
  certDn: string | null;
  certSha256: string | null;
  certValidFrom: string | null;
  certValidTo: string | null;
  bundletoolValid: boolean | null;
  jarsignerValid: boolean | null;
  page16kb: {
    checked: boolean;
    pass: boolean | null;
    checkedLibs: number;
    failing: string[];
    detail: string;
  };
  containsProductionSupabaseUrl: boolean | null;
  containsPlaceholderSupabaseUrl: boolean | null;
  containsServiceRoleMarker: boolean | null;
}

export interface ArtifactSet {
  release: ArtifactFacts | null;
  releaseTag: string | null;
  releaseSource: string;
  releaseUrl: string | null;
  localAab: ArtifactFacts | null;
  localApk: ArtifactFacts | null;
  previousRelease: ArtifactFacts | null;
  checksumVerified: boolean | null;
}

export interface GithubRelease {
  tag: string;
  name: string;
  publishedAt: string;
  commit: string | null;
  url: string;
  assets: { name: string; size: number; url: string }[];
}

export interface GithubWorkflowRun {
  id: number;
  name: string;
  event: string;
  branch: string;
  sha: string;
  conclusion: string | null;
  status: string;
  createdAt: string;
  updatedAt: string;
  url: string;
  durationMs: number;
}

export interface GithubFacts {
  fetchedAt: string;
  repo: string;
  repoUrl: string;
  defaultBranch: string;
  latestCommit: {
    sha: string;
    date: string;
    message: string;
    url: string;
  } | null;
  releases: GithubRelease[];
  workflowRuns: GithubWorkflowRun[];
  ciRuns: GithubWorkflowRun[];
  rateLimitRemaining: number | null;
  authenticated: boolean;
  available: boolean;
  error: string | null;
}

export interface AnalyzeFacts {
  status: CheckStatus;
  exitCode: number | null;
  issuesFound: number | null;
  durationMs: number;
  executedAt: string;
  command: string;
  outputTail: string;
  note: string;
}

export interface EvidenceSnapshot {
  schemaVersion: number;
  collectorVersion: string;
  generatedAt: string;
  repo: RepoFacts;
  artifacts: ArtifactSet;
  tests: TestsFacts;
  analyze: AnalyzeFacts | null;
  security: SecurityFacts;
  backend: BackendFacts;
  play: PlayFacts;
  performance: PerformanceFacts;
  github: GithubFacts | null;
  warnings: string[];
}

export type IssueStatus =
  | 'OPEN'
  | 'INVESTIGATING'
  | 'FIX_IN_PROGRESS'
  | 'FIXED'
  | 'AWAITING_VERIFICATION'
  | 'VERIFIED'
  | 'ACCEPTED_RISK';

export type IssueSeverity = 'critical' | 'high' | 'medium' | 'low' | 'info';
export type IssuePriority = 'P0' | 'P1' | 'P2' | 'P3';

export interface Issue {
  id: string;
  title: string;
  description: string;
  priority: IssuePriority;
  severity: IssueSeverity;
  source: string;
  affectedVersion: string;
  assignedTo: string;
  status: IssueStatus;
  reproductionSteps: string;
  fixDescription: string;
  verificationEvidence: string;
  component: string;
  githubUrl?: string;
  createdAt: string;
  updatedAt: string;
  createdBy: string;
  derivedFrom?: string;
}

export interface Finding {
  id: string;
  checkId: string;
  title: string;
  description: string;
  severity: IssueSeverity;
  category: CheckCategory;
  status: CheckStatus;
  component: string;
  evidence: EvidenceRef[];
  remediation: string;
  owner: string;
  ownerAction: boolean;
  priority: IssuePriority;
}

export interface Recommendation {
  id: string;
  rank: number;
  title: string;
  why: string;
  evidence: EvidenceRef[];
  priority: IssuePriority;
  severity: IssueSeverity;
  expectedOutcome: string;
  requiredPermissions: string;
  ownerApproval: boolean;
  actionHref: string;
  actionLabel: string;
  checkIds: string[];
}

export interface AuditEntry {
  id: string;
  timestamp: string;
  actor: string;
  role: Role;
  action: string;
  target: string;
  outcome: 'success' | 'failure' | 'denied';
  detail: string;
  ip: string;
  userAgent: string;
}

export interface JobRecord {
  id: string;
  kind: 'audit' | 'flutter-tests' | 'python-tests';
  status: 'queued' | 'running' | 'succeeded' | 'failed';
  startedAt: string;
  finishedAt: string | null;
  startedBy: string;
  command: string;
  outputTail: string;
  exitCode: number | null;
  evidencePath?: string;
}

export interface SessionPayload {
  sub: string;
  email: string;
  name: string;
  role: Role;
  amr: string[];
  jti: string;
  iat: number;
  exp: number;
}

export const ISSUE_STATUSES: IssueStatus[] = [
  'OPEN',
  'INVESTIGATING',
  'FIX_IN_PROGRESS',
  'FIXED',
  'AWAITING_VERIFICATION',
  'VERIFIED',
  'ACCEPTED_RISK',
];

export const ISSUE_SEVERITIES: IssueSeverity[] = ['critical', 'high', 'medium', 'low', 'info'];
export const ISSUE_PRIORITIES: IssuePriority[] = ['P0', 'P1', 'P2', 'P3'];

export function issueStatusLabel(status: IssueStatus): string {
  return status
    .split('_')
    .map((part) => part.charAt(0) + part.slice(1).toLowerCase())
    .join(' ');
}

export const STATUS_OPTIONS: { value: CheckStatus; label: string }[] = [
  { value: 'PASS', label: 'PASS' },
  { value: 'FAIL', label: 'FAIL' },
  { value: 'BLOCKED', label: 'BLOCKED' },
  { value: 'ACCEPTED_RISK', label: 'ACCEPTED RISK' },
];

export const SEVERITY_OPTIONS: IssueSeverity[] = ['critical', 'high', 'medium', 'low', 'info'];
export const PRIORITY_OPTIONS: IssuePriority[] = ['P0', 'P1', 'P2', 'P3'];

export const STATUS_LABELS: Record<CheckStatus, string> = {
  PASS: 'PASS',
  FAIL: 'FAIL',
  BLOCKED: 'BLOCKED',
  NOT_TESTED: 'NOT TESTED',
  ACCEPTED_RISK: 'ACCEPTED RISK',
};

export const ROLE_RANK: Record<Role, number> = {
  viewer: 1,
  admin: 2,
  owner: 3,
};
