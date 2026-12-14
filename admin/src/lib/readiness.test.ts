import { describe, expect, test } from 'vitest';
import { buildReadiness, EMPTY_READINESS } from './readiness';
import type { EvidenceSnapshot, ManualVerificationRecord } from './types';

function minimalSnapshot(): EvidenceSnapshot {
  return {
    schemaVersion: 1,
    collectorVersion: '1.0.0',
    generatedAt: '2026-12-07T00:00:00.000Z',
    repo: {
      root: '/repo',
      projectName: 'Weekend',
      remote: 'https://github.com/zypherlabs-bit/Weekend',
      branch: 'master',
      head: { sha: 'abc', shortSha: 'abc1234', date: '2026-12-07', subject: 'chore', source: 'git' },
      version: { name: '2.9.1', code: 21, source: 'pubspec.yaml' },
      appId: 'com.zypherlabs.weekend',
      namespace: null,
      targetSdk: 36,
      minSdk: 24,
      compileSdk: 36,
      abis: ['arm64-v8a', 'armeabi-v7a', 'x86_64'],
      files: {
        pubspec: true,
        gradle: true,
        manifest: true,
        keyProperties: false,
        keystore: false,
        googleServices: false,
        firebaseOptions: 'placeholder',
        migrationsCount: 37,
        latestMigration: '039_foo.sql',
      },
    },
    artifacts: {
      release: {
        fileName: 'Weekend-v2.9.1-release.aab',
        path: '/release/Weekend-v2.9.1-release.aab',
        sizeBytes: 87273170,
        sha256: '35f5da4f76b2033368c3de7017efd4c202161fdc03a451ffbab46bfc9863934f',
        modifiedAt: '2026-12-07T00:00:00.000Z',
        packageName: 'com.zypherlabs.weekend',
        versionName: '2.9.1',
        versionCode: 21,
        minSdk: 24,
        targetSdk: 36,
        abis: ['arm64-v8a', 'armeabi-v7a', 'x86_64'],
        signed: true,
        certDn: 'CN=Weekend, OU=Weekend, O=ZypherLabs',
        certSha256: '15b2f91aebc85bb26b647e94f9b3223689410b8ecf29dde798f9c5b0cc8c2594',
        certValidFrom: 'Jan 1 00:00:00 2026',
        certValidTo: 'Jan 1 00:00:00 2036',
        bundletoolValid: true,
        jarsignerValid: true,
        page16kb: { checked: true, pass: true, checkedLibs: 3, failing: [], detail: 'ok' },
        containsProductionSupabaseUrl: true,
        containsPlaceholderSupabaseUrl: false,
        containsServiceRoleMarker: false,
      },
      releaseTag: 'v2.9.1',
      releaseSource: 'GitHub release',
      releaseUrl: 'https://github.com/zypherlabs-bit/Weekend/releases/tag/v2.9.1',
      localAab: null,
      localApk: null,
      previousRelease: null,
      checksumVerified: true,
    },
    tests: {
      flutter: {
        runner: 'flutter',
        label: 'Flutter test suite',
        status: 'PASS',
        total: 419,
        passed: 419,
        failed: 0,
        skipped: 0,
        notRun: 0,
        durationMs: 149800,
        executedAt: '2026-12-07T00:00:00.000Z',
        command: 'flutter test --reporter json',
        source: 'runner',
        exitCode: 0,
        suites: 36,
        tests: [],
      },
      python: {
        runner: 'python',
        label: 'Python contract suite',
        status: 'PASS',
        total: 342,
        passed: 342,
        failed: 0,
        skipped: 0,
        notRun: 0,
        durationMs: 318000,
        executedAt: '2026-12-07T00:00:00.000Z',
        command: 'pytest',
        source: 'runner',
        exitCode: 0,
        suites: 36,
        tests: [],
      },
      androidBuild: {
        runner: 'android',
        label: 'Android artifact validation',
        status: 'PASS',
        total: 7,
        passed: 7,
        failed: 0,
        skipped: 0,
        notRun: 0,
        durationMs: 0,
        executedAt: '2026-12-07T00:00:00.000Z',
        command: 'bundletool validate',
        source: 'Published release AAB',
        exitCode: null,
        suites: 1,
        tests: [],
      },
      physical: {
        runner: 'physical',
        label: 'Physical Android device matrix',
        status: 'BLOCKED',
        total: 0,
        passed: 0,
        failed: 0,
        skipped: 0,
        notRun: 0,
        durationMs: 0,
        executedAt: null,
        command: 'manual',
        source: 'manual',
        exitCode: null,
        suites: 0,
        tests: [],
      },
      categories: [],
    },
    analyze: null,
    security: {
      secretScan: {
        status: 'PASS',
        scannedAt: '2026-12-07T00:00:00.000Z',
        scannedFiles: 100,
        findings: [],
        binaryFindings: [],
        note: 'ok',
      },
      dependencyScan: {
        status: 'PASS',
        scannedAt: '2026-12-07T00:00:00.000Z',
        packagesScanned: 50,
        vulnerabilities: [],
        source: 'https://api.osv.dev',
        note: 'ok',
      },
      manifest: {
        status: 'PASS',
        cleartextTraffic: false,
        allowBackup: false,
        permissions: [],
        exportedComponents: [],
        findings: [],
        source: 'AndroidManifest.xml',
      },
      sourceReview: {
        accountDeletionImplemented: false,
        authenticationImplemented: true,
        photoModerationImplemented: false,
        rlsPoliciesPresent: true,
        adultOnlyMigrationPresent: true,
        sessionStorageNote: 'ok',
      },
    },
    backend: {
      configured: false,
      supabaseUrlConfigured: false,
      anonKeyConfigured: false,
      host: null,
      probes: [],
      migrations: {
        count: 37,
        latest: '039_foo.sql',
        files: [],
        pendingReported: [],
        appliedVerified: false,
        note: 'ok',
      },
      edgeFunctions: [],
      note: 'ok',
    },
    play: {
      privacyPolicyUrl: 'https://weekend.app/privacy',
      accountDeletionUrl: 'https://weekend.app/account-deletion',
      privacyProbe: null,
      accountDeletionProbe: null,
      accountDeletionCandidates: [],
      storeAssets: { screenshots: 0, featureGraphic: false, icon: false, screenshotFiles: [] },
      firebaseConfigured: false,
      googleServicesFile: false,
      manifestSource: 'AndroidManifest.xml',
    },
    performance: {
      releases: [],
      localUniversalApkBytes: null,
      localAabBytes: null,
      splitApks: [],
      playDownloadEstimate: { bytes: null, label: 'x', source: 'x' },
      videoAssetsBytes: null,
      imageAssetsBytes: null,
      telemetry: { startupMs: null, memoryMb: null, crashRate: null, anrRate: null, batteryMah: null, networkBytes: null, installedSizeBytes: null },
      note: 'ok',
    },
    github: null,
    warnings: [],
  };
}

describe('buildReadiness', () => {
  test('returns NO-GO for a realistic incomplete snapshot', () => {
    const snapshot = minimalSnapshot();
    const result = buildReadiness(snapshot);
    expect(result.decision).toBe('NO-GO');
    expect(result.criticalBlockers.length).toBeGreaterThan(0);
    const privacy = result.checks.find((c) => c.id === 'privacy-policy');
    expect(privacy?.status).not.toBe('PASS');
  });

  test('manual records override machine evidence for manual checks', () => {
    const snapshot = minimalSnapshot();
    const manual = {
      'ugc-moderation': {
        checkId: 'ugc-moderation',
        status: 'PASS' as const,
        verifiedAt: '2026-12-07T00:00:00.000Z',
        verifiedBy: 'owner',
        evidence: 'drill done',
        notes: 'moderation verified',
      },
    } as Record<string, ManualVerificationRecord>;

    const result = buildReadiness(snapshot, manual);
    const moderation = result.checks.find((c) => c.id === 'ugc-moderation');
    expect(moderation?.status).toBe('PASS');
    expect(moderation?.manualRecord?.verifiedBy).toBe('owner');
  });

  test('counts are consistent', () => {
    const snapshot = minimalSnapshot();
    const result = buildReadiness(snapshot);
    const total = Object.values(result.counts).reduce((a, b) => a + b, 0);
    expect(total).toBe(result.checks.length);
  });
});

describe('EMPTY_READINESS', () => {
  test('returns NO-GO with zero passed', () => {
    const result = EMPTY_READINESS('no snapshot');
    expect(result.decision).toBe('NO-GO');
    expect(result.counts.PASS).toBe(0);
    expect(result.snapshotMissing).toBe(true);
  });
});
