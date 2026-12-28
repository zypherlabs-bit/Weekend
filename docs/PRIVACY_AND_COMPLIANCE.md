# Privacy & Compliance — Weekend

**Date:** 2026-12-14, URL verification 2026-12-15 · **Status: NOT READY for public release.** This document inventories what exists, what is contradicted, and what qualified legal review must still decide. **It is not legal advice and claims no certification.**

**2026-12-15 verification:** the GitHub Pages policy pages under
`https://zypherlabs-bit.github.io/Weekend/pages/` are **live** (HTTP 200):
`privacy.html`, `delete-account.html`, `terms.html`, `dating-safety.html`,
`child-safety.html`, `community-guidelines.html`. The earlier "GitHub Pages
404" claim used the `/docs/...` path; the Pages site is configured with `/docs`
as its root, so `/pages/...` is correct. This closes only the hosting portion
of gap 1 below — the owned `weekend.app` URLs and the legal substance remain
unresolved. Evidence: `docs/BLOCKER_CLOSURE_REPORT.md`.

## What exists in-repo

| Artifact | File | State |
|---|---|---|
| Privacy policy (draft) | `docs/privacy.md` | States it is not legal advice / no compliance claim; retention explicitly undefined ("operators should define a retention policy") |
| Terms of service | `docs/terms.md` | **California governing law / San Francisco courts** — mismatched for an India-based operator serving Indian/EU users; contact `legal@weekend.app` on a parked domain |
| Community / safety / child-safety | `docs/community-guidelines.md`, `docs/safety-policy.md`, `docs/child-safety.md` | Present; child-safety honestly retracts earlier server-enforcement claims (migration 028 adult floor exists in code but its live application is unverified until EXT-01/03) |
| Play data-safety worksheet | `docs/google-play-data-safety.md` | Mostly honest; several claims depend on unverified live state (FCM inert, AI recipients unnamed, location fuzzing) |
| Account deletion policy | (in-app path + edge function) | In-app deletion requires password re-auth (good); **web deletion URL not confirmed published**; retained-data carve-outs not fully listed |

## Hard gaps (block PUBLIC RELEASE GO)

1. **Owned-domain public URLs dead.** `weekend.app` serves a parking stub on `/privacy`, `/terms`, `/safety`. Working (verified HTTP 200) policy URLs exist on GitHub Pages at `/pages/*.html` and in raw markdown, but Google Play expects a stable, owned policy URL; the owner must publish one on a controlled domain or formally accept the Pages URLs. Legal substance gaps below are unchanged.
2. **No DPDP Act (India) substance.** Zero mentions of the Digital Personal Data Protection Act anywhere in docs: no data-fiduciary identity, Data Principal rights (access, correction, erasure, grievance), consent withdrawal mechanics, breach notification to the Board/affected principals, or a grievance officer.
3. **GDPR partial.** Data portability/export is **not implemented** (no export feature in `lib/`), breach-notification process is documented-only. EU-facing claims must not be made until implemented or geo-scoped.
4. **Retention schedule absent.** No per-category periods (messages, location buckets, `crossed_paths_log`, reports, ad events, backups). `privacy.md` itself defers this to operators.
5. **Terms jurisdiction/contact mismatch.** California law + `legal@weekend.app` (parked domain) must be replaced with the actual operator identity, jurisdiction, and working contacts — a legal decision, not an engineering edit.
6. **No in-app policy links.** The app contains no Privacy/Terms links (grep: zero). Play account-deletion and privacy requirements expect discoverable in-app paths.
7. **Age assurance unverified live.** 18+ exists in code (028 DOB trigger + RPC floors; NULL DOB fails closed in RPCs after 046) but live-database application is part of EXT-03 reconciliation. Dating-app Play policy also expects robust UGC reporting/blocking — those exist in code (report/block RPCs, rate-limited) and need staging evidence.

## Engineering-side privacy posture (verified in code)

- Coordinates: never returned by APIs; stored writes rounded to 2 km grid; displayed distances coarse-bucketed; `last_active_at` consent-gated.
- Exact DOB: never leaves the DB except to its owner (046).
- Photos: private bucket, signed URLs (3600 s bearer residual documented), EXIF/GPS stripped on upload re-encode.
- Notifications: message bodies never placed in push payloads (`private` visibility; data payloads carry metadata only).
- Ads: labelled; events server-validated; destination allowlist server-side + HTTPS-only client CTA.
- No analytics/tracker SDKs beyond Firebase (currently unconfigured → inert; data-safety form must match whatever ships).

## Required before PUBLIC RELEASE GO (owner + counsel)

Publish live Privacy/Terms/Safety/Account-Deletion/Data-Retention/Incident-Response documents at owned URLs; add DPDP rights + grievance officer + breach process; decide GDPR scope (implement export or restrict claims); fix Terms jurisdiction/contacts; add in-app policy links; reconcile Play Data Safety form against the shipped binary (especially location precision, FCM status, AI processors); complete account-deletion verification (in-app + web URL) on staging/devices; qualified legal sign-off recorded in `REMEDIATION_TRACKER.md` (EXT-07).
