# Frontend Monitoring Integration for Admin Dashboard

**Project**: Weekend Complete Frontend Replacement
**Date**: 2026-12-08
**Version**: 1.0

---

## 1. Overview

This document specifies how the new Weekend Flutter frontend integrates with the existing Weekend Release Control Center (admin dashboard) for operational monitoring, release evidence collection, and production health observability.

**Principle**: The admin dashboard remains a separate Next.js application. The Flutter app emits structured telemetry and build evidence that the dashboard collects and displays. No shared code, no embedded admin credentials in the mobile app.

---

## 2. Evidence Collection Extensions

### 2.1 New Evidence Sources (Flutter Frontend)

The existing `admin/scripts/collect-evidence.mjs` must be extended to collect:

#### Flutter Build Artifacts
```javascript
// In collect-evidence.mjs - new section
async function collectFlutterEvidence() {
  return {
    // Build artifacts
    flutter: {
      // AAB verification
      aab: await verifyAAB('build/app/outputs/bundle/release/app-release.aab'),
      
      // APK verification (debug + release)
      apk: {
        debug: await verifyAPK('build/app/outputs/apk/debug/app-debug.apk'),
        release: await verifyAPK('build/app/outputs/apk/release/app-release.apk'),
      },
      
      // Signing certificate
      signingCert: await extractSigningCert('build/app/outputs/bundle/release/app-release.aab'),
      
      // 16KB page size compatibility
      pageSize16KB: await check16KBPageSize('build/app/outputs/bundle/release/app-release.aab'),
      
      // Bundle size analysis
      bundleSize: await analyzeBundleSize('build/app/outputs/bundle/release/app-release.aab'),
      
      // Flutter version
      flutterVersion: await getFlutterVersion(),
      
      // Dart version
      dartVersion: await getDartVersion(),
    },
  };
}
```

#### Flutter Test Results
```javascript
async function collectFlutterTestEvidence() {
  const results = {};
  
  // Unit tests
  results.unit = await runCommand('flutter test --reporter=json --coverage');
  
  // Widget tests
  results.widget = await runCommand('flutter test --reporter=json test/widget_test.dart');
  
  // Integration tests (if staging available)
  results.integration = await runCommand('flutter test integration_test/ --reporter=json');
  
  // Static analysis
  results.analysis = await runCommand('flutter analyze --format=json');
  
  // Dependency audit
  results.deps = await runCommand('flutter pub outdated --format=json');
  
  return results;
}
```

#### Device Testing Evidence
```javascript
async function collectDeviceTestEvidence() {
  // Firebase Test Lab results
  const testLab = await fetchFirebaseTestLabResults();
  
  // Local device matrix (if run)
  const localMatrix = await runDeviceMatrix([
    'pixel_7_api_34',      // Standard
    'pixel_7_pro_api_34',  // Large
    'pixel_6a_api_33',     // Compact
    'pixel_tablet_api_34', // Tablet
  ]);
  
  return { testLab, localMatrix };
}
```

#### Performance Benchmarks
```javascript
async function collectPerformanceEvidence() {
  return {
    launchTime: await measureAppLaunchTime(),
    swipeLatency: await measureSwipeLatency(),
    imageLoadTime: await measureImageLoadTime(),
    messageSendLatency: await measureMessageSendLatency(),
    memoryUsage: await measureMemoryUsage(),
    batteryImpact: await measureBatteryImpact(),
  };
}
```

### 2.2 Evidence Schema Extensions

Add to `admin/src/lib/types.ts`:

```typescript
interface FlutterEvidence {
  build: {
    aab: ArtifactVerification;
    apk: { debug: ArtifactVerification; release: ArtifactVerification };
    signingCert: SigningCertificate;
    pageSize16KB: boolean;
    bundleSize: BundleSizeAnalysis;
    flutterVersion: string;
    dartVersion: string;
  };
  tests: {
    unit: TestResult;
    widget: TestResult;
    integration: TestResult;
    analysis: AnalysisResult;
    deps: DependencyAudit;
  };
  devices: {
    testLab: TestLabResult;
    localMatrix: DeviceMatrixResult;
  };
  performance: {
    launchTimeMs: number;
    swipeLatencyMs: number;
    imageLoadMs: { blurhash: number; thumbnail: number; full: number };
    messageSendLatencyMs: number;
    memoryMB: number;
    batteryPercentPerHour: number;
  };
  accessibility: {
    contrastRatio: number;
    textScalingSupport: boolean;
    screenReaderLabels: boolean;
    reducedMotionRespected: boolean;
  };
}
```

---

## 3. Dashboard UI Extensions

### 3.1 New Dashboard Sections

#### Frontend Quality Tab (`/frontend-quality`)

```
┌─────────────────────────────────────────────────────────────────┐
│  Frontend Quality                                        [v2.9.3]│
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────────┐ ┌─────────────────┐ ┌─────────────────┐   │
│  │ Build Status    │ │ Test Coverage   │ │ Static Analysis │   │
│  │ AAB: ✓ Verified │ │ Unit: 94%       │ │ flutter analyze │   │
│  │ APK: ✓ Verified │ │ Widget: 87%     │ │ 0 issues        │   │
│  │ Signing: ✓ Valid│ │ Integration: 12 │ │                 │   │
│  │ 16KB Pages: ✓   │ │ E2E: 7/7 pass   │ │                 │   │
│  └─────────────────┘ └─────────────────┘ └─────────────────┘   │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ Performance Benchmarks                                   │   │
│  │ ┌────────────────┬──────────┬──────────┬────────────┐   │   │
│  │ │ Metric         │ Target   │ Actual   │ Status     │   │   │
│  │ ├────────────────┼──────────┼──────────┼────────────┤   │   │
│  │ │ App Launch     │ <2000ms  │ 1,847ms  │ ✓ PASS     │   │   │
│  │ │ First Frame    │ <500ms   │ 423ms    │ ✓ PASS     │   │   │
│  │ │ Swipe Latency  │ <16ms    │ 12ms     │ ✓ PASS     │   │   │
│  │ │ Image (thumb)  │ <300ms   │ 287ms    │ ✓ PASS     │   │   │
│  │ │ Image (full)   │ <1000ms  │ 892ms    │ ✓ PASS     │   │   │
│  │ │ Message Send   │ <1000ms  │ 634ms    │ ✓ PASS     │   │   │
│  │ │ Memory (steady)│ <150MB   │ 134MB    │ ✓ PASS     │   │   │
│  │ │ Battery/hr     │ <5%      │ 4.2%     │ ✓ PASS     │   │   │
│  │ └────────────────┴──────────┴──────────┴────────────┘   │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ Device Compatibility Matrix                              │   │
│  │ ┌──────────┬────────┬────────┬────────┬────────┐        │   │
│  │ │ Device   │ Launch │ Swipe  │ Images │ Memory │        │   │
│  │ ├──────────┼────────┼────────┼────────┼────────┤        │   │
│  │ │ Compact  │ ✓      │ ✓      │ ✓      │ ✓      │        │   │
│  │ │ Standard │ ✓      │ ✓      │ ✓      │ ✓      │        │   │
│  │ │ Large    │ ✓      │ ✓      │ ✓      │ ✓      │        │   │
│  │ │ Tablet   │ ✓      │ ✓      │ ✓      │ ✓      │        │   │
│  │ │ Foldable │ ✓      │ ✓      │ ✓      │ ✓      │        │   │
│  │ └──────────┴────────┴────────┴────────┴────────┘        │   │
│  └─────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

#### Accessibility Audit Tab (`/accessibility`)

```
┌─────────────────────────────────────────────────────────────────┐
│  Accessibility Audit                                    [v2.9.3]│
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ WCAG 2.1 AA Compliance                                   │   │
│  │ ┌────────────────────┬──────────┬──────────┬──────────┐  │   │
│  │ │ Criterion          │ Target   │ Actual   │ Status   │  │   │
│  │ ├────────────────────┼──────────┼──────────┼──────────┤  │   │
│  │ │ Contrast (text)    │ 4.5:1    │ 5.2:1    │ ✓ PASS   │  │   │
│  │ │ Contrast (large)   │ 3:1      │ 4.1:1    │ ✓ PASS   │  │   │
│  │ │ Contrast (UI)      │ 3:1      │ 3.8:1    │ ✓ PASS   │  │   │
│  │ │ Text Scaling 200%  │ No overflow│ Verified │ ✓ PASS   │  │   │
│  │ │ Screen Reader      │ 100%     │ 100%     │ ✓ PASS   │  │   │
│  │ │ Focus Visible      │ 100%     │ 100%     │ ✓ PASS   │  │   │
│  │ │ Reduced Motion     │ Respected│ Verified │ ✓ PASS   │  │   │
│  │ │ Touch Targets      │ 48dp     │ 52dp min │ ✓ PASS   │  │   │
│  │ └────────────────────┴──────────┴──────────┴──────────┘  │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ Screen-by-Screen Coverage                                │   │
│  │ [All 43 screens: ✓ Labels, ✓ Contrast, ✓ Scaling,      │   │
│  │  ✓ Motion, ✓ RTL, ✓ Focus, ✓ Live Regions]              │   │
│  └─────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

### 3.2 Enhanced Overview Dashboard

Add to existing overview (`admin/src/app/(dashboard)/page.tsx`):

```tsx
// New StatCards in the grid
<StatCard
  label="Flutter Tests"
  value={`${flutterTests.passed}/${flutterTests.total}`}
  sub={`${flutterTests.failed} failed · ${flutterTests.coverage}% coverage`}
  tone={flutterTests.failed === 0 ? 'success' : 'danger'}
  icon={<FlaskConical size={17} />}
  href="/frontend-quality"
/>

<StatCard
  label="Performance"
  value={perfAllPass ? 'All Pass' : 'Issues'}
  sub={`Launch ${perf.launch}ms · Swipe ${perf.swipe}ms · Images ${perf.thumb}ms`}
  tone={perfAllPass ? 'success' : 'warning'}
  icon={<Activity size={17} />}
  href="/frontend-quality"
/>

<StatCard
  label="Accessibility"
  value={a11yAllPass ? 'WCAG AA' : 'Issues'}
  sub={`${a11yScreensPassed}/43 screens compliant`}
  tone={a11yAllPass ? 'success' : 'danger'}
  icon={<Accessibility size={17} />}
  href="/accessibility"
/>

<StatCard
  label="Device Matrix"
  value={`${deviceMatrixPassed}/5`}
  sub={`${deviceMatrixFailed} failed · ${deviceMatrixSkipped} skipped`}
  tone={deviceMatrixFailed === 0 ? 'success' : 'warning'}
  icon={<Smartphone size={17} />}
  href="/frontend-quality"
/>
```

---

## 4. Release Readiness Checks (New)

Add 8 new mandatory checks to `admin/src/lib/readiness.ts`:

```typescript
// Frontend-specific readiness checks
const frontendChecks: ReadinessCheck[] = [
  {
    id: 'flutter-build-aab',
    category: 'Frontend',
    name: 'Flutter AAB builds successfully',
    description: 'Release AAB compiles without errors',
    evidence: 'flutter build appbundle --release',
    required: true,
  },
  {
    id: 'flutter-build-apk',
    category: 'Frontend',
    name: 'Flutter APK builds successfully',
    description: 'Release APK compiles and installs',
    evidence: 'flutter build apk --release',
    required: true,
  },
  {
    id: 'flutter-16kb-pages',
    category: 'Frontend',
    name: '16KB page size compatible',
    description: 'AAB supports 16KB page size (Android 14+)',
    evidence: 'bundletool page-size check',
    required: true,
  },
  {
    id: 'flutter-signing',
    category: 'Frontend',
    name: 'Release signing verified',
    description: 'AAB signed with production keystore, cert matches Play Console',
    evidence: 'apksigner verify + cert SHA-256 match',
    required: true,
  },
  {
    id: 'flutter-tests-unit',
    category: 'Frontend',
    name: 'Unit tests pass',
    description: 'All unit tests pass with >90% coverage',
    evidence: 'flutter test --coverage',
    required: true,
  },
  {
    id: 'flutter-tests-widget',
    category: 'Frontend',
    name: 'Widget tests pass',
    description: 'All widget tests pass',
    evidence: 'flutter test test/widget_test.dart',
    required: true,
  },
  {
    id: 'flutter-tests-integration',
    category: 'Frontend',
    name: 'Integration tests pass',
    description: 'All staging integration tests pass',
    evidence: 'flutter test integration_test/',
    required: true,
  },
  {
    id: 'flutter-analyze',
    category: 'Frontend',
    name: 'Static analysis clean',
    description: 'flutter analyze returns zero issues',
    evidence: 'flutter analyze',
    required: true,
  },
  {
    id: 'flutter-performance',
    category: 'Frontend',
    name: 'Performance benchmarks met',
    description: 'Launch <2s, Swipe <16ms, Images <500ms/1s, Memory <150MB',
    evidence: 'Performance test suite results',
    required: true,
  },
  {
    id: 'flutter-accessibility',
    category: 'Frontend',
    name: 'Accessibility audit passed',
    description: 'WCAG 2.1 AA compliance across all screens',
    evidence: 'Automated a11y test + manual audit',
    required: true,
  },
  {
    id: 'flutter-device-matrix',
    category: 'Frontend',
    name: 'Device compatibility verified',
    description: 'Tested on Compact, Standard, Large, Tablet, Foldable',
    evidence: 'Firebase Test Lab + local matrix results',
    required: true,
  },
];
```

---

## 5. Real-Time Health Monitoring

### 5.1 Frontend Health Endpoints

The Flutter app should expose health metrics via existing analytics pipeline:

```dart
// In analytics service - periodic health report
class HealthReporter {
  static const Duration reportInterval = Duration(minutes: 5);
  
  static Future<void> reportHealth() async {
    final metrics = HealthMetrics(
      timestamp: DateTime.now(),
      appVersion: packageInfo.version,
      buildNumber: packageInfo.buildNumber,
      sessionId: analytics.sessionId,
      userId: SupabaseConfig.currentUserId,
      
      // Performance
      launchTimeMs: PerformanceMetrics.launchTime,
      avgFrameBuildMs: PerformanceMetrics.avgFrameBuild,
      jankFrames: PerformanceMetrics.jankCount,
      
      // Network
      apiLatencyP50: NetworkMetrics.latencyP50,
      apiLatencyP95: NetworkMetrics.latencyP95,
      apiErrorRate: NetworkMetrics.errorRate,
      
      // Features
      activeUsers: 1, // This instance
      discoveryRequests: FeatureMetrics.discoveryCount,
      messagesSent: FeatureMetrics.messagesSent,
      matchesCreated: FeatureMetrics.matchesCreated,
      
      // Errors
      crashCount: CrashMetrics.sessionCrashes,
      anrCount: CrashMetrics.sessionANRs,
      unhandledErrors: CrashMetrics.unhandledErrors,
    );
    
    await analytics.sendEvent('health_report', metrics.toJson());
  }
}
```

### 5.2 Dashboard Health Probes

Extend `admin/src/lib/evidence.ts` backend probes:

```typescript
// New probe: Frontend Health
async function probeFrontendHealth(): Promise<ProbeResult> {
  // Query analytics backend for recent health reports
  const reports = await queryAnalytics({
    event: 'health_report',
    since: '5 minutes ago',
    limit: 100,
  });
  
  if (reports.length === 0) {
    return { status: 'BLOCKED', detail: 'No health reports received' };
  }
  
  const avgLaunch = mean(reports.map(r => r.launchTimeMs));
  const avgErrorRate = mean(reports.map(r => r.apiErrorRate));
  const crashRate = reports.filter(r => r.crashCount > 0).length / reports.length;
  
  return {
    status: avgLaunch < 2000 && avgErrorRate < 0.01 && crashRate < 0.001
      ? 'PASS'
      : 'FAIL',
    detail: `Launch: ${avgLaunch.toFixed(0)}ms · Error rate: ${(avgErrorRate*100).toFixed(2)}% · Crash rate: ${(crashRate*100).toFixed(2)}%`,
  };
}
```

---

## 6. Product Health Metrics (Frontend-Sourced)

### 6.1 Metrics to Collect

| Metric | Source | Frequency | Dashboard Display |
|--------|--------|-----------|-------------------|
| Daily Active Users | Analytics `session_start` | Daily | DAU/WAU/MAU trend |
| Session Length | Analytics `session_end` | Per session | Avg, median, p95 |
| Screens per Session | Analytics `screen_view` | Per session | Distribution |
| Discovery Sessions | `discovery_session_started` | Per event | Daily count |
| Profiles Viewed | `profile_viewed` | Per event | Per session avg |
| Swipe Actions | `swipe_action` | Per event | L/R/Super ratio |
| Matches Created | `match_created` | Per event | Daily, per user |
| Messages Sent | `message_sent` | Per event | Daily, per conversation |
| Message Types | `message_sent(type)` | Per event | Text/Voice/Photo % |
| Translations Used | `message_translated` | Per event | Daily, language pairs |
| Voice Messages | `message_sent(type: voice)` | Per event | Daily, avg duration |
| Photo Messages | `message_sent(type: photo)` | Per event | Daily |
| Likes Received | `likes_loaded` | Per screen view | Daily |
| Profile Completion | `profile_edit_completed` | Per event | Avg completion % |
| Verification Rate | `verification_completed` | Per event | Photo/Video % |
| Block Actions | `user_blocked` | Per event | Daily |
| Report Actions | `user_reported` | Per event | Daily |
| Plan Creation | `plan_created` | Per event | Daily, by category |
| Plan Participation | `plan_joined` | Per event | Daily |
| Crossed Paths Views | `crossed_paths_viewed` | Per event | Daily |
| Settings Changes | `*_changed` events | Per event | By category |
| Theme Preference | `theme_changed` | Per event | Distribution |
| Crash-Free Sessions | `health_report(crashCount:0)` | Per report | % |
| ANR-Free Sessions | `health_report(anrCount:0)` | Per report | % |

### 6.2 Dashboard Visualization

Add to `/performance` page:

```tsx
<ProductMetricsSection
  title="Product Health (Frontend)"
  metrics={[
    { label: 'DAU', value: product.dau, trend: product.dauTrend },
    { label: 'Avg Session', value: `${product.avgSessionMin}min`, trend: product.sessionTrend },
    { label: 'Matches/Day', value: product.matchesPerDay, trend: product.matchTrend },
    { label: 'Messages/Day', value: product.messagesPerDay, trend: product.msgTrend },
    { label: 'Translation Usage', value: `${product.translationPct}%`, trend: product.transTrend },
    { label: 'Voice Messages', value: `${product.voicePct}%`, trend: product.voiceTrend },
    { label: 'Profile Completion', value: `${product.avgCompletion}%`, trend: product.compTrend },
    { label: 'Verification Rate', value: `${product.verificationRate}%`, trend: product.verTrend },
    { label: 'Crash-Free', value: `${product.crashFree}%`, target: '>99.5%' },
    { label: 'ANR-Free', value: `${product.anrFree}%`, target: '>99.9%' },
  ]}
/>
```

---

## 7. Security & Privacy

### 7.1 Data Collection Principles

- **No PII in analytics**: User IDs hashed, no emails, names, coordinates
- **Aggregation only**: Dashboard shows aggregates, never individual users
- **Opt-out respected**: `user_settings.analytics_opt_out` honored
- **Retention**: Raw events 30 days, aggregates 1 year
- **Encryption**: TLS 1.3 in transit, encrypted at rest

### 7.2 Admin Dashboard Access Control

- **Frontend metrics**: Visible to Owner, Admin, Viewer
- **Individual user data**: NEVER visible in dashboard
- **PII redaction**: Automatic in all exports
- **Audit log**: All dashboard access logged

---

## 8. Implementation Checklist

### 8.1 Flutter App Changes

- [ ] Add `HealthReporter` service
- [ ] Instrument all analytics events per Section 6.1
- [ ] Add performance monitoring (frame timing, launch time)
- [ ] Add network monitoring (latency, errors)
- [ ] Add crash/ANR reporting (Firebase Crashlytics)
- [ ] Respect `analytics_opt_out` setting
- [ ] Verify no PII in events

### 8.2 Admin Dashboard Changes

- [ ] Extend `collect-evidence.mjs` with Flutter evidence
- [ ] Add `FlutterEvidence` types
- [ ] Create `/frontend-quality` page
- [ ] Create `/accessibility` page
- [ ] Add 11 new readiness checks
- [ ] Add frontend health probe
- [ ] Add product health metrics to `/performance`
- [ ] Update overview with Flutter StatCards

### 8.3 CI/CD Integration

- [ ] Flutter build step in release workflow
- [ ] Flutter test steps (unit, widget, integration)
- [ ] Flutter analyze step
- [ ] Performance benchmark step
- [ ] Device test step (Firebase Test Lab)
- [ ] Evidence collection step
- [ ] AAB verification step

### 8.4 Documentation

- [ ] Update `ADMIN_DASHBOARD_ARCHITECTURE.md`
- [ ] Update `ADMIN_DASHBOARD_USER_GUIDE.md`
- [ ] Create `ADMIN_RELEASE_EVIDENCE_SPECIFICATION.md`

---

## 9. Rollout Plan

| Phase | Action | Owner | Timeline |
|-------|--------|-------|----------|
| 1 | Flutter analytics instrumentation | Frontend Team | Week 1-2 |
| 2 | Admin evidence collector extensions | Backend Team | Week 1-2 |
| 3 | Dashboard UI extensions | Frontend Team | Week 2-3 |
| 4 | Readiness checks integration | Backend Team | Week 2-3 |
| 5 | CI/CD pipeline updates | DevOps | Week 3 |
| 6 | Staging validation | QA | Week 4 |
| 7 | Production rollout | All | Week 5 |

---

**Document Version**: 1.0
**Status**: Specification Complete
**Next**: Implement Flutter analytics + Admin dashboard extensions