# Legal and Privacy Readiness Report — Weekend 2.10.1+25

## Scope
Review of existing privacy, terms, safety, child-safety, community and account
deletion documents, their URLs, and the data practices actually implemented.
No legal approval is claimed and no legal identity, address, contact or domain
ownership was invented.

## Checks performed
- Inventoried root and `docs/` policy documents and `docs/pages/*.html`.
- Checked `admin/data/policy.json` for the URLs used by the admin system.
- Compared documented claims with the Flutter/Supabase implementation.
- Verified whether policy URLs are plausibly hosted (per existing evidence in
  `docs/BLOCKER_CLOSURE_REPORT.md`, 2026-12-15).
- Added in-app access to the policy pages.

## Actual results

| Document | Present | Content status |
|---|---|---|
| `docs/pages/privacy.html` | Yes | Effective date and operator are explicit placeholders; contact `privacy@weekend.app` marked "confirm mailbox" |
| `docs/pages/terms.html` | Yes | 18+ eligibility; California law "owner: confirm"; `legal@weekend.app` unverified |
| `docs/pages/delete-account.html` | Yes | Public deletion page; **no form endpoint**, email fallback only |
| `docs/pages/dating-safety.html` | Yes | 18+, blocking, 9 report categories, crisis guidance; `safety@weekend.app` unverified |
| `docs/pages/child-safety.html` | Yes | Underage reporting and standards; contact unverified |
| `docs/pages/community-guidelines.html` | Yes | 10 sections including no minors' photos, no escorts/sugar dating |
| `docs/privacy.md` | Yes | Technical data inventory; explicitly "not legal advice" |
| `docs/terms.md` | Yes | Terms of Service, 18+, California jurisdiction |
| `docs/safety-policy.md`, `docs/child-safety.md` | Yes | Child-safety migration 028 noted as NOT applied/verified on live DB |
| `docs/PRIVACY_AND_COMPLIANCE.md` | Yes | Status **NOT READY**; dead domain, no DPDP substance, partial GDPR, no retention schedule |
| `docs/store-listing.md` | Yes | Stale version 2.8.6 and some unverifiable feature claims |

### URLs
- `weekend.app` is a **parked domain** returning a stub redirect. It is not a
  usable privacy/deletion policy URL and is not used by the release build.
- GitHub Pages URLs under `https://zypherlabs-bit.github.io/Weekend/pages/` were
  verified HTTP 200 on 2026-12-15 per `docs/BLOCKER_CLOSURE_REPORT.md`.
  They are hosted but are **not an owned canonical domain**.
- `lib/config/legal_links.dart` now points only to these verified pages, and
  Settings exposes them in-app (Play requires the privacy and deletion pages
  to be easy to find). No parked-domain link was introduced.

### Implementation cross-check
- Data actually handled: account email/auth metadata, profile and DOB, photos
  in a private bucket, coarse/2-km-grid approximate location, likes/matches,
  messages, device tokens, reports/blocks, support tickets, optional MFA.
- No advertising SDK or analytics SDK declared in `pubspec.yaml`.
- Gemini edge functions process message text and photos for translation,
  verification and suggestions; these should be disclosed in Data Safety.
- Claim in the old store draft that "age is checked on the server" is **not
  verified** on the live project (migration 028 adult floor not applied); the
  corrected store copy only states the app is for adults 18+.
- Claim about "voice intros" was removed: the feature was dead code and no
  RECORD_AUDIO permission is present in the release manifest.
- Jurisdiction inconsistency: `docs/terms.md` specifies California law while
  the app's Safety Centre hardcodes India's emergency number 112. Owner must
  reconcile target markets, jurisdiction and emergency resources.

## Issues discovered
- No verified legal operator identity, registered address, jurisdiction or
  monitored contact mailbox anywhere in the repository.
- All policy pages contain explicit owner-placeholder text.
- Account deletion web resource is not functional beyond an unverified email.
- No documented data-retention schedule; GDPR/DPDP substance incomplete.
- Contact/legal identity inconsistency across documents.

## Fixes completed
- In-app links to the six verified policy pages, including account deletion.
- Regression tests preventing reintroduction of parked-domain links.
- Corrected store copy that removes unverifiable feature/age claims.

## Outstanding blockers
OA-01 (legal identity/contact/domain), OA-02 (functional deletion resource),
OA-07 (child-safety contact + self-certification). Legal review by the owner's
counsel is required; this report is not legal advice.

## Exact next steps
1. Fill operator name, jurisdiction and real monitored mailboxes in all pages
   and `admin/data/policy.json`.
2. Move policies to an owned domain and update `lib/config/legal_links.dart`.
3. Add a working deletion request path on the web page.
4. Reconcile jurisdiction, emergency numbers and target markets.
5. Obtain legal review before publishing the store listing.
