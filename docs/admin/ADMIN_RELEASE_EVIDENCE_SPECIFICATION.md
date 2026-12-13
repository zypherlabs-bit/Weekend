# Admin Release Evidence Specification

**Project**: Weekend Complete Frontend Replacement
**Date**: 2026-12-08
**Version**: 1.0

---

## 1. Purpose

This document defines the complete evidence specification required for each Weekend release. The Admin Dashboard (Weekend Release Control Center) collects, verifies, and displays this evidence to support GO/NO-GO release decisions.

**Principle**: Evidence over assertion. Every release claim must be backed by verifiable, traceable evidence collected from the repository, CI/CD, staging environment, and production systems.

---

## 2. Evidence Categories

### 2.1 Source Code Evidence

| Evidence | Source | Collection Method | Verification |
|----------|--------|-------------------|--------------|
| Git commit SHA | `git rev-parse HEAD` | `collect-evidence.mjs` | Matches release tag |
| Git tag | `git describe --tags` | `collect-evidence.mjs` | SemVer format (v2.9.x) |
| Branch name | `git branch --show-current` | `collect-evidence.mjs` | `release/*` or `main` |
| Uncommitted changes | `git status --porcelain` | `collect-evidence.mjs` | Must be empty |
| Submodule status | `git submodule status` | `collect-evidence.mjs` | All clean |

### 2.2 Flutter Build Evidence

| Evidence | Source | Collection Method | Verification |
|----------|--------|-------------------|--------------|
| Flutter version | `flutter --version` | `collect-evidence.mjs` | >= 3.41.9 |
| Dart version | `dart --version` | `collect-evidence.mjs` | >= 3.11.5 |
| AAB path | `build/app/outputs/bundle/release/app-release.aab` | Build artifact | Exists, <150MB |
| AAB SHA-256 | `sha256sum app-release.aab` | `collect-evidence.mjs` | Matches Play Console |
| APK (release) path | `build/app/outputs/apk/release/app-release.apk` | Build artifact | Exists |
| APK SHA-256 | `sha256sum app-release.apk` | `collect-evidence.mjs` | Recorded |
| Signing certificate | `apksigner verify --print-certs` | `collect-evidence.mjs` | Matches production keystore |
| Certificate SHA-256 | Extracted from cert | `collect-evidence.mjs` | Matches Play Console |
| 16KB page size | `bundletool check-page-size` | `collect-evidence.mjs` | Compatible |
| Bundle size analysis | `bundletool analyze` | `collect-evidence.mjs` | DEX < 64KB, total < 150MB |
| ProGuard/R8 mapping | `build/app/outputs/mapping/release/mapping.txt` | Build artifact | Exists for deobfuscation |

### 2.3 Flutter Test Evidence

| Evidence | Source | Collection Method | Verification |
|----------|--------|-------------------|--------------|
| Unit tests | `flutter test --reporter=json --coverage` | CI + `collect-evidence.mjs` | All pass, coverage >90% |
| Widget tests | `flutter test test/widget_test.dart --reporter=json` | CI + `collect-evidence.mjs` | All pass |
| Integration tests | `flutter test integration_test/ --reporter=json` | CI (staging) | All 7 suites pass |
| Golden tests | `flutter test --update-goldens` | CI | No unexpected changes |
| Static analysis | `flutter analyze --format=json` | CI + `collect-evidence.mjs` | Zero issues |
| Dependency audit | `flutter pub outdated --format=json` | `collect-evidence.mjs` | No critical vulnerabilities |
| License check | `flutter pub deps --style=compact` | `collect-evidence.mjs` | No incompatible licenses |

### 2.4 Device Testing Evidence

| Evidence | Source | Collection Method | Verification |
|----------|--------|-------------------|--------------|
| Firebase Test Lab | `gcloud firebase test android run` | CI/CD | All 5 device classes pass |
| Local device matrix | `flutter drive --target=test_driver/app.dart` | Local | Compact, Standard, Large, Tablet, Foldable |
| Screenshots | Captured during test runs | CI/CD | All primary screens captured |
| Performance traces | `flutter drive --profile` | CI/CD | Launch, scroll, swipe metrics |
| Accessibility audit | `flutter test --dart-define=ACCESSIBILITY=true` | CI/CD | All screens compliant |

### 2.5 Backend Health Evidence

| Evidence | Source | Collection Method | Verification |
|----------|--------|-------------------|--------------|
| Supabase API | `GET /rest/v1/` | `collect-evidence.mjs` probe | 200 OK, <200ms |
| Database connectivity | `SELECT 1` via Supabase | `collect-evidence.mjs` probe | Connected, <100ms |
| Database disk usage | `pg_database_size` | `collect-evidence.mjs` probe | <80% capacity |
| Database compute | `pg_stat_activity` | `collect-evidence.mjs` probe | <80% CPU |
| Storage usage | Supabase Storage API | `collect-evidence.mjs` probe | <80% capacity |
| Storage growth | Daily delta | `collect-evidence.mjs` probe | <5% per week |
| Realtime connections | Supabase Realtime API | `collect-evidence.mjs` probe | <80% limit |
| Edge Function invocations | Supabase Functions API | `collect-evidence.mjs` probe | Success rate >99.9% |
| Notification delivery | FCM/APNs diagnostics | `collect-evidence.mjs` probe | Delivery rate >99% |

### 2.6 Security Evidence

| Evidence | Source | Collection Method | Verification |
|----------|--------|-------------------|--------------|
| Secret scan | `trufflehog` / `gitleaks` | CI + `collect-evidence.mjs` | Zero findings |
| Dependency vulnerabilities | `flutter pub outdated` + `npm audit` | CI + `collect-evidence.mjs` | Zero critical/high |
| RLS policies | `supabase test/rls_test.sql` | Staging test suite | All negative tests pass |
| Penetration test | External audit (quarterly) | Manual | No critical findings |
| Certificate transparency | `ct.logs` monitoring | Automated | Valid certs only |

### 2.7 Play Store Compliance Evidence

| Evidence | Source | Collection Method | Verification |
|----------|--------|-------------------|--------------|
| Privacy policy | `GET /privacy` | `collect-evidence.mjs` probe | 200 OK, not parked, <50KB |
| Privacy policy content | HTML parsing | `collect-evidence.mjs` | Contains required sections |
| Data safety form | Play Console API | `collect-evidence.mjs` | Matches actual data collection |
| Target API level | `build.gradle` | `collect-evidence.mjs` | >= 34 (Android 14) |
| 64-bit support | AAB analysis | `collect-evidence.mjs` | arm64-v8a present |
| Permissions declaration | `AndroidManifest.xml` | `collect-evidence.mjs` | Minimum necessary |
| Screenshots | Play Console | `collect-evidence.mjs` | 4+ phone, 2+ tablet, 1+ watch |
| Feature graphic | Play Console | `collect-evidence.mjs` | 1024x500, present |
| Video | Play Console | `collect-evidence.mjs` | Optional, if provided |

---

## 3. Evidence Collection Process

### 3.1 Automated Collection (CI/CD)

```yaml
# .github/workflows/release-evidence.yml
name: Release Evidence Collection

on:
  workflow_dispatch:
    inputs:
      tag:
        description: 'Release tag (e.g., v2.9.3)'
        required: true

jobs:
  collect-evidence:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      
      - name: Setup Flutter
        uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.41.9'
      
      - name: Setup Node.js (for admin)
        uses: actions/setup-node@v4
        with:
          node-version: '20'
      
      - name: Install dependencies
        run: |
          flutter pub get
          cd admin && npm ci
      
      - name: Build Flutter release
        run: |
          flutter build appbundle --release
          flutter build apk --release
      
      - name: Run tests
        run: |
          flutter test --reporter=json --coverage > test-results/unit.json
          flutter test test/widget_test.dart --reporter=json > test-results/widget.json
      
      - name: Static analysis
        run: flutter analyze --format=json > analysis-results.json
      
      - name: Collect evidence
        run: |
          cd admin && npm run evidence
      
      - name: Upload evidence
        uses: actions/upload-artifact@v4
        with:
          name: release-evidence-${{ github.event.inputs.tag }}
          path: admin/evidence/
          retention-days: 90
```

### 3.2 Evidence Collector Script (`admin/scripts/collect-evidence.mjs`)

```javascript
#!/usr/bin/env node
// collect-evidence.mjs - Extended for Flutter frontend

import { execSync } from 'child_process';
import { writeFileSync, mkdirSync, existsSync } from 'fs';
import { join } from 'path';

async function collectAllEvidence() {
  const evidence = {
    metadata: {
      collectedAt: new Date().toISOString(),
      collectedBy: 'collect-evidence.mjs',
      version: '2.0',
    },
    
    // 1. Source Code
    git: await collectGitEvidence(),
    
    // 2. Flutter Build
    flutter: await collectFlutterBuildEvidence(),
    
    // 3. Flutter Tests
    tests: await collectFlutterTestEvidence(),
    
    // 4. Device Testing
    devices: await collectDeviceTestEvidence(),
    
    // 5. Backend Health
    backend: await collectBackendHealthEvidence(),
    
    // 6. Security
    security: await collectSecurityEvidence(),
    
    // 7. Play Compliance
    play: await collectPlayComplianceEvidence(),
  };
  
  // Write evidence snapshot
  const outputDir = join(process.cwd(), 'evidence', `snapshot-${Date.now()}`);
  mkdirSync(outputDir, { recursive: true });
  writeFileSync(join(outputDir, 'evidence.json'), JSON.stringify(evidence, null, 2));
  
  // Generate human-readable report
  writeFileSync(join(outputDir, 'report.md'), generateReport(evidence));
  
  console.log(`Evidence collected to ${outputDir}`);
  return evidence;
}

// ... implementation of each collector function
```

### 3.3 Evidence Verification

Each evidence item must be verifiable:

```typescript
interface EvidenceItem {
  name: string;
  category: string;
  required: boolean;
  collected: boolean;
  verified: boolean;
  verificationMethod: 'automated' | 'manual' | 'external';
  source: string;           // Command, URL, or file path
  expected: string;         // Expected value/pattern
  actual: string;           // Actual collected value
  status: 'PASS' | 'FAIL' | 'BLOCKED' | 'NOT_TESTED';
  notes?: string;
}
```

---

## 4. Release Readiness Gate

### 4.1 Mandatory Checks (All Must PASS)

| Check ID | Category | Description | Evidence Source |
|----------|----------|-------------|-----------------|
| `git-clean` | Source | No uncommitted changes | `git status` |
| `git-tagged` | Source | Release tag exists | `git describe` |
| `flutter-build-aab` | Build | AAB builds successfully | Build artifact |
| `flutter-build-apk` | Build | APK builds successfully | Build artifact |
| `flutter-16kb-pages` | Build | 16KB page size compatible | `bundletool` |
| `flutter-signing` | Build | Signing cert matches Play Console | `apksigner` |
| `flutter-tests-unit` | Test | Unit tests pass (>90% coverage) | CI results |
| `flutter-tests-widget` | Test | Widget tests pass | CI results |
| `flutter-tests-integration` | Test | Integration tests pass (staging) | CI results |
| `flutter-analyze` | Quality | Zero static analysis issues | `flutter analyze` |
| `flutter-deps` | Security | No critical vulns in deps | `flutter pub outdated` |
| `backend-api` | Backend | Supabase API reachable | Health probe |
| `backend-db` | Backend | Database connected, healthy | Health probe |
| `backend-storage` | Backend | Storage accessible, <80% | Health probe |
| `backend-realtime` | Backend | Realtime functional | Health probe |
| `security-secrets` | Security | Zero secret findings | Secret scan |
| `security-deps` | Security | Zero critical vulns | Dependency audit |
| `play-privacy` | Compliance | Privacy policy accessible, valid | Probe |
| `play-screenshots` | Compliance | Required screenshots uploaded | Play Console |
| `play-target-api` | Compliance | Target API >= 34 | Build config |

### 4.2 Blocking Checks (Must PASS for GO)

| Check ID | Category | Description | Evidence Source |
|----------|----------|-------------|-----------------|
| `flutter-performance` | Performance | Launch <2s, Swipe <16ms, Images <500ms/1s, Memory <150MB | Benchmarks |
| `flutter-accessibility` | Accessibility | WCAG 2.1 AA all screens | Audit |
| `flutter-device-matrix` | Compatibility | 5 device classes tested | Test Lab |
| `rls-negative` | Security | All RLS negative tests pass | Staging tests |
| `account-deletion` | Security | Account deletion works end-to-end | Staging test |
| `auth-flows` | Auth | Signup, signin, MFA, passkey, deletion | Staging tests |

### 4.3 Advisory Checks (NOT_TESTED acceptable)

| Check ID | Category | Description |
|----------|----------|-------------|
| `load-test-1k` | Performance | 1000 concurrent connections |
| `load-test-2k` | Performance | 2000 concurrent connections |
| `chaos-engineering` | Reliability | Failure injection tests |
| `disaster-recovery` | Ops | Backup restore drill |

---

## 5. GO/NO-GO Decision Framework

### 5.1 Decision Matrix

| Evidence State | Decision |
|----------------|----------|
| All Mandatory PASS + All Blocking PASS | **GO** |
| Any Mandatory FAIL | **NO-GO** |
| Any Blocking FAIL | **NO-GO** |
| Any Mandatory BLOCKED | **NO-GO** (investigate) |
| Any Blocking BLOCKED | **NO-GO** (investigate) |
| Advisory FAIL/BLOCKED | **GO** (with note) |

### 5.2 Decision Record

```typescript
interface ReleaseDecision {
  tag: string;
  decision: 'GO' | 'NO-GO';
  decidedAt: string;
  decidedBy: string; // Owner ID
  mandatory: { pass: number; fail: number; blocked: number; total: number };
  blocking: { pass: number; fail: number; blocked: number; total: number };
  advisory: { pass: number; fail: number; blocked: number; notTested: number; total: number };
  notes: string;
  evidenceSnapshotId: string;
}
```

### 5.3 Owner Approval Workflow

1. **Evidence Collection**: Automated via CI/CD
2. **Dashboard Review**: Owner/Admin reviews `/readiness` page
3. **Blocker Triage**: Any FAIL/BLOCKED assigned to team
4. **Re-verification**: After fixes, evidence re-collected
5. **Final Review**: All Mandatory + Blocking = PASS
6. **Owner Sign-off**: Explicit GO in dashboard (MFA required)
7. **Release Trigger**: Manual workflow dispatch with tag
8. **Post-Release**: Evidence archived, monitoring activated

---

## 6. Evidence Retention & Archival

### 6.1 Retention Policy

| Evidence Type | Retention | Storage |
|---------------|-----------|---------|
| Git metadata | Permanent | Git history |
| Build artifacts | 90 days | GitHub Artifacts / GCS |
| Test results | 90 days | GitHub Artifacts / GCS |
| Device test logs | 90 days | Firebase Test Lab / GCS |
| Performance traces | 30 days | GCS |
| Security scans | 1 year | GCS (encrypted) |
| Release decisions | Permanent | Admin DB (audit log) |
| Health reports | 30 days | Analytics DB |

### 6.2 Archival Process

```bash
# After release, archive evidence to long-term storage
gsutil cp -r evidence/snapshot-* gs://weekend-release-evidence/archive/
gsutil lifecycle set lifecycle.json gs://weekend-release-evidence/
```

---

## 7. Rollback Evidence

If rollback needed, collect:

| Evidence | Purpose |
|----------|---------|
| Previous release tag | Target for rollback |
| Previous AAB/APK | Artifacts to redeploy |
| Database migration status | Check if rollback safe |
| User impact assessment | Affected users, sessions |
| Rollback execution log | Audit trail |

---

## 8. Evidence Quality Standards

### 8.1 Automated vs Manual

| Evidence | Collection | Verification |
|----------|------------|--------------|
| Git status | Automated | Automated |
| Build artifacts | Automated | Automated |
| Test results | Automated | Automated |
| Static analysis | Automated | Automated |
| Device tests | Automated (Test Lab) | Automated + Manual review |
| Accessibility | Automated + Manual | Manual audit |
| Performance | Automated benchmarks | Automated thresholds |
| Security scans | Automated | Automated + Manual triage |
| Play compliance | Automated probe | Manual verification |
| RLS tests | Automated (staging) | Automated |

### 8.2 Evidence Integrity

- **Immutability**: Evidence snapshots write-once, stored in versioned buckets
- **Provenance**: Each item tagged with collector version, timestamp, environment
- **Reproducibility**: Collection commands documented, deterministic
- **Traceability**: Each release decision links to evidence snapshot ID

---

## 9. Dashboard Integration

### 9.1 Evidence Display

The Admin Dashboard (`/readiness`, `/reports`, `/builds`) displays:

- **Real-time status**: Green/Red/Yellow badges per check
- **Drill-down**: Click check → see command, output, expected vs actual
- **History**: Timeline of check status across releases
- **Export**: PDF/Markdown report for stakeholders

### 9.2 Report Generation

```typescript
// admin/src/app/(dashboard)/reports/generate/page.tsx
export async function generateReleaseReport(tag: string): Promise<ReleaseReport> {
  const evidence = await loadEvidenceSnapshot(tag);
  const readiness = await buildReadiness(evidence);
  const decision = await getReleaseDecision(tag);
  
  return {
    tag,
    generatedAt: new Date().toISOString(),
    decision,
    readiness,
    evidence: summarizeEvidence(evidence),
    recommendations: buildRecommendations(readiness),
    artifacts: listBuildArtifacts(tag),
  };
}
```

---

## 10. Compliance Mapping

### 10.1 Play Store Requirements

| Play Requirement | Evidence Check |
|------------------|----------------|
| Target API 34+ | `play-target-api` |
| 64-bit support | `flutter-build-aab` (arm64) |
| Privacy policy | `play-privacy` |
| Data safety form | `play-data-safety` |
| Screenshots | `play-screenshots` |
| Feature graphic | `play-feature-graphic` |
| Permissions | `play-permissions` |

### 10.2 GDPR/Privacy

| Requirement | Evidence Check |
|-------------|----------------|
| Data export | `account-deletion` test |
| Right to deletion | `account-deletion` test |
| Consent records | `auth-flows` test |
| Data minimization | `security-deps` + code review |
| DPIA | Documented in release notes |

---

## 11. Continuous Improvement

### 11.1 Evidence Evolution

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | 2026-12-08 | Initial specification for Flutter frontend |
| 1.1 | TBD | Add iOS evidence when supported |
| 1.2 | TBD | Add web evidence if PWA built |

### 11.2 Feedback Loop

- Post-release retrospective reviews evidence quality
- Failed checks without evidence → improve collection
- False positives → refine verification
- New risks → add checks

---

**Document Version**: 1.0
**Status**: Specification Complete
**Next**: Implement evidence collector extensions + Dashboard UI