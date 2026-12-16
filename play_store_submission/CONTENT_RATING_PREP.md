# Content Rating Preparation — Weekend 2.10.1+25

Owner completes the content-rating questionnaire in Play Console. This sheet
records the anticipated answers from the audited app; it is not a rating.

| Question area | Anticipated answer | Reason |
|---|---|---|
| Category | Dating / Social | Dating and matchmaking is the core function |
| Target age | 18+ only | Signup has an 18+ gate; policies state adults only |
| User-generated content | Yes | Profiles, photos, messages, plans, reports |
| Unfiltered user text | Yes | Chat messages and profile bios |
| Users can interact / meet | Yes | Dating app with chat and local plans |
| Violence / graphic content | None intended | No such content in the product; UGC moderation exists |
| Sexual content | Possibly user-generated | Adult dating app; assume rating questionnaire may ladder up |
| Alcohol / tobacco / drugs | None in product | — |
| Gambling | No | — |
| Simulated gambling | No | — |
| Shopping / payments | No in-app payments in this build | — |
| Ads | Confirm with owner | Ads backend exists; no ad SDK bundled |

**Expected rating:** Mature 17+ (consistent with `docs/store-listing.md`).
The actual rating is whatever Play Console assigns from the submitted answers.

Child Safety Standards self-certification is separately **required** for dating
apps (OA-07). Do not submit until that is complete.

Declare the same target audience (18+, not for children) in App content and Data
safety. Inconsistency between the questionnaire, store copy and child-safety
page is a common rejection reason.
