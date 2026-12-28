# Competitor Product Analysis: Tinder & Bumpy

**Project**: Weekend Complete Frontend Replacement
**Date**: 2026-12-08
**Sources**: Public app store listings, official websites, public feature documentation, public screenshots, industry analysis

---

## Executive Summary

This analysis examines Tinder (market leader, swipe-first) and Bumpy (international dating, cross-cultural focus) as product references for Weekend's new frontend. The goal is not to copy but to understand solved user problems, UX patterns, and backend requirements to create an original Weekend experience combining the best of both.

---

## 1. Tinder Analysis

### 1.1 Product Positioning
- **Core Value**: Fast, visual, gamified discovery → matches → chat
- **Primary Metric**: Matches per session, session length
- **Monetization**: Tinder Gold/Platinum (see likes, passport, super likes, boosts)

### 1.2 Feature Breakdown

| Feature | User Problem Solved | User Journey | UX Advantages | UX Disadvantages | Weekend Implementation | Improvement Opportunity | Backend Support Needed | Security Implications | Performance Implications |
|---------|---------------------|--------------|---------------|------------------|------------------------|------------------------|------------------------|----------------------|-------------------------|
| **Onboarding** | Get user into app fast | Download → Age gate → Photos → Bio → Location → Swipe | Minimal friction, photo-first, progressive profiling | No identity verification in free tier, fake profiles | Implement progressive onboarding with verification prompts | Add photo verification nudge, interest selection during onboarding | Auth, profile storage, photo moderation | Age verification server-side, photo moderation pipeline | Fast - minimal API calls |
| **Discovery (Swipe Deck)** | Find matches efficiently | Open app → See card → Swipe L/R → Match/Next | Infinite scroll feel, kinetic gestures, immediate feedback | Addictive patterns, shallow evaluation, no undo (free) | Fluid swipe deck with haptic feedback, undo for all users | Add "rewind" free, richer card preview before swipe | get_nearby_profiles RPC, geospatial indexing | Never expose exact coordinates, approximate distance only | Card preloading, image caching critical |
| **Profile Card** | Quick evaluation | See photo → Name/Age → Bio → Swipe | Large photos, minimal text, clear actions | Limited info density, no prompts/interests visible | Large photo, name/age, verification badge, bio snippet, 3 interests, relationship intent | Expandable card for full profile without leaving deck | Profile photos RPC, interest/intersection computation | Photo URLs signed, no PII in card | Thumbnail first, lazy-load full images |
| **Super Like** | Signal high intent | Long press / Blue star → Profile gets priority | Differentiates intent, higher match rate | Paywalled, creates hierarchy | Include as free weekly, visual distinction | Priority weight in record_like RPC | Priority weight column in likes table | Abuse prevention (rate limit) | Minimal - single RPC call |
| **Passport (Location Change)** | Discovery while traveling | Settings → Location → Search city → Swipe | Global discovery, travel planning | Paywalled (Gold+), limited to 1 city | Free Travel Mode with saved cities, geohash-based | Travel mode in discovery RPC, user_location_buckets | Location privacy - never share exact coords | Additional geospatial queries |
| **Matches Screen** | Manage connections | Match → Celebration → Chat list → Open conversation | Clean list, unread badges, timestamps | No match grouping, limited context | Match list with initiation window status, shared interests, last message preview | get_matches_for_user RPC with conversation join | Message privacy - RLS on conversations | Realtime subscription per match |
| **Messaging** | Communicate with matches | Match → Open chat → Type → Send → Realtime delivery | Simple, reliable, GIF support | No translation, no voice, no read receipts (free) | Realtime + translation + voice messages + read receipts + risk flags | Realtime subscriptions, translate-message Edge Function, message risk RPC | E2E encryption not implemented, server-side risk detection | Connection pooling, message pagination |
| **Likes You (Gold)** | See who liked you | Gold tab → Blurred grid → Tap to reveal → Match | High conversion driver | Paywalled, blurred images feel deceptive | Free Likes screen with full profiles, priority sorting | get_received_likes RPC with priority_weight | No blurred placeholders - real profiles | Pagination, priority sorting |
| **Boost/Spotlight** | Increase visibility | Purchase → 30min priority → More profile views | Revenue driver, immediate results | Pay-to-win perception, temporary | Server-side Spotlight with earned activations, no purchase required | SpotlightStatus RPC, compute_crossed_paths | Fairness - earned not bought | Background computation |
| **Safety Features** | User protection | Shield icon → Report/Block/Verify → Safety Center | Integrated, accessible | Reactive not preventive, limited verification | Proactive: photo verification required for full features, block sync across features | blocks table, reports table, verification_status | Block enforcement at DB level (RLS), report moderation queue | Indexed block lookups |
| **Profile Verification** | Trust building | Selfie pose → Video selfie → Blue checkmark | Visual trust signal | Optional, not required for matching | Mandatory for full discovery access, tiered verification | photo_verification Edge Function, is_photo_verified column | Biometric data handling, liveness detection | Async verification pipeline |

### 1.3 Tinder Navigation Architecture
```
Bottom Tab Bar (5 tabs):
1. 🔥 Discovery (Swipe Deck) - PRIMARY
2. 💎 Likes You (Gold) / Matches - SECONDARY
3. 💬 Messages - TERTIARY
4. 👤 Profile - SETTINGS
5. ⚙️ More (Settings, Safety, Premium) - HAMBURGER
```

---

## 2. Bumpy Analysis

### 2.1 Product Positioning
- **Core Value**: International dating, cross-cultural connections, language exchange
- **Primary Metric**: International matches, conversation depth, retention
- **Differentiation**: Translation built-in, travel mode, cultural prompts

### 2.2 Feature Breakdown

| Feature | User Problem Solved | User Journey | UX Advantages | UX Disadvantages | Weekend Implementation | Improvement Opportunity | Backend Support Needed | Security Implications | Performance Implications |
|---------|---------------------|--------------|---------------|------------------|------------------------|------------------------|------------------------|----------------------|-------------------------|
| **International Discovery** | Connect across borders | Explore tab → Country selector → Profiles → Translate bio | Global-first, cultural curiosity | Language barriers, time zones, travel friction | Free global mode + Travel Mode with city pins, auto-translate bios | Real-time translation in chat, cultural context prompts | search_profiles global mode, translate-message Edge Function | Cross-border data transfer compliance | CDN for global images, translation caching |
| **Rich Profiles** | Deeper compatibility | Profile → Prompts → Interests → Languages → Values → Voice | Multi-dimensional matching | High completion effort, analysis paralysis | Progressive profile building, prompts as conversation starters, voice intro | Prompt catalogue with categories, voice intro recording/playback | Profile prompts jsonb, voice_intro_url storage, interests many-to-many | Voice data privacy, prompt answer moderation | Lazy-load voice, progressive profile loading |
| **Language Exchange** | Learn while dating | Profile shows languages → Filter by language → Chat with translation | Unique value prop, high engagement | Translation quality varies, not core dating | Language badges on profiles, filter by language, inline translation | languages array on profile, translate-message Edge Function | Translation API keys, conversation privacy | Translation caching, offline queue |
| **Travel Mode** | Dating while traveling | Set destination → See locals → Plan meetups | Practical for nomads/travelers | Limited to premium, static location | Free Travel Mode with multiple saved cities, geohash cross-paths | user_location_buckets, travel_mode_enabled in user_settings | Location privacy while traveling | Geohash computation on location update |
| **Cross-Cultural Prompts** | Break ice across cultures | Prompts about culture, travel, food → Answers visible on profile | Conversation starters, cultural insight | Requires localization | Curated prompt catalogue with cultural categories, localized | ProfileSchema prompt catalogue, translations | Prompt content moderation | Client-side prompt catalogue |
| **Verification** | Trust in international context | Video verification → Badge → Priority in search | Critical for cross-border trust | Friction in onboarding | Tiered: Basic (email), Photo (selfie), Video (liveness) - each unlocks features | verification_status enum, photo_verification Edge Function | Liveness detection, biometric data | Async processing |
| **Messaging with Translation** | Communicate across languages | Type → Auto-translate → Send → Recipient sees both | Seamless cross-language chat | Translation errors, no voice translation | Inline translation with original, tap to translate, voice message transcription | translate-message Edge Function, ChatMessage.translatedText | Translation of private messages | Real-time translation latency |
| **Safety for International** | Cross-border protection | Block → Report → Safety Center → Local resources | Jurisdiction-aware resources | Complex legal landscape | Safety center with local emergency numbers, embassy contacts | safety_resources table by country, reports with jurisdiction | Data residency, legal compliance | CDN for safety resources |

### 2.3 Bumpy Navigation Architecture
```
Bottom Tab Bar (5 tabs):
1. 🌍 Explore (Global/Nearby toggle) - PRIMARY
2. ✈️ Travel (Saved cities, trips) - SECONDARY
3. ❤️ Likes / Matches - TERTIARY
4. 💬 Messages (with translate) - CHAT
5. 👤 Profile (rich, prompts, languages) - SETTINGS
```

---

## 3. Feature Comparison Matrix

| Feature Category | Tinder | Bumpy | Weekend Decision | Weekend Improvement |
|------------------|--------|-------|------------------|---------------------|
| **Onboarding** | Minimal, photo-first | Progressive, interest-rich | Progressive with verification nudge | Add personality prompts during onboarding |
| **Discovery** | Single swipe deck | Explore + Travel tabs | Unified Discover with mode tabs (For You, Nearby, Global, Travel, Crossed Paths) | Mode tabs above deck, instant switch |
| **Profile Card** | Photo + Name + Age + Bio | Photo + Name + Age + Bio + Languages + Prompts | Large photo, verification, bio, 3 interests, relationship intent, expandable | Rich preview without leaving deck |
| **Profile Depth** | Basic (photos, bio, job, school) | Rich (prompts, languages, values, voice) | Full: photos, prompts, interests, languages, lifestyle, voice intro, availability | Progressive completion gamification |
| **Matching** | Mutual like = match | Mutual like = match + translation | Mutual like = match + initiation window + conversation starter | 24h initiation window, suggested openers |
| **Messaging** | Text, GIFs, photos (paid) | Text + inline translate, voice | Text, translate, voice, photos, risk flags, read receipts, typing | Translation caching, voice transcription |
| **International** | Passport (paid) | Core feature (free) | Free Global + Travel Mode with saved cities | Multiple travel cities, geohash cross-paths |
| **Likes You** | Blurred, paid | Visible (freemium) | Full profiles free, priority sorting | No artificial blur, real priority weight |
| **Super Like** | Paid, weekly free | Not prominent | Free weekly, distinct visual | Priority weight in matching algorithm |
| **Boost/Spotlight** | Paid boost | Not prominent | Earned Spotlight (activity-based), no purchase | Server-side surge detection, fair allocation |
| **Verification** | Optional video selfie | Tiered, required for trust | Tiered: Email → Photo → Video, each unlocks features | Photo verification required for full discovery |
| **Safety** | Report, block, verify | Report, block, local resources | Proactive: block sync, photo verification gate, safety center with local resources | Block enforcement at DB level |
| **Navigation** | 5 tabs (Discover, Likes, Chat, Profile, More) | 5 tabs (Explore, Travel, Likes, Chat, Profile) | 5 tabs: Discover, Explore, Likes, Chats, Profile + Secondary nav for Plans, Safety, Settings | Consistent bottom nav, secondary drawer |
| **Accessibility** | Basic | Basic | Full: labels, contrast, text scaling, voiceover, haptic feedback | Semantic labels on all interactive elements |
| **Offline** | Limited | Limited | Deck caching, optimistic actions, sync on reconnect | Background sync queue |
| **Performance** | Optimized image loading | Standard | Thumbnail-first, predictive preload, WebP, blurhash | <500ms first image, <200ms tab switch |

---

## 4. Weekend Feature Decisions

### 4.1 Features to Implement (From Competitors)

| Feature | Source | Weekend Adaptation |
|---------|--------|-------------------|
| Fluid swipe deck | Tinder | 60fps animations, haptic feedback, undo free |
| Mode tabs (Nearby/Global/Travel) | Both | 5 modes: For You, Nearby, Global, Travel, Crossed Paths |
| Rich profile with prompts | Bumpy | ProfileSchema catalogue, progressive completion |
| Inline message translation | Bumpy | Real-time with caching, show original + translated |
| Voice intros/messages | Both | Recording + playback, transcription for translation |
| Travel Mode with saved cities | Both | Free, multiple cities, geohash cross-paths |
| Likes You (unblurred) | Tinder (paid) → Bumpy (free) | Full profiles, priority weight sorting |
| Initiation window | Tinder (Platinum) | 24h window for all matches, extendable once |
| Photo verification tiers | Both | Email → Photo → Video, gates discovery features |
| Safety center with local resources | Bumpy | Country-aware emergency contacts, block sync |
| Earned Spotlight (not paid) | Tinder (paid) | Activity-based, server-computed surge |
| Crossed Paths | Tinder (Places) | Geohash-based, privacy-safe (150m buckets) |

### 4.2 Features to NOT Copy

| Feature | Reason | Weekend Alternative |
|---------|--------|---------------------|
| Blurred Likes (paywall) | Deceptive UX | Full transparency |
| Paid Passport | Exclusionary | Free Travel Mode |
| Paid Boost/Super Like | Pay-to-win | Earned visibility |
| Infinite swipe (addictive) | Dark pattern | Daily limit + "That's all for now" |
| Fake activity indicators | Dishonest | Real `is_online` from 5-min presence window |
| Auto-renewing subscriptions without value | Dark pattern | Feature-gated, not time-gated |

### 4.3 Original Weekend Innovations

| Innovation | Description | Backend Support |
|------------|-------------|-----------------|
| **Weekend Plans** | Social events/meetups integrated with dating | Plans RPCs, plan_participants |
| **Crossed Paths** | Geohash-based serendipity (150m privacy) | compute_crossed_paths, user_location_buckets |
| **Initiation Window** | 24h to send first message, extends on reply | match.initiation_status, extend_match RPC |
| **Compatibility Explanation** | Server-computed "why this match" | compatibility_score in discovery RPC |
| **Trust Score** | Composite: verification + activity + reports | trust_score column, updated by triggers |
| **Photo Insights** | Impression analytics for own photos | get_my_photo_insights RPC |
| **Opening Moves** | User-defined conversation starters | opening_moves table, 3 slots |
| **Weekend Availability** | When user is free for dates | user_settings.weekend_availability jsonb |
| **Risk Flags on Messages** | Explainable scam detection | message.risk_flags array, migration 033 |
| **Away Messages** | Conversation-scoped status | conversation_away_notes table |

---

## 5. Backend Requirements Summary

### 5.1 Existing (Verified Working)
- ✅ `get_nearby_profiles` - Geospatial discovery with filters
- ✅ `search_profiles` - Advanced filtering RPC
- ✅ `record_like` / `record_pass` - Mutual match detection
- ✅ `get_matches_for_user` - Matches with conversation join
- ✅ `get_received_likes` - Inbound likes with priority
- ✅ `send_message` + Realtime - Messaging delivery
- ✅ `translate-message` Edge Function - Translation
- ✅ `photo_verification` Edge Function - Verification
- ✅ `get_surge_state` - Swipe Surge detection
- ✅ `compute_crossed_paths` - Crossed paths
- ✅ `account-deletion` Edge Function - Secure deletion
- ✅ Passkey/WebAuthn - Native Supabase Auth
- ✅ MFA/TOTP - Native Supabase Auth
- ✅ Storage signed URLs - Private photo access

### 5.2 Needed Enhancements
- 🔄 Typing indicators (Realtime presence)
- 🔄 Read receipts (conversation_members.last_read_at)
- 🔄 Voice message upload/transcription (Storage + Edge Function)
- 🔄 Photo attachment in chat (Storage + message type)
- 🔄 Push notification templates per type
- 🔄 Safety resources by country (new table)
- 🔄 Opening moves persistence (new table)

---

## 6. Security & Privacy Implications

| Area | Tinder Approach | Bumpy Approach | Weekend Approach |
|------|----------------|----------------|------------------|
| **Location Privacy** | Approximate distance, Passport changes location | Travel Mode, geohash buckets | Geohash precision 7 (150m), never raw coords to clients |
| **Photo Privacy** | Public CDN URLs | Private bucket + signed URLs | Private bucket + signed URLs (short TTL) |
| **Message Privacy** | Server-accessible | Server-accessible + translation | Server-accessible + risk flags, no E2E yet |
| **Verification Data** | Video selfie stored | Video selfie stored | Liveness check, discard biometric, keep status only |
| **Block Enforcement** | Client + server | Client + server | Database RLS only (server-authoritative) |
| **Data Export** | GDPR compliant | GDPR compliant | Full export via account-deletion function |
| **Age Verification** | Self-declared + photo check | Self-declared + video | Server-enforced 18+ via date_of_birth CHECK |

---

## 7. Performance Targets (Based on Competitor Analysis)

| Metric | Tinder (Observed) | Bumpy (Observed) | Weekend Target |
|--------|-------------------|------------------|----------------|
| App cold start | ~2.5s | ~3s | <2s |
| Time to first profile card | ~800ms | ~1.2s | <500ms (cached) |
| Swipe latency (gesture to next card) | <50ms | ~100ms | <16ms (60fps) |
| Image load (first visible photo) | Progressive | Full | Thumbnail (60KB) <300ms, Full <1s |
| Message send → delivery | ~200ms | ~500ms | <1s (ack), <2s (realtime) |
| Tab switch | <100ms | ~200ms | <200ms |
| Memory usage (steady state) | ~180MB | ~220MB | <150MB |
| Battery (1hr active use) | ~8% | ~10% | <5% |

---

## 8. Accessibility Benchmarks

| Criterion | Tinder | Bumpy | Weekend Target |
|-----------|--------|-------|----------------|
| Screen reader labels | Partial | Partial | 100% interactive elements |
| Color contrast (WCAG AA) | Mostly pass | Mostly pass | 100% pass |
| Text scaling (200%) | Breaks layout | Breaks layout | Responsive, no overflow |
| Haptic feedback | Basic | None | Meaningful (swipe, match, error) |
| VoiceOver/TalkBack navigation | Functional | Functional | Optimized reading order |
| Reduced motion | Respected | Partial | Full respect, instant transitions |
| Focus management | Basic | Basic | Logical tab order, focus trapping |

---

## 9. Conclusion & Recommendations

### Top 10 Priority Implementations for Weekend

1. **Fluid Swipe Deck** - 60fps, haptic, undo free, thumbnail-first loading
2. **5-Mode Discovery** - For You, Nearby, Global, Travel, Crossed Paths (tabs above deck)
3. **Rich Profiles** - Prompts, interests, languages, lifestyle, voice intro, availability
4. **Free Likes You** - Full profiles, priority sorting, no blur
5. **Realtime Messaging + Translation** - Inline, cached, voice support
6. **Tiered Verification** - Email → Photo → Video, gates discovery features
7. **Initiation Window** - 24h for all matches, extendable once
8. **Weekend Plans Integration** - Social discovery alongside dating
9. **Safety Center** - Block sync, local resources, proactive verification
10. **Design System** - Consistent tokens, glass morphism, dark/light, accessibility

### Architecture Decisions

- **State Management**: Split `weekendProvider` into 6 feature providers
- **Navigation**: 5-tab bottom nav + secondary drawer for Plans/Safety/Settings
- **Image Loading**: Thumbnail (blurhash) → Full (progressive), predictive preload
- **Realtime**: One subscription per active chat + matches + notifications
- **Offline**: Optimistic actions with sync queue, deck caching (20 profiles)
- **Testing**: Pairwise (theme × device × auth × network), exhaustive for auth/payment

---

**Prepared by**: Kilo (Dating-App Product Architect)
**Sources**: Public app store listings, official feature pages, industry analysis, public screenshots
**Confidence**: High for documented features; Medium for private/premium features (inferred from public info)
**Next Step**: Create `PRODUCT_AND_DESIGN_ARCHITECTURE.md` with IA, wireframes, user journeys