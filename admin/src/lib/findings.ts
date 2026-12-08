import type {
  EvidenceSnapshot,
  Finding,
  IssuePriority,
  IssueSeverity,
  Recommendation,
  VerificationCheck,
} from '@/lib/types';

const SEVERITY_BY_STATUS: Record<string, IssueSeverity> = {
  FAIL: 'high',
  BLOCKED: 'medium',
  NOT_TESTED: 'medium',
  ACCEPTED_RISK: 'low',
  PASS: 'info',
};

function severityFor(check: VerificationCheck): IssueSeverity {
  if (
    [
      'privacy-policy',
      'release-signing',
      'artifact-checksum',
      'artifact-valid',
      'secret-scan',
      'app-id',
      'version-bump',
    ].includes(check.id)
  ) {
    return 'critical';
  }
  if (['python-tests', 'dependency-scan', 'rls-live', 'account-deletion'].includes(check.id)) {
    return 'high';
  }
  return SEVERITY_BY_STATUS[check.status] ?? 'medium';
}

function priorityFor(severity: IssueSeverity, ownerAction: boolean): IssuePriority {
  if (severity === 'critical') return 'P0';
  if (severity === 'high') return ownerAction ? 'P0' : 'P1';
  if (severity === 'medium') return ownerAction ? 'P1' : 'P2';
  return 'P3';
}

export function findingsFromChecks(checks: VerificationCheck[]): Finding[] {
  return checks
    .filter((check) => check.status !== 'PASS')
    .map((check) => {
      const severity = severityFor(check);
      return {
        id: `FND-${check.id.toUpperCase()}`,
        checkId: check.id,
        title: check.title,
        description: check.failureDetails || check.summary,
        severity,
        category: check.category,
        status: check.status,
        component: check.category,
        evidence: check.evidence,
        remediation:
          check.remediation ??
          'Investigate the evidence attached to the readiness check and record the verified outcome.',
        owner: check.ownerAction ? 'Release owner' : 'Engineering',
        ownerAction: check.ownerAction,
        priority: priorityFor(severity, check.ownerAction),
      };
    })
    .sort((a, b) => {
      const order = { P0: 0, P1: 1, P2: 2, P3: 3 };
      return order[a.priority] - order[b.priority] || a.title.localeCompare(b.title);
    });
}

export function buildRecommendations(
  checks: VerificationCheck[],
  snapshot: EvidenceSnapshot | null,
): Recommendation[] {
  const byId = new Map(checks.map((check) => [check.id, check]));
  const rank: {
    id: string;
    checkIds: string[];
    title: string;
    why: string;
    expectedOutcome: string;
    requiredPermissions: string;
    ownerApproval: boolean;
    actionHref: string;
    actionLabel: string;
  }[] = [
    {
      id: 'publish-privacy-policy',
      checkIds: ['privacy-policy', 'account-deletion'],
      title: 'Publish the real privacy policy and account-deletion page',
      why:
        'The configured policy URL currently returns a parked-domain redirect stub. Play will not accept a listing whose privacy policy is unreachable, and users have no way to request deletion after uninstalling.',
      expectedOutcome:
        'A stable HTTPS policy page containing the actual data practices, plus a public deletion request page reachable without the app.',
      requiredPermissions: 'Production DNS and website deployment access (owner-controlled).',
      ownerApproval: true,
      actionHref: '/play-compliance',
      actionLabel: 'Open Play compliance',
    },
    {
      id: 'restore-backend-access',
      checkIds: ['rls-live', 'backend-health'],
      title: 'Verify RLS and apply the pending migrations on the live project',
      why:
        'Policies in migration files do not prove the live database enforces them. Migrations 027, 028 and 037 are reported pending, and no cross-user access test has been executed.',
      expectedOutcome:
        'A recorded two-account cross-user test showing denied reads/writes, and a migration ledger confirming every file is applied.',
      requiredPermissions: 'Supabase project owner or a restricted read-only monitoring credential.',
      ownerApproval: true,
      actionHref: '/backend-health',
      actionLabel: 'Open backend health',
    },
    {
      id: 'complete-declarations',
      checkIds: ['play-listing'],
      title: 'Complete the Play Console declarations and upload the verified bundle',
      why:
        'Data safety, content rating, ads and account-deletion declarations cannot be read from the repository, and the current build cannot be published until the policy URLs are fixed.',
      expectedOutcome:
        'A submitted Play Console state whose answers match the app behaviour and the published policy.',
      requiredPermissions: 'Google Play Console owner access.',
      ownerApproval: true,
      actionHref: '/releases',
      actionLabel: 'Open release management',
    },
    {
      id: 'fix-python-tests',
      checkIds: ['python-tests'],
      title: 'Resolve the two failing Python security contract tests',
      why:
        'The actual suite reports 342 passed, 2 failed, 1 skipped. One failure flags the PEM header constant in send-notification, the other flags personal-data logging. Neither may be hand-waved away.',
      expectedOutcome:
        'Either a code/doc fix or a reviewed, narrowed test rule with a written justification and a green suite.',
      requiredPermissions: 'Repository write access.',
      ownerApproval: false,
      actionHref: '/tests',
      actionLabel: 'Inspect failing tests',
    },
    {
      id: 'physical-device-matrix',
      checkIds: ['physical-devices', 'performance'],
      title: 'Run the physical device matrix and capture performance baselines',
      why:
        'No handset is attached, so camera, biometrics, push, location and real-world performance are unverified. Only APK/AAB sizes have been measured.',
      expectedOutcome:
        'A completed device matrix on an API 24-class device and a current device, with startup, crash and ANR baselines.',
      requiredPermissions: 'Physical Android hardware and a test account.',
      ownerApproval: true,
      actionHref: '/performance',
      actionLabel: 'Open performance',
    },
    {
      id: 'verify-signing-backup',
      checkIds: ['release-signing'],
      title: 'Confirm the upload keystore has an owner-controlled backup',
      why:
        'The v2.9.1 artifact matches the expected Weekend certificate, but certificate continuity depends on the original keystore surviving. A lost key permanently blocks updates to the existing listing.',
      expectedOutcome:
        'A recorded, tested recovery of the upload keystore from secure storage (never committed).',
      requiredPermissions: 'Keystore owner and secure backup access.',
      ownerApproval: true,
      actionHref: '/builds',
      actionLabel: 'Review signing evidence',
    },
    {
      id: 'configure-firebase',
      checkIds: ['firebase-push'],
      title: 'Configure production Firebase and test remote push',
      why:
        'google-services.json is absent and firebase_options.dart still uses build-time placeholders, so remote notifications cannot work in a production install.',
      expectedOutcome:
        'A production Firebase project wired into the build and the FCM edge function, with a delivery confirmed on a physical device.',
      requiredPermissions: 'Firebase project owner and Supabase function secret access.',
      ownerApproval: true,
      actionHref: '/backend-health',
      actionLabel: 'Review backend configuration',
    },
    {
      id: 'moderation-drill',
      checkIds: ['ugc-moderation'],
      title: 'Run a photo moderation and takedown drill',
      why:
        'The code has a moderation_status gate but it has never been exercised live. Dating apps with user photos need demonstrable review and takedown.',
      expectedOutcome:
        'A documented upload → moderation → visibility/rejection → report → takedown cycle with timestamps.',
      requiredPermissions: 'Two disposable accounts and moderator access.',
      ownerApproval: true,
      actionHref: '/readiness',
      actionLabel: 'Review the check',
    },
  ];

  return rank
    .map((entry, index) => {
      const related = entry.checkIds
        .map((id) => byId.get(id))
        .filter((check): check is VerificationCheck => !!check);
      if (!related.length) return null;
      const actionable = related.filter((check) => check.status !== 'PASS');
      if (!actionable.length) return null;
      const severity = actionable.reduce<IssueSeverity>((worst, check) => {
        const order: IssueSeverity[] = ['critical', 'high', 'medium', 'low', 'info'];
        return order.indexOf(severityFor(check)) < order.indexOf(worst) ? severityFor(check) : worst;
      }, 'info');
      return {
        id: entry.id,
        rank: index + 1,
        title: entry.title,
        why: entry.why,
        evidence: actionable.flatMap((check) => check.evidence).slice(0, 4),
        priority: priorityFor(severity, entry.ownerApproval),
        severity,
        expectedOutcome: entry.expectedOutcome,
        requiredPermissions: entry.requiredPermissions,
        ownerApproval: entry.ownerApproval,
        actionHref: entry.actionHref,
        actionLabel: entry.actionLabel,
        checkIds: related.map((check) => check.id),
      } satisfies Recommendation;
    })
    .filter((entry): entry is Recommendation => entry !== null)
    .sort((a, b) => a.rank - b.rank)
    .map((entry, index) => ({ ...entry, rank: index + 1 }));
}

export function snapshotSummaryLine(snapshot: EvidenceSnapshot | null): string {
  if (!snapshot) return 'No evidence snapshot.';
  return `Collector ${snapshot.collectorVersion} · ${snapshot.repo.version.name ?? '?'}+${snapshot.repo.version.code ?? '?'} · ${snapshot.repo.head.shortSha ?? 'unknown commit'}`;
}
