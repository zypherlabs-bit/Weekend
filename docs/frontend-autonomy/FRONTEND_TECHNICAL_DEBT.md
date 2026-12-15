# Frontend Technical Debt Register

**Baseline date:** 2026-12-09  
**Classification:** all items are pre-existing unless a later remediation entry explicitly says otherwise.

## Severity legend

- **Critical:** build/launch/security blocker.
- **High:** primary interaction or important feature broken.
- **Medium:** incomplete state behaviour, structural regression risk or meaningful UI defect.
- **Low:** maintainability/polish issue.
- **Infrastructure:** verification cannot be completed without an external system.

## Open defects and debt

| ID | Severity | Area | Evidence | Required frontend correction / disposition |
|---|---|---|---|---|
| TD-001 | Critical | Atomic profile viewer | `flutter analyze`: 24 errors rooted at `lib/core/widgets/molecules/profile_viewer_sheet.dart:156`; malformed `Expanded`/closing brackets | Repair widget structure, clamp empty-photo index safely, format and add widget coverage |
| TD-002 | High | Discovery actions | `test/discover_deck_test.dart` three failures; `swipe_deck.dart:333-339` starts animation twice and waits before callback | Make action callback/animation transaction deterministic; preserve restore-on-failure and test all three actions |
| TD-003 | High | Search result navigation | `lib/features/discovery/search_screen.dart:193-196` opens `/explore` instead of selected profile | Open a real selected-profile detail surface using existing data/repository; add regression test |
| TD-004 | Medium | Plans async UX | `plans_screen.dart` has empty/list only, no explicit load/error; create closes immediately after fire-and-forget and validates title only | Add truthful pending/success/failure feedback and field validation without changing plan API |
| TD-005 | Medium | CI | `.github/workflows/ci.yml:50` invokes unsupported `flutter format` | Replace with `dart format --output=none --set-exit-if-changed`; enforce lockfile |
| TD-006 | Medium | Formatting | Baseline check reports 43 files requiring formatting | Format only after parse repair; review resulting diff and rerun all tests |
| TD-007 | Low | Analyzer hygiene | 25 warnings: unused imports/locals in atomic widgets, v2 router and tests | Remove dead imports/variables; no behavioural rewrites |
| TD-008 | Medium | Duplicate navigation | `app_router_v2.dart` is inactive, duplicates active provider/routes and `/plans` | Document as inactive; do not activate. Remove only in a separately reviewed migration |
| TD-009 | Medium | Duplicate components | `lib/widgets/` production system and `lib/core/widgets/` atomic tree overlap; broken atomic sheet has no production call site | Keep one canonical path per new fix; avoid a third implementation and plan incremental consolidation |
| TD-010 | Medium | State coverage | Matches/Plans primarily infer state from empty lists; initial loading/failure can be indistinguishable from no data | Expose/use real provider state where available; do not fabricate errors or data |
| TD-011 | Medium | Theme consistency | Existing audit and source show raw red/green/white values in auth/chat/discovery/edit-profile/QR | Replace non-brand semantic colours with theme/scheme tokens; preserve photo scrims and brand gradients |
| TD-012 | Low | Source encoding | `home_screen.dart:326` displays a mojibake em dash in a comment | Correct comment encoding when touching file; no runtime claim |
| TD-013 | High (security debt) | Admin dependencies | `npm audit`: critical Vitest/tinypool; high adm-zip/zod/postcss; moderate Next/mocker | Blocked by mixed admin client/server ownership and major upgrades. Report separately; no blind `audit fix --force` |
| TD-014 | Infrastructure | Live integration | 36 staging tests skipped because staging dart-defines are absent | Owner must provision dedicated staging and test accounts. Never substitute production |
| TD-015 | Infrastructure | Device coverage | One local API 36 AVD; no cloud device connection or small/standard/large matrix yet | Execute available local device honestly; document untested sizes/API levels or configure additional local AVDs |
| TD-016 | Medium | Documentation drift | Existing docs variously claim Next 14/React 18, six tabs, unexposed Plans or generic other-user viewer, conflicting with current code | New reports use code evidence; avoid treating old reports as verification |
| TD-017 | Medium | Profile viewer contract | `/profile/viewer` reads `currentUser`, while some docs describe generic other-user viewing | Do not route search results to this own-profile screen; use a selected-profile sheet or explicitly refactor with tests |
| TD-018 | Low | Disabled/inactive UI | Atomic `chat_composer.dart` contains an always-null attachment action; legacy audits mention disabled call UI | Hide unsupported actions in adopted components; do not imply unavailable features |
| TD-019 | Medium | Test gaps | Existing broad suite still lacks end-to-end proof for search opening, plans async outcomes, small-screen overflow and visual states | Add focused widget/device tests and screenshot evidence |
| TD-020 | Low | Dependency drift | 125 Flutter packages have newer versions incompatible with constraints | Do not mass-upgrade during defect remediation; assess security separately |

## Remediation constraints

1. TD-001 and TD-002 are baseline blockers and take priority.
2. No fix may change Supabase requests, responses, RPCs, authentication or records.
3. Tests may be corrected only when the test itself is demonstrably wrong; interaction behaviour must not be weakened to obtain a pass.
4. Maximum three correction attempts per defect, then escalate with logs.
5. Admin dependency findings remain a release blocker for the admin application until their mixed ownership is resolved; they are not silently ignored.
6. Any unexecuted device, staging, vision or Playwright check remains `NOT TESTED`.

## Closed items

None yet. Closure requires command/test evidence in `FRONTEND_TEST_REPORT.md` and independent review.
