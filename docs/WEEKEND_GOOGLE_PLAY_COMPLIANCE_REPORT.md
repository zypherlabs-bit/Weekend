# Weekend Google Play Compliance Report

**Branch:** `release/weekend-production-go`
**Commit:** `e3a404ef88d5b1a20c3b7f65267e3bbb5d4e9c2d`
**Date:** Tue Dec 08 2026
**Application ID:** `com.zypherlabs.weekend`
**Version:** 2.9.1+21

## 1. Review basis

Fresh review against current Google Play requirements (official documentation). Does not rely on outdated internal checklists. Declarations drafted here are based on the actual application implementation; none have been submitted to Play Console (submission requires owner approval).

## 2. Policy compliance matrix

| Requirement | Status | Evidence / notes | Action required |
|-------------|--------|------------------|-----------------|
| Target API level (Android 14/15+) | PASS | targetSdk 36, compileSdk 36 | None |
| App Bundle (AAB) | PASS | `release/Weekend-v2.9.1-release.aab` built and validated | None |
| Application signing | PASS | Production certificate; fingerprint `15b2f91a...2594` | Provide production key.properties for upload |
| 64-bit native support | PASS | arm64-v8a + x86_64 + armeabi-v7a | None |
| Privacy policy | NOT_VERIFIED | Public privacy URL must render actual Weekend policy over HTTPS, mobile-readable, with contact, data collection, third-party services, retention/deletion | Confirm public privacy URL (BLK-005) |
| Terms of Service | NOT_VERIFIED | Genuine public ToS page required | Confirm public ToS URL |
| Data Safety | NOT_VERIFIED | Must reflect actual collection (profile, location, auth, messaging) | Complete Data Safety form |
| Account deletion | NOT_EXECUTED | In-app deletion exists; end-to-end verification blocked (no staging) | Verify on staging (BLK-006); confirm public deletion URL |
| Child safety & 18+ dating | PARTIAL | 18+ enforced server-side (search_profiles filter, updateDateOfBirth, migration 028); frontend-only DOB check not sufficient alone | Live age-enforcement test blocked (BLK-001) |
| User-generated content moderation | PARTIAL | Reporting (`submit_report`) and blocking (`blocks`) implemented server-side; not live-tested | Live test blocked (BLK-001/BLK-007) |
| User reporting | PARTIAL | `submit_report` RPC, rate-limited, de-duplicated | Live test blocked |
| User blocking | PARTIAL | `blocks` INSERT; blocked-user exclusion in discovery/likes/messaging | Live test blocked |
| App access instructions | NOT_VERIFIED | Required for Play Console (login/access details for review) | Draft access instructions |
| Permissions | PASS | Minimal runtime permissions declared; no storage permissions | None |
| Advertising declarations | PARTIAL | Ad service (`serve-ad`) with server-validated delivery, 120s timer; declare if ads shown | Confirm ad status for listing |
| Content rating | NOT_VERIFIED | Dating app — likely "High maturity" / 18+; complete rating questionnaire | Complete content rating |
| Store listing | NOT_VERIFIED | Screenshots, description, category | Prepare listing |
| Country availability | NOT_VERIFIED | Select distribution countries | Confirm availability |

## 3. Dating-specific requirements (Google Play)

| Requirement | Status | Notes |
|-------------|--------|-------|
| Age restriction (18+) | PARTIAL | Server-side enforcement exists; live verification blocked |
| User reporting | PARTIAL | Implemented; live test blocked |
| User blocking | PARTIAL | Implemented; live test blocked |
| Safety resources / guidance | NOT_VERIFIED | Dating Safety Guidelines / Child Safety Standards page required |
| Photo moderation | PARTIAL | Moderation status tracked; live test blocked |

## 4. Privacy policy — parked-domain issue

Prior policy pointed at a parked domain (`weekend.app`) with no assetlinks.json (also broke passkeys). Policy pages were moved to GitHub Pages. **Final confirmation pending:** verify the public privacy URL renders the actual Weekend privacy policy over HTTPS, is mobile-readable, identifies the app and responsible entity, describes data collection/third-party services/retention/deletion, and provides a contact channel. (BLK-005)

HTTP 200 alone is insufficient; rendered page content must be inspected.

## 5. Play Console declarations (drafted, NOT submitted)

| Declaration | Draft answer | Submitted? |
|-------------|--------------|------------|
| App content | Dating/social discovery; user-generated content | No |
| Target audience | Adults 18+ | No |
| Age rating | To be determined via content-rating questionnaire | No |
| Data Safety | Profile data, location (nearby discovery), auth credentials, messages | No |
| Privacy policy URL | Pending public URL confirmation | No |
| Account deletion URL | Pending public URL confirmation | No |
| Permissions | Internet, network state, camera, location, notifications, audio, biometric | No |
| Advertising | Ad serving via `serve-ad` Edge Function | No |
| App access | Login credentials for review account | No |
| User-generated content | Yes (profiles, photos, messages) | No |
| Child safety | Not for children; 18+ | No |

**Declarations NOT submitted.** Owner approval required before any Play Console submission.

## 6. Conclusion

Technical configuration (target API, AAB, signing, 64-bit, permissions, minification, cleartext disabled, backup disabled) is production-compliant. Policy-facing items (privacy policy, terms, Data Safety, account deletion, age enforcement, content rating, store listing) require owner confirmation and are NOT submitted to Play Console.

**Google Play production readiness: NO-GO pending owner actions** (BLK-005, BLK-006, BLK-007, BLK-008).
