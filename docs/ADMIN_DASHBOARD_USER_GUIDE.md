# Weekend Release Control Center — User Guide

**Audience:** release owner, administrators, reviewers  
**App:** `admin/` (Next.js), separate from the Weekend Flutter app  
**Decision standard:** evidence, not assertion. A percentage never upgrades a failed check.

---

## 1. Getting started

### Prerequisites
- Node.js 20+ and npm
- An administrator account configured in `admin/.env.local` (never commit this file)

### First-time setup
```bash
cd admin
# 1. Install dependencies
npm install

# 2. Generate admin credentials (scrypt hash + TOTP secret)
npm run admin:create
# Copy the printed values into admin/.env.local
# Example variables:
#   ADMIN_EMAIL=owner@weekend.app
#   ADMIN_SESSION_SECRET=<64+ char random string>
#   ADMIN_PASSWORD_HASH=scrypt$...
#   ADMIN_TOTP_SECRET=<base32 secret>

# 3. Optional: set GitHub token (rate limits) and Supabase read-only probe creds
#   GITHUB_TOKEN=...
#   SUPABASE_URL=...
#   SUPABASE_ANON_KEY=...

# 4. Collect the evidence snapshot
npm run evidence

# 5. Start the dev server
npm run dev
# Open http://localhost:3000 and sign in with your email, password, and TOTP code.
```

### Sign in
Every session requires **email + password + 6-digit TOTP authenticator code**. Sessions are HttpOnly, SameSite=Strict, and expire after 8 hours. Failed logins are rate-limited (5 per 15 minutes, then 15-minute lockout).

---

## 2. Roles and permissions

| Role | Can read | Can verify checks | Can create/update issues | Can start jobs/reports | Can freeze/sign releases |
|------|----------|-------------------|--------------------------|------------------------|--------------------------|
| Viewer | ✅ | ❌ | ❌ | ❌ | ❌ |
| Administrator | ✅ | ✅ | ✅ | ✅ | ❌ |
| Owner | ✅ | ✅ | ✅ | ✅ | ✅ |

Role is set via `ADMIN_ROLE` (or `ADMIN_ACCOUNTS_JSON`) in `.env.local`.

---

## 3. Navigating the dashboard

The sidebar groups pages by purpose:

| Section | Page | What it shows |
|---------|------|---------------|
| Release | Overview | Decision banner, key stats, recommended actions, latest activity |
| Release | Release Readiness | All 26 mandatory checks with evidence, filters, manual verification |
| Evidence | Build History | Published artifact provenance, signing, checksum, GitHub releases/CI |
| Evidence | Test Results | Flutter/Python/Android test results, failure detail, job history |
| Evidence | Security Centre | Secret scan, dependency advisories, manifest, RLS, auth posture |
| Evidence | Backend Health | Live Supabase probes, migration ledger, edge functions |
| Evidence | Google Play Compliance | Policy URLs (body-probed), store assets, declarations checklist |
| Evidence | Performance | Release size trend, artifact comparison, telemetry gaps |
| Operations | Issues & Remediation | Tracked issues + derived findings, status transitions |
| Operations | Audit Reports | Generated reports + download/view |
| Operations | Administrator Settings | Auth status, audit log, release freeze/sign, server jobs |

---

## 4. Reading the release decision

The **Overview** page shows the top-line decision:

- **GO** — all 26 mandatory checks are `PASS`.
- **NO-GO** — one or more mandatory checks are `FAIL`, `BLOCKED`, or `NOT TESTED`.

Evidence coverage is shown as `PASS / total` (e.g. `12 / 26`). This is descriptive only — it never converts a failing check into a GO.

### Status meanings
| Status | Meaning |
|--------|---------|
| PASS | Direct evidence confirms the check. |
| FAIL | Evidence shows the check is not met. |
| BLOCKED | The check cannot be evaluated in this environment (e.g. no credentials, no device). |
| NOT TESTED | No one has executed the check yet. |
| ACCEPTED_RISK | The owner has knowingly accepted the residual risk (manual record). |

---

## 5. Release Readiness (26 checks)

This is the release gate. Each check shows:
- Number, title, category, status
- Assessment summary and failure detail (if any)
- Remediation guidance
- Evidence references (with links where available)
- Whether an owner action is required

### Manual verification
Checks marked "Manual override: Permitted" can be recorded by an administrator/owner:
1. Open the check on the Release Readiness page.
2. Fill in evidence (URL/ticket/artifact path), notes, and status.
3. Click **Record verification**.

Manual records expire after 30 days and are audited. Machine-derived checks **cannot** be manually overridden.

---

## 6. Recording issues and findings

### Derived findings
The dashboard auto-generates findings from failing readiness checks (e.g. privacy policy, signing, tests). These cannot be edited directly — fix the underlying check and re-run evidence.

### Tracked issues
Create a manual issue on the Issues & Remediation page:
1. Choose priority (P0–P3), severity, status, component, assignee.
2. Enter title, description, and reproduction steps.
3. Optionally link a GitHub PR.

Issue statuses: Open → Investigating → Fix in progress → Fixed → Awaiting verification → Verified → Accepted risk. All changes are audited.

---

## 7. Generating reports

From Audit Reports or Administrator Settings, generate a report:

| Type | Contents |
|------|----------|
| Release readiness | Decision, 26 checks, blockers, coverage |
| Security centre | Secret scan, dependencies, manifest, RLS, auth |
| Backend health | Probes, migrations, functions |
| Google Play compliance | Policy URLs, assets, declarations |
| Performance | Release sizes, telemetry gaps |
| Full release audit | Everything above + issues + audit trail |

Reports are rendered from the current evidence snapshot, stored under `admin/.data/reports/` (never committed), and can be viewed or printed to PDF from the browser.

---

## 8. Release freeze and sign (owner only)

### Freeze
An owner can freeze the release to block new release decisions. Provide a reason; the freeze is audited. Lift it with another reason when ready.

### Record a release decision
An owner records GO or NO-GO for a version:
1. Enter the version and type it again to confirm (prevents accidental submission).
2. Write a decision note.
3. Click **Record decision**.

**No Play upload or signing operation is performed.** The dashboard records the decision, version, evidence snapshot timestamp, and check counts — nothing is published or signed by this tool.

---

## 9. Backend health

This page shows what **can** be proven and what cannot:
- If `SUPABASE_URL` + `SUPABASE_ANON_KEY` are set, read-only reachability probes run against the backend.
- An anon key **cannot** prove RLS, storage policies, Realtime, or Edge Function runtime behavior.
- Pending migrations (reported by repo docs) are listed, but their live application must be verified separately with disposable accounts.

To complete backend verification, an owner must supply monitoring credentials and record a live cross-user RLS test.

---

## 10. Google Play compliance

This page probes the configured policy URLs over HTTP and inspects the **body** (not just the status code):
- A parked-domain redirect (e.g. weekend.app returning `/lander`) is recorded as **not a usable privacy policy**.
- Store assets (screenshots, feature graphic, icon) are checked in `docs/screenshots/` and `docs/store-assets/`.
- Firebase/FCM configuration is checked (`google-services.json`, `firebase_options.dart`).

Play Console declarations (data safety, content rating, ads, account deletion) cannot be read from the repository and must be completed manually by the release owner.

---

## 11. Administrator settings

- **Authentication status:** session secret, admin accounts, MFA enforcement (secrets are never displayed).
- **Persistence:** shows the file-based stores under `admin/.data` and a warning that serverless deployments need a database.
- **Audit log:** latest 60 append-only administrative actions (login, logout, verification, issues, jobs, freeze/sign, reports).
- **Server jobs:** start the evidence collector or Flutter/Python test runners from this server.
- **Release freeze/sign:** owner-only release gate controls.

---

## 12. Scripts reference

Run from `admin/`:

| Command | Purpose |
|---------|---------|
| `npm run dev` | Start the development server |
| `npm run build` | Production build |
| `npm run typecheck` | TypeScript strict check |
| `npm run test` | Vitest unit tests |
| `npm run test:e2e` | Playwright E2E tests |
| `npm run verify` | typecheck + test + build |
| `npm run evidence` | Collect the evidence snapshot |
| `npm run evidence:download` | Collect + download the published release AAB |
| `npm run admin:create` | Generate admin credentials for `.env.local` |

---

## 13. Known limitations (honest)

- No public deployment (requires explicit owner approval).
- File-based persistence: fine for one server; not for serverless without a store-layer replacement.
- Live RLS, physical device testing, and Play Console declarations cannot be completed by this tool alone.
- The privacy policy URL (weekend.app/privacy) is currently a parked-domain redirect — the dashboard records FAIL and does not trust the outdated GO claim.
- Two Python security contract tests currently fail; they are surfaced as real failures until resolved.

---

## 14. First recommended admin action

**Publish the real privacy policy and account-deletion page on the production domain.** Until `https://weekend.app/privacy` returns an actual policy (not a parked-domain redirect) and `https://weekend.app/account-deletion` is usable, the release decision must remain **NO-GO**. Record the verified URLs as manual verification on the Release Readiness page once they are live.
