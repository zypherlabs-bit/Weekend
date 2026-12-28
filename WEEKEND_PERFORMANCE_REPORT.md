# Weekend — Performance Report (Phase D)

**Date:** 2026-12-13. Measurements are from this host/emulator; on-device figures are
labelled as emulator-bound (SwiftShader/host-GPU translation is not representative
of physical hardware). No performance claim below is extrapolated to real devices.

## Changes made this sprint (with mechanism)

| Work | Mechanism | Evidence |
|------|-----------|----------|
| Chat pagination | Bounded latest-50 window + cursor pages `(created_at,id)`; single Realtime channel merged by id; subscriptions cancelled on listener exit (was: unbounded history stream + leaked nested subscriptions per conversation emission) | 10 new unit tests (`chat_pagination_test`); MSG-01/02/03 staging PASS; device conversation renders window without loading full history |
| Blocked dialog | Single stored future + explicit refresh (was: future recreated in `build`, refetch loop) | Device-verified unblock flow |
| Image pipeline | (pre-existing, verified) `ImageOptimizer` longest-edge caps + quality tiers + EXIF strip; CachedNetworkImage throughout | `image_optimizer_test` (size reduction, aspect, tiers, bucket budget) all pass in full suite |

## Measured numbers (this environment)

| Metric | Value | Notes |
|--------|-------|-------|
| `flutter analyze` (full) | 43–212 s wall | host-dependent; 0 issues |
| Full `flutter test` (541 tests) | ~2.3 min wall | dominated by image_optimizer encode tests; 541 pass / 36 skip / 0 fail |
| Targeted chat tests (13) | ~3 s | pagination + ChatScreen |
| Emulator cold boot (API 36, 4 GB) | 72 s (swiftshader, no snapshot) – 130 s (first host boot) | host/emulator, not app |
| App splash → Discover (emulator) | ~10–14 s to interactive deck | software rendering + shader compile; NOT device-representative |
| gfxinfo frames (earlier snapshot) | HWUI pipeline, GPU percentile 4950 ms flagged | emulator SwiftShader shader-compile artifact; Flutter missed-vsync counts on emulator are not actionable |
| Debug APK size | ~242 MB | debug symbols/JIT; not a shipping metric |
| Release APK size | **103.9 MB** | tree-shaken icons (98–99% reductions logged) |
| Release AAB size | **83.3 MB** | |
| Admin production build | 22.1 s compile; First Load JS 252 kB (»)shared 103 kB | Next.js route table in build output |

## Not measured (explicit gaps)

- **DevTools timeline / frame-time percentiles on a physical device:** NOT_TESTED
  (no physical device available; emulator GPU translation invalidates frame times).
- **Startup time on hardware, memory footprint (PSS), network request counts:**
  NOT_TESTED on hardware. Emulator `dumpsys meminfo` snapshots exist but are not
  representative and are not reported as results.
- **Load testing against staging:** NOT_TESTED (no load tooling/run configured;
  backend is the shared configured project — load tests there would be irresponsible
  without owner staging).
- **Realtime connection lifecycle under reconnect:** channel cleanup is code-verified
  (onCancel unsubscribe) and MSG-03 proves delivery; forced-disconnect/reconnect
  cycling NOT_TESTED on device.

## Qualitative findings

- Discovery deck capped at 560dp wide on wide screens (pre-existing, re-verified at
  675dp-wide density: no stretch/overflow).
- Provider rebuilds narrowed pre-existing; this sprint's chat change removes the
  full-history stream rebuild cost for long conversations (bounded window).
- Host-GPU emulator degrades after ~15–25 min (GL context 0x501 errors, captures go
  black) and SwiftShader glass-blur sheets stall — both are emulator-environment
  limits documented in the Visual QA report, not app defects.
- `flutter test` skips (36) are environment-gated staging suites, executed separately
  with defines (see Integration Report); their wall time is excluded from the
  default-suite figure above.

**Verdict:** No performance regressions introduced; the one material optimisation
(bounded chat) is verified functionally. Hardware performance certification remains
**NOT_TESTED** pending a physical device — recorded as a release risk, not a pass.

---

# Phase J update (2026-12-13)

- **Runtime performance:** no new measurements were taken this phase. The only
  device execution was an emulator launch smoke test (`sdk_gphone64_x86_64`,
  app installed, `MainActivity` resumed, onboarding rendered) - environment
  evidence, not a hardware performance result.
- **Physical device:** still **NOT_TESTED** (no physical device attached this
  session; the connected target is an emulator).
- **Regression cost:** `flutter analyze` 96 s; full host suite
  543 passed / 36 skipped / 0 failed. The two added tests are a widget test and
  a constant check, with no measurable effect on suite wall time.
- **Backend remediation performance:** the SEC-01 change is a privilege change
  only (no query rewrite); discovery continues to compute distance inside the
  existing SECURITY DEFINER RPCs. F-022 keeps the same query shape and indexes.
- Release artifact sizes for this phase are recorded in
  `WEEKEND_FINAL_CERTIFICATION.md`.

## Phase K measurements (2026-12-13)

- `flutter analyze`: 42.2 s — no issues.
- Full Flutter suite: 543 passed / 36 skipped / 0 failed.
- Admin: typecheck, 9/9 unit tests, production build.
- Release APK: 108,896,671 bytes (~103.9 MiB); release AAB: 87,373,287 bytes
  (~83.3 MiB); version 2.10.0+24.
- Migration 039 is a privilege change only (no query rewrite); 040 keeps the
  same query shape and indexes. No performance regression is expected or
  observed locally.
