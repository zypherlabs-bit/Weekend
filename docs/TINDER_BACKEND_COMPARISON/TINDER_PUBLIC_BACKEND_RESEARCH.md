# Tinder — Public Backend Research

**Date:** 2026-12-20
**Method:** Public engineering blogs, official help/safety/policy pages, reputable technical publications, and observable product behaviour. Tinder's private source code, schema, internal APIs and algorithm weights are **not** public and are **not** claimed here.

### Evidence classification

Every item below is tagged with one of:
- **PUBLICLY DOCUMENTED BY TINDER** — stated by Tinder in an official engineering/help/policy source.
- **OBSERVED PRODUCT BEHAVIOUR** — visible in the shipping app/website.
- **INDUSTRY-STANDARD DESIGN** — common, non-proprietary practice.
- **ENGINEERING INFERENCE** — reasoned from public facts, not asserted as fact.
- **UNKNOWN / NOT PUBLICLY DISCLOSED** — no public information.

---

## 1. Recommendations / discovery engine

| Topic | Evidence | Classification |
|---|---|---|
| Recommendation retrieval is powered by **Elasticsearch** ("over 90% of Recs come from a single ES cluster") | Tinder's *Life at Tinder* blog: "Tinder's migration to Elasticsearch 8" (2025) | PUBLICLY DOCUMENTED |
| **Geo-sharded** recommendations: users partitioned into ~**40–100 geo-shards**; query only touches nearby shards | *Geosharded Recommendations Part 1 & 2* (Tinder Medium, 2019) | PUBLICLY DOCUMENTED |
| Maximum discovery radius is **100 miles** | *Geosharded Recommendations Part 1* | PUBLICLY DOCUMENTED |
| A user has typically **actioned ~10,000 profiles** (heavy users ~70,000); a custom **Roaring bitmap** filter compresses the exclusion list into one object | Elastic customer story / *Life at Tinder* | PUBLICLY DOCUMENTED |
| Multi-stage pipeline: ES retrieval (tens of millions → ~1,000), then **LightGBM scored in-engine (compiled to Java)**, then GPU deep-learning re-rank | Elastic customer story (2026) | PUBLICLY DOCUMENTED |
| **Elo is retired**; ranking is a "dynamic system" factoring likes/nopes, activity, and profile content | *Powering Tinder — The Method Behind Our Matching* (help.tinder.com) | PUBLICLY DOCUMENTED |
| **Recency/activity is the most important ranking signal** — prioritise active users "active at the same time" | *Powering Tinder* | PUBLICLY DOCUMENTED |
| Uses **similar-photos** signals (anonymised photo cues) to tailor recommendations | *Powering Tinder* | PUBLICLY DOCUMENTED |
| Third-party system-design descriptions mention an offline deck cache (Redis sorted set) refreshed ~15 min | *System Design — Tinder* (backend.how, 2023) | ENGINEERING INFERENCE (not Tinder-official) |

---

## 2. Matching & swiping

| Topic | Evidence | Classification |
|---|---|---|
| Mutual Like → Match is the core mechanic; swipe = one small write | Observable + *System Design — Tinder* | OBSERVED PRODUCT BEHAVIOUR |
| **~2 billion swipes/day, 30+ billion matches** | *Taming ElastiCache* (Tinder Medium, 2019) | PUBLICLY DOCUMENTED |
| **~74,000 swipes/sec** peak (third-party) | *System Design — Tinder* | ENGINEERING INFERENCE |
| Redis/ElastiCache cache-aside in front of source-of-truth DBs | *Taming ElastiCache* | PUBLICLY DOCUMENTED |
| Swiping does not touch the recommendation deck (rank-ahead-of-time pattern) | *System Design — Tinder* | ENGINEERING INFERENCE |

---

## 3. Messaging & realtime

| Topic | Evidence | Classification |
|---|---|---|
| 1:1 chat after match; unmatch removes conversation both ways | *Safety features* (policies.tinder.com) | PUBLICLY DOCUMENTED |
| **Safe Message Filters** — automated + human review of chat | *Privacy FAQs* / *Safety tips* | PUBLICLY DOCUMENTED |
| **"Are You Sure?" / "Does This Bother You?"** proactive message-risk prompts | *Safety features* | PUBLICLY DOCUMENTED |
| **Contact-exchange alerts** when a user shares off-platform contact info | *Safety features* | PUBLICLY DOCUMENTED |
| Video chat exists (safety-tools PDF) | *Tinder Safety Tools* (PDF) | PUBLICLY DOCUMENTED |
| Exact realtime stack (WebSocket/transport, channel model) | — | UNKNOWN / NOT PUBLICLY DISCLOSED |

---

## 4. Verification & trust/safety

| Topic | Evidence | Classification |
|---|---|---|
| **Photo Verification** = short video selfie compared to profile photos via facial recognition | *Photo Verification* (help.tinder.com) | PUBLICLY DOCUMENTED |
| **Photo Check / Face Check** (2025 US rollout, mandatory for new users) — liveness + face match + duplicate-account detection; FaceMap/FaceVector retained, selfie deleted | *Photo Check data & privacy* (help.tinder.com), WIRED, JEC Senate report | PUBLICLY DOCUMENTED |
| **ID + Photo Verification** (video selfie + government ID, date-of-birth check) in supported markets | *Tinder Safety Tools* (PDF) | PUBLICLY DOCUMENTED |
| **Request Photo Verification** — a user can require a match to verify before messaging | *Tinder Safety Tools* | PUBLICLY DOCUMENTED |
| **Photo Verified Chat** — verified users can restrict DMs to verified users only | *Safety features* | PUBLICLY DOCUMENTED |
| Trust & Safety actions: warning → content removal/hiding → captcha/photo/age checkpoint → suspension → ban (incl. cross Match-Group platforms); child-abuse reporting to NCMEC | *Enforcing our policies* | PUBLICLY DOCUMENTED |
| JEC (US Senate) found Tinder's detection rules partly "redundant, outdated, or inconsistent", leading to false positives and delayed scam enforcement (2026) | JEC Minority report | PUBLICLY DOCUMENTED |

---

## 5. Reporting / blocking / safety

| Topic | Evidence | Classification |
|---|---|---|
| Report profile (discovery, match list, chat), report message/photo; reports confidential; false reporting can ban | *Reporting profiles and content* | PUBLICLY DOCUMENTED |
| Block profile (not notified), Block Contacts (opt-in contact list) | *Safety features* | PUBLICLY DOCUMENTED |
| Unmatch, Safety Center, Share My Date | *Safety features* | PUBLICLY DOCUMENTED |
| Travel/region-aware hiding of sexual orientation in unsafe regions | *Safety tips* | PUBLICLY DOCUMENTED |

---

## 6. API gateway, rate limiting, anti-abuse

| Topic | Evidence | Classification |
|---|---|---|
| Custom **Tinder API Gateway (TAG)** — reverse-geo-IP country code for rate-limiting/banning, request/response scanning, bot detection, schema registry, dynamic routing | *How we built the Tinder API Gateway* (Life at Tinder) | PUBLICLY DOCUMENTED |
| **Envoy global rate limiting** moved to network layer | EnvoyCon 2020 talk | PUBLICLY DOCUMENTED |
| Historic rate limit ≈ **4 profiles/sec** before temporary block (GDPR DPIA study) — noted as too high | URV GDPR DPIA thesis (2021) | PUBLICLY DOCUMENTED |
| API has been reverse-engineered for scraping/bots historically (Tinderbot, 40k images) | approov.io blog (2017), MIT paper (2014) | PUBLICLY DOCUMENTED |
| **Mandatory facial verification** framed as the durable anti-bot/scam control ("you can't get a new face") | WIRED (2025) | PUBLICLY DOCUMENTED |
| Bug bounty program excludes "lack of rate-limiting" / TLS config / cert-pinning reports (scope note) | hackerone.com/tinder | PUBLICLY DOCUMENTED |

---

## 7. Location privacy

| Topic | Evidence | Classification |
|---|---|---|
| Server computes distance; returns **distance only**, never the other user's exact coordinates | MIT paper (2014, §3.1) | PUBLICLY DOCUMENTED (historical observation) |
| Birth date "fuzzed" to approximate age | MIT paper (2014) | PUBLICLY DOCUMENTED |

---

## 8. Account security & lifecycle

| Topic | Evidence | Classification |
|---|---|---|
| Account takeover/compromise handled via support; security team not for individual account issues | *Security FAQs* | PUBLICLY DOCUMENTED |
| Account deletion / data-retention specifics | — | UNKNOWN / NOT PUBLICLY DISCLOSED (privacy policy governs) |

---

## 9. Monetisation (documented, for parity only)

| Topic | Evidence | Classification |
|---|---|---|
| Paid tiers (Tinder+, Gold, Platinum), à-la-carte (Boost, Super Like) exist | OBSERVED PRODUCT BEHAVIOUR | OBSERVED PRODUCT BEHAVIOUR |
| Store purchase / receipt-validation / entitlement internals | — | UNKNOWN / NOT PUBLICLY DISCLOSED |

**Weekend product requirement:** free-to-use core, no mandatory subscription, unlimited matches — monetisation is ad-funded only and must not be gated. See gap analysis.

---

## 10. What Tinder publicly does that Weekend should learn from (principles, not code)

1. **Activity-first ranking** (prioritise active users) — already partially in Weekend (`last_active_at` soft ranking).
2. **Location-partitioned retrieval** — Weekend's PostGIS GIST + geohash buckets are the single-node equivalent; sharding is only justified at far higher scale.
3. **Compressed exclusion lists** (already-seen) — Weekend excludes via `NOT EXISTS` on likes/passes/matches; at 10k+ actioned profiles a bitmap/roaring-style approach would matter.
4. **Layered anti-abuse**: gateway rate-limit → bot detection → verification → human review. Weekend has DB-trigger rate limits + verification + (pending) per-user edge rate limits (residual F14-R).
5. **Verification as the durable anti-fraud control**, with **manual review and appeals** (never silently ban on an ML verdict) — aligns with Weekend's existing `photo-verification` fallback-to-`pending` design.

### Source references (primary)

- Life at Tinder — *Tinder's migration to Elasticsearch 8* (2025): https://www.lifeattinder.com/blog/tinders-migration-to-elasticsearch-8
- Tinder Medium — *Geosharded Recommendations Part 1 & 2* (2019): https://medium.com/tinder/geosharded-recommendations-part-1-sharding-approach-d5d54e0ec77a
- Tinder Medium — *Taming ElastiCache with Auto-discovery at Scale* (2019): https://medium.com/tinder-engineering/taming-elasticache-with-auto-discovery-at-scale-dc5e7c4c9ad0
- help.tinder.com — *Powering Tinder — The Method Behind Our Matching*: https://www.help.tinder.com/hc/en-us/articles/7606685697037
- Elastic — *Tinder customer story*: https://www.elastic.co/customers/tinder
- help.tinder.com — *Photo Verification* / *Photo Check data & privacy* / *Reporting profiles and content* / *Security FAQs* / *Privacy FAQs*
- policies.tinder.com — *Safety features* / *Enforcing our policies* / *Safety tips*
- Life at Tinder — *How we built the Tinder API Gateway*: https://lifeattinder.com/blog/how-we-built-the-tinder-api-gateway
- EnvoyCon 2020 — *How Tinder implemented Envoy global rate limiting at scale*
- WIRED — *Tinder Launches Mandatory Facial Verification* (2025)
- URV — *Data security & DPIA of Tinder* (thesis, 2021)
- US Congress JEC Minority — *Outmatched: Tinder, Scammers, and Match Group's Efforts to Catch Up* (2026)
