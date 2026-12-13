# Existing Feature Inventory

**Inventory date:** 2026-12-09  
**Source of truth:** active imports/routes and current Flutter/Admin code, not historical status claims.

## 1. State and status legend

- **L:** loading indicator/state; **E:** empty state; **R:** error/retry or surfaced failure; **S:** success/result state.
- **Code-present** means the path exists, not that it passed a live backend test.
- **Partial** marks a concrete gap or baseline failure.
- Acceptance criteria below are the required frontend behaviour used for regression review.

## 2. Entry, authentication and security screens

| Screen / route | Purpose and entry | Interactions and integration | States / validation | Acceptance criteria | Baseline |
|---|---|---|---|---|---|
| Splash `/` | Session restore; app initial route | Observes auth redirect; no manual backend action | L spinner; auth success/handoff | Hands off once to onboarding/home without route loops | Code-present |
| Onboarding `/onboarding` | Value proposition; unauthenticated redirect | Slides, Get Started, Sign in, anonymous guest via auth provider | L on auth; R snackbar; S route | Every CTA reaches intended auth/guest flow; no fake account data | Code-present |
| Sign in `/auth` | Returning user; onboarding/protected redirect | Email/password, passkey, forgot password, sign-up link; Auth provider/repository | L submit; R inline/snackbar; S MFA/home; email/password validators | Invalid input stays local; failed auth stays put; valid auth follows MFA/profile guard | Code-present |
| Sign-up wizard `/signup` | Six-step account creation | Email, password, name, DOB, gender, intent; existing signup metadata flow | L submit; R inline; S confirmation/security setup; 18+ and required-field validation | Cannot advance invalid steps; no success navigation on failure | Code-present |
| Confirm email `/confirm-email` | Sign-up continuation | Resend/check continuation via auth provider | L buttons; R snackbar; S next guard | Resend and continuation use real auth state and errors | Code-present |
| Forgot password `/forgot-password` | Request recovery email | Email submission via auth repository | L submit; R/S inline message; email validator | Valid request shows honest result; invalid email does not submit | Code-present |
| Reset password `/reset-password` | Recovery session password update | New/confirm password via Supabase Auth | L submit; R/S snackbar; length/match validators | Recovery guard preserved; mismatches never submit | Code-present |
| MFA challenge `/mfa-challenge` | AAL2 step-up | Six-digit code through auth state | L submit; R inline; S protected destination; format validator and attempt handling | Challenge cannot be bypassed by navigation | Code-present |
| MFA enrollment `/mfa-enrollment` | Manage TOTP | Load factors, enroll, verify, recovery codes, disable | L initial/actions; R inline; S verified state; six-digit validation | Status is server-derived; recovery codes shown only when returned | Code-present |
| Security setup `/security-setup` | Post-signup passkey/app-lock offer | Register passkey or continue; existing passkey service | L action; R/S status; auth required | Unsupported/disabled passkey is honest; continue reaches profile setup | Code-present; live passkey not tested |
| VPN blocked `/vpn-blocked` | Protected-content guard | Security re-check/sign-out path as implemented | L re-check; R safe status; S restore route | Temporary platform failure never falsely clears guard | Code-present |
| Biometric lock gate (wrapper) | Lock protected UI after backgrounding | Device biometric/credential through local service | L check; R actionable message; S unlock | No protected content flashes before unlock | Code-present |

## 3. Primary shell and discovery

| Screen / route | Purpose and entry | Interactions and integration | States / validation | Acceptance criteria | Baseline |
|---|---|---|---|---|---|
| Home `/home` | Five-tab authenticated shell | IndexedStack tabs, initial profile/discovery/matches/plans/location load | Per-tab L/E/R/S; location permission banner | Exactly Discover, Explore, Likes, Chats, Profile; tab state preserved | Widget coverage present |
| Discover (home tab 0) | Swipe discovery | Mode/filter/profile sheet; like/pass/super-like via weekend provider and repositories; ad/impression hooks | E adjust/rediscover; R action restore/snackbar; S next card/match; no explicit distinct initial loader | Each action invokes correct direction exactly once and failed writes restore card | **Partial: 3 action tests fail** |
| Explore `/explore` and home tab 1 | Discovery contexts/previews | Mode chips, radius/preferences, profile/category actions, crossed paths | L/E/R vary by section; S real repository results | Every category/chip performs its stated query/navigation; no fabricated profiles | Code-present; live results not tested |
| Search `/search` | Advanced server-filtered results | Filter sheet/chips, refresh, pagination, explicit widening; search provider/RPC client | L initial/more; E widening actions; R retry; S result list; adult age bounds | Selected result opens that profile; filters map unchanged to existing request | **Partial: result opens `/explore`** |
| Preferred match `/preferred-match` | Discovery preference/search setup | Gender/age/distance/intent/lifestyle filters and search | L initial/search; E results; R inline/retry; S results/save; adult/range validation | Changes invalidate stale results; filters preserve backend vocabulary | Code-present |
| Location permission `/location-permission` | Explain/request location | OS permission and fallback settings | L request; R inline; S granted navigation | Denial/permanent denial is accurate; no coordinates fabricated | Code-present |
| Location settings `/location-settings` | Radius/sharing/travel preferences | Load/save settings and update location through existing clients | L initial/save; R snackbar; S saved state | Controls reflect persisted values and preserve API fields | Code-present |
| Likes `/likes` and home tab 2 | Inbound non-mutual likes | Pagination, refresh, like back, pass, discovery empty action | L initial/more; E discovery CTA; R retry; S list/match | Like-back and pass use same repository path as deck and update list only on valid outcome | Code-present |
| Chats/Matches (home tab 3) | Match list and initiation state | Open conversation, extend/rematch where offered; match data from provider | E Discover CTA; S list/unread/window chips; no distinct initial error | Match opens correct ID; unread/window labels derive only from response | Code-present |
| Chat `/chat/:matchId` | Realtime conversation | Match resolver, send, read, translate/date ideas/icebreakers, extend/rematch, safety | L resolver/send/actions; E no conversation/messages; R restore text/snackbar; S realtime list | Correct match and ownership; non-empty send; failed send restores composer; no fake echo/presence | Code-present; realtime not tested |

## 4. Profile, social and secondary screens

| Screen / route | Purpose and entry | Interactions and integration | States / validation | Acceptance criteria | Baseline |
|---|---|---|---|---|---|
| Profile `/profile` and home tab 4 | Own profile and tools | Edit, photo/viewer, settings, verification, opening moves, visibility, QR, sign out | L photo/actions; R snackbar; S backend-backed badges/profile | Verification/completion reflect real model; all tools open intended surface | Code-present |
| Own-profile viewer `/profile/viewer` | Immersive own photos/details | Horizontal PageView, vertical details, close | L image; E no-photo icon; R image fallback; S gallery; initial index | Correct own profile/photo index and no overflow | Code-present; not a generic other-user viewer |
| Edit profile `/edit-profile` | Initial setup and editing | Fields, interests/prompts/lifestyle/photos, reorder/primary/delete, save | L save/upload; R classified save/photo messages; S refreshed profile; required/DOB/photo validation | No field resets; invalid save blocked; API shape unchanged | Code-present |
| Notifications `/notifications` | Persistent notification centre | Pagination, mark one/all read, typed deep links, refresh/realtime | L initial/more; E refreshable; R retry; S list/read state | Deep links use validated target IDs; unknown types remain informational | Code-present |
| Notification settings `/notification-settings` | Category/channel preferences | Master/category toggles and Android channel settings | L initial/action; R snackbar; S persisted preference | UI matches actual OS and stored state | Code-present |
| Permissions `/permissions` | Location/notifications/camera/mic status | Open OS settings/request supported permissions | L initial/action; R unsupported/denied message; S status | No permission shown granted until platform confirms | Code-present |
| Weekend Plans `/plans` | Social plan list and participation | Create dialog, category/venue/time/description, join/leave; plan provider/repository | E create CTA; S list/join; **missing explicit initial L/R and create outcome** | Required fields validated; pending create stays honest; failures visible/retryable | **Partial** |
| Safety centre `/safety-center` | Blocking/reporting/resources | Block/unblock/report and settings/support links via existing clients | L actions/snapshots; R snackbar/error; S refreshed state | Destructive actions confirmed; no server success fabricated | Code-present |
| QR invite `/qr-invite` | Generate/share referral invitation | Load profile/referral, generate/validate/save/share QR | L generation; R inline/snackbar; S QR/share; payload validation | Existing signing/server validation contract preserved | Code-present |
| QR scanner `/qr-scanner` | Camera scan/redeem | Permission, scan, server validation/redemption | L camera/redeem; R invalid/permission; S success; self-use rejection | Scanner cannot redeem invalid/own invite; camera errors visible | Code-present; camera not tested |
| Open source `/open-source` | Project/repository information and QR | Open/copy/share repository links | R/S snackbar; S content | Links real and actions work; no dead controls | Code-present |

## 5. Dialogs, sheets and embedded components

| Surface | Purpose / interactions | Acceptance criteria |
|---|---|---|
| Settings dialog | Account, biometrics, MFA/passkeys, password, theme, privacy, support, plans, safety, deletion | Every row opens real functionality; deletion requires existing validated password flow; loading does not block unrelated settings |
| Privacy modes dialog | Incognito/snooze/away/travel controls | Existing privacy repository inputs/outputs unchanged; errors surfaced |
| Support dialog | Support ticket submission | Required validation, pending and success/failure states |
| Opening moves dialog | Edit profile opening-move prompts | Slot/prompt limits respected; save outcome visible |
| Verification dialog | Photo verification upload/start | Server-derived status only; progress and errors visible |
| Visibility dialog | Spotlight/photo insights/privacy entry points | No unsupported entitlement or metric fabricated |
| Discovery filter sheet | Mode/radius/preferences | Apply/cancel semantics and valid ranges; preserve RPC filters |
| Profile detail sheet | Selected discovery profile details and actions | Shows selected profile, not current user; safe with no photos; actions map correctly |
| Match celebration | Match result and chat/dismiss actions | Appears only on server-confirmed match; dismiss/chat clear state once |
| Atomic `ProfileViewerSheet` | Unused reusable profile sheet | Currently does not parse; must be repaired before any use |

## 6. Admin feature inventory

The release-control UI has routes for overview, backend health, builds, issues, performance, Play compliance, readiness, reports/report generation, security, settings, tests and login. Its components include shell/navigation, charts, readiness/test explorers, issue management and shared UI primitives.

Baseline admin typecheck, nine unit tests and production build passed. Playwright login/screenshot journeys were **NOT TESTED**. Admin source and shared dependencies are untouched because the same application contains server actions, admin auth, evidence collectors and local data.

## 7. Explicitly unavailable or unverified features

- Remote FCM push, voice-intro recording UI, translate-on-tap completeness and other README roadmap items are not claimed as newly implemented.
- Live Supabase authentication/discovery/messaging/profile/safety/account-deletion integration: **NOT TESTED** without dedicated staging credentials.
- iOS runtime: **NOT TESTED**.
- Small/large Android devices, landscape and alternate API levels: **NOT TESTED** in Phase 1.
- No feature may be marked complete from static presence alone; later reports record executed evidence separately.
