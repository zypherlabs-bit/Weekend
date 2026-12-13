import policyJson from '../../data/policy.json';

export interface ReleasePolicy {
  applicationId: string;
  expectedSigningSha256: string;
  expectedSigningSubject: string;
  minimumTargetSdk: number;
  requiredAbis: string[];
  privacyPolicyUrl: string;
  accountDeletionUrl: string;
  privacyPolicyMarkers: string[];
  parkedPageMarkers: string[];
  githubRepo: string;
  productionSupabaseHost: string;
  releaseTag: string;
  minimumScreenshotCount: number;
  manualVerificationMaxAgeDays: number;
  sources: Record<string, string>;
}

export const policy = policyJson as ReleasePolicy;

export const APP_NAME = 'Weekend Release Control Center';
export const APP_SHORT_NAME = 'Weekend Control Center';

export const REQUIRED_REPORT_PATHS = [
  'docs/PLAY_STORE_PRODUCTION_READINESS_CERTIFICATION.md',
  'docs/FINAL_RELEASE_VERIFICATION.md',
  'docs/PLAYSTORE_FINAL_CERTIFICATION.md',
  'docs/PLAYSTORE_LAUNCH_CERTIFICATION.md',
  'docs/PRODUCTION_VERIFICATION_REPORT.md',
  'docs/SECURITY_AUDIT_FINAL.md',
  'docs/PLAY_STORE_RELEASE_REPORT.md',
  'docs/PHYSICAL_DEVICE_TEST_REPORT.md',
  'docs/RELEASE_SIGNING_VERIFICATION.md',
  'docs/GOOGLE_PLAY_COMPLIANCE.md',
  'docs/ANDROID_APK_SIZE_OPTIMIZATION_REPORT.md',
  'GO_NO_GO_REPORT.md',
];
