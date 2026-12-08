import { describe, expect, test } from 'vitest';
import { findingsFromChecks, buildRecommendations } from './findings';
import type { VerificationCheck } from './types';

function check(overrides: Partial<VerificationCheck>): VerificationCheck {
  return {
    id: 'app-id',
    number: 3,
    category: 'Application',
    title: 'Application ID check',
    description: 'desc',
    status: 'PASS',
    mandatory: true,
    manualVerification: false,
    summary: 'summary',
    lastVerifiedAt: null,
    evidence: [],
    failureDetails: undefined,
    remediation: undefined,
    ownerAction: false,
    ...overrides,
  };
}

describe('findingsFromChecks', () => {
  test('produces no findings when all checks pass', () => {
    const checks = [check({ status: 'PASS' })];
    expect(findingsFromChecks(checks)).toHaveLength(0);
  });

  test('produces findings for non-pass checks', () => {
    const checks = [
      check({ id: 'privacy-policy', status: 'FAIL', ownerAction: true }),
      check({ id: 'flutter-tests', status: 'FAIL', ownerAction: false }),
    ];
    const findings = findingsFromChecks(checks);
    expect(findings).toHaveLength(2);
    expect(findings[0].priority).toBe('P0');
    expect(findings[1].severity).toBe('high');
  });

  test('sorts by priority', () => {
    const checks = [
      check({ id: 'a', status: 'FAIL', ownerAction: false }),
      check({ id: 'b', status: 'FAIL', ownerAction: true }),
    ];
    const findings = findingsFromChecks(checks);
    expect(findings[0].priority).toBe('P0');
    expect(findings[1].priority).toBe('P1');
  });
});

describe('buildRecommendations', () => {
  test('returns no recommendations when nothing is actionable', () => {
    const checks = [check({ status: 'PASS' })];
    const snapshot = null as any;
    expect(buildRecommendations(checks, snapshot)).toHaveLength(0);
  });

  test('returns recommendations for failing checks', () => {
    const checks = [check({ id: 'privacy-policy', status: 'FAIL', ownerAction: true })];
    const snapshot = null as any;
    const recs = buildRecommendations(checks, snapshot);
    expect(recs.length).toBeGreaterThan(0);
    expect(recs[0].ownerApproval).toBe(true);
  });
});
