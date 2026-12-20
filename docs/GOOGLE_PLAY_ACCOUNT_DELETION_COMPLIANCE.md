# Google Play Account-Deletion Compliance — Weekend

**Date:** 2026-12-20 · **Overall: IMPLEMENTED — DEPLOYMENT REQUIRED.**
The mechanism satisfies the functional requirements in code; compliance is
not claimable until the page + endpoint are deployed at a stable public URL,
live-verified, and the Data-safety deletion questions are submitted.

Official sources consulted 2026-12-20:
- Account deletion requirements:
  <https://support.google.com/googleplay/android-developer/answer/13327111>
- Target API level (Android 16 / API 36 from 31 Aug 2026):
  <https://support.google.com/googleplay/android-developer/answer/11926878>

## Requirement mapping (official text → implementation)

| Official requirement | Implementation | Evidence | Gap |
|---|---|---|---|
| In-app path to delete account + associated data; prominent (e.g. account settings) | Settings → Delete Account; password + typed DELETE + acknowledgement; server-side execution | `settings_dialog.dart`, `account-deletion` fn | Needs signed rebuild + device test (OA-04/OA-08) |
| Web link resource where users can request deletion **and associated data deletion**, without reinstalling the app | Functional form → `account-deletion-web` (verify → confirm → executed deletion); status check | `docs/pages/delete-account.html`, `deletion-config.js` | **Deploy + publish at stable URL; verify live (OA-02)** |
| Web link functional, pathway prominent/discoverable, references app/developer name as in store listing | Page leads with “Request Account Deletion”, names Weekend + package id | Page validated locally (ids/JS) | Developer name must match final store listing (OA-01) |
| Delete associated user data; retention only for legitimate reasons (security/fraud/regulatory) and **clearly inform users** (privacy/retention policy) | Cascade + storage + auth deletion; limited-retention disclosure in app dialog, page and privacy docs | 047 + both functions; local replay | **Counsel-set period + legal basis + jurisdiction still required (OA-17)** |
| Complete Data deletion questions in Data safety; disclose in-app + web link there | Worksheet/prep exists in repo history; owner submits in Play Console | Owner action | OA-02/OA-14 (submit with live URL) |
| Fulfil requests within a reasonably quick period; tell users what to expect | Synchronous execution on confirm (no queue delay beyond the request itself); lifecycle status visible to requester | Architecture doc | Operational monitoring after deploy (runbook §7) |
| Target API 36 for new apps/updates from 31 Aug 2026 | Manifest targetSdk 36 (verified in prior signed artifacts; source config unchanged) | Prior artifact verification | Rebuild must re-verify (OA-08) |

## Consistency checks

- App dialog, webpage, architecture and privacy docs describe the **same**
  deletion scope and the same limited-retention exception. No copy claims a
  retention period, legal basis, company name, address, support mailbox or
  owned domain that the owner has not supplied — placeholders are explicit
  (`[owner: supply a monitored support email]`, owner-note on the page).
- The parked `weekend.app` domain is **not** used as the deletion resource;
  in-app links point to the verified GitHub Pages copies
  (`legal_links.dart` + regression test). Before submission the owner must
  either keep that stable Pages URL or move to an owned domain and update
  `legal_links.dart` + `deletion-config.js` + Play Console together (OA-01).

## What “compliant” still requires (owner actions)

1. OA-02: apply 047, deploy both functions, publish the page, enter the
   verified live URL in Play Console Data safety + store listing.
2. OA-17: counsel-approved retention periods/legal basis published in the
   privacy policy and deletion page.
3. OA-01: legal operator name + monitored support/privacy/legal/safety
   mailboxes (page currently shows an explicit placeholder).
4. OA-04/OA-05/OA-06: physical-device test, reviewer account, current
   screenshots; OA-08: rebuild/sign `2.10.1+25` (or next code) and re-verify
   targetSdk 36 in the artifact.

Until 1–4 are done, weekend must be reported as **not yet compliant** for
submission — a static page or a local-only build is explicitly insufficient
under the official requirements above.
