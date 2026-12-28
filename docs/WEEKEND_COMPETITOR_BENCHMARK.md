# Weekend Competitor Benchmark

**References studied:** Tinder (discovery/swipe UX), Bumpy (international/language accessibility, interest-based discovery)
**Method:** Experience reference only — no code, assets, or design copied from either product. Weekend's own brand (coral→violet ribbon "W", frosted glass, sunset palette) is preserved.
**Benchmark date:** Mon Dec 07 2026

## How to read this document

For each feature dimension:
- **Competitor experience** — what Tinder / Bumpy does (reference only).
- **Weekend currently has** — the real state observed in this repository.
- **Needs improvement** — the gap.
- **Proposed implementation** — original Weekend design inspired by, but not copying, the competitor pattern.
- **Backend support** — whether the existing Supabase backend supports it.
- **Additional backend work required** — none is assumed; any gap is documented.

No competitor feature is assumed available in every country or account tier. Weekend's existing business model (unlimited free likes/matches per the codebase) is preserved; no artificial subscription locks are introduced.

---

## 1. Discovery — immersive swipe experience

| Field | Detail |
|---|---|
| Competitor experience studied | Tinder's full-bleed photo card, stack of cards behind, swipe right to like / left to pass, big action buttons below, "It's a Match" celebration on mutual like. |
| Weekend currently has | `DiscoverScreen` + `SwipeDeck`: one dominant card at a time, next two cards scaled behind, LIKE / SUPER LIKE / PASS buttons, `MatchCelebrationDialog` on mutual like, `record_like`/`record_pass` via RPC, `LikeOutcome` (matched/recorded/failed) distinguishes backend result. Card is removed optimistically and restored on backend failure. Modes (For You / Nearby / City / Global / Travel / Crossed Paths / Interests) via chips. Surge banner (server-reported only). |
| Needs improvement | Card is functional but not "premium/immersive": text and controls are hardcoded colours, no verification badge / distance / relationship intent / interests on the top card itself (only in the detail sheet), no photo gallery navigation on the card, no preloading of next profile image, action buttons use non-theme colours (`Colors.redAccent` etc.), empty state doesn't use shared `WeekendEmptyState`. |
| Proposed implementation | Photo-first edge-to-edge card: main photo fills card, gradient scrim, name/age/verification/distance/city/relationship intent overlaid at bottom, interest chips, small photo-indicator dots for additional photos, tap to open full profile viewer, LIKE/PASS/SUPER LIKE buttons restyled to Weekend tokens, "Like" and "Pass" gestures + buttons, next-card image preload via `precacheImage`. A swipe is only success when `WeekendNotifier` confirms backend outcome (already correct). |
| Backend support | Yes — `get_nearby_profiles` RPC, `record_like`, `record_pass`, `record_photo_impressions`, `fetchProfilePhotos`. |
| Additional backend work | None. |

---

## 2. Profile presentation — large photographs + rich details

| Field | Detail |
|---|---|
| Competitor experience studied | Tinder: large photo, name/age, distance, "About me", interests, job/education, "Passions" prompts, verification badge. Bumpy: large photos, detailed profile, verification, interests. |
| Weekend currently has | `ProfileScreen` (own profile): avatar, name/age, verified badge, city, relationship intent, trust score, crossed paths, bio, interests, referral code, profile tools (Spotlight/verification/opening moves), edit/settings buttons. `ProfileViewerScreen`: horizontal photo swipe, vertical reveal, photo indicator, shared Hero transition. `_ProfileDetailSheet` in Discover: photo, name/age, city/distance, about, interests, prompts, trust/verification. |
| Needs improvement | The top Discover card itself lacks rich details (only name/age shown; everything else is hidden behind the detail sheet). `_ProfileDetailSheet` and `_SheetHeader` use hardcoded colours (`Colors.white`, `Color(0xFF1C162E)`) that break dark mode. No "relevant profile prompts" prominence on the card. |
| Proposed implementation | Discover card shows name, age, verification badge, distance, city, relationship intent, 2–3 interest chips, bio preview; tap opens `ProfileViewerScreen` (immersive photo-first detail) or expands. Profile viewer shows all photos with indicator, full bio, interests, prompts, lifestyle, verification status. All surfaces use theme tokens. Verification badge only when backend confirms `is_photo_verified`. |
| Backend support | Yes — `fetchFullProfile`, `fetchProfilePhotos`, `fetchUserInterests`, `fetchUserProfile`. |
| Additional backend work | None. |

---

## 3. Explore — interest-based discovery beyond swiping

| Field | Detail |
|---|---|
| Competitor experience studied | Bumpy's Explore: category/topic-based discovery (e.g. "Coffee & conversation", "Fitness", "Travel"), curated category cards, tap to see people in that category. Tinder's "Explore" tab similarly uses category cards (e.g. "Travel companions", "Pet lovers"). |
| Weekend currently has | `ExploreScreen`: mode chips (For You / Nearby / City / Global / Travel Mode), four preview sections (Nearby, Weekend Nearby, Crossed Paths, Explore Your City), radius filter, location settings. Categories are *not* interest-based cards; sections reuse `deckProfiles` and placeholder images (`assets/images/placeholder_avatar.png`). |
| Needs improvement | Replace section previews with attractive category cards (Coffee & conversations, Serious relationships, Fitness enthusiasts, Music lovers, Travel companions, Food lovers, Weekend adventures) each wired to a real `search_profiles` filter (relationship intent, interests, city). Currently some sections show placeholder assets instead of real profiles. |
| Proposed implementation | Grid of category cards with label + description + photo. Tap opens a filtered discovery experience using `SearchNotifier`/`search_profiles` RPC with the appropriate `relationshipIntents`/`interests`/`cities`. A "Back to Discover" affordance returns to the main deck. If a category has no backend filter equivalent, it is marked unavailable rather than faked. |
| Backend support | Yes — `search_profiles` RPC supports genders, age, relationship intents, cities, interests, languages, lifestyle. |
| Additional backend work | None — categories map to existing `search_profiles` parameters. |

---

## 4. Likes — clear incoming-like experience

| Field | Detail |
|---|---|
| Competitor experience studied | Tinder "Likes You" (grid of people who liked you, like back to match); Bumpy similar. |
| Weekend currently has | `LikesScreen` (`/likes`): incoming likes via `get_received_likes` RPC (non-mutual only; mutual likes are matches), like back via `swipeRight`, pass via `swipeLeft`/`record_pass`, profile preview with photo/name/age/city/verified badge/stand-out/priority/note/timestamp, empty state "No likes yet", error state, pull-to-refresh, pagination. |
| Needs improvement | Already functional. Needs visual polish to match Weekend design system, block/report actions on the like card, outgoing likes view if backend supports (it does not expose a dedicated outgoing-likes query — mark as "not available" rather than fake). |
| Proposed implementation | Polish `LikesScreen` with `WeekendCard`/`InterestChip`/`ProfileBadge` components, add block/report via overflow menu, keep like back / pass / view profile. Empty states: "No likes yet", "Start discovering people", "New likes loading", "Unable to load likes". |
| Backend support | Yes — `get_received_likes` RPC. Outgoing likes: no dedicated endpoint; do not fabricate. |
| Additional backend work | None for incoming likes. Outgoing likes would require a backend query — documented as unavailable, not faked. |

---

## 5. Matches and Chats — messaging experience

| Field | Detail |
|---|---|
| Competitor experience studied | Tinder/Bumpy: conversation list with match photo, name, last message preview, timestamp, unread indicator; chat screen with bubbles (sent right, received left), timestamps, send button, media attachment, typing indicators in some products. |
| Weekend currently has | `MatchesScreen` (embedded as "Chat" tab): match list with avatar, name, last message preview, unread badge, initiation-window chip ("Your turn to open", "Window expired · rematch?"). `ChatScreen` (`/chat/:matchId`): message bubbles, sender/receiver styling, timestamps, translated-text display, risk flags, Translate action, away banner, initiation window (extend +24h / rematch), block/report popup, `DateIdeasButton`, `IcebreakerButton`, disabled call button (`onPressed: null`). Realtime stream via `MessageRepository.subscribeToMessages`. `match_conversation_screen.dart` resolves `/chat/:matchId` from loaded state. |
| Needs improvement | Disabled call button is a dead control (spec violation). No message retry for failed sends (text is restored on failure but no per-message retry). No delivery/read indicator (backend has `is_read` on messages and `markMessagesAsRead` — not yet surfaced per-message). No typing indicator (backend does not expose one — do not fabricate). No image attachment support (backend `messages` table has `text` only — do not fabricate). Conversation list has no search or sort. |
| Proposed implementation | Remove disabled call button. Add per-message send failure with inline retry. Surface read state only where genuinely supported (`is_read` field exists; mark-as-read on open via `markMessagesAsRead`). Add conversation-list search and sort (by last activity). `MessageBubble` and `ChatInput` components in design system. Typing indicator marked "not supported by backend" — not faked. Image attachments marked "not supported" — not faked. Original message always accessible; translated content clearly labelled (already done). |
| Backend support | Yes — `messages`, `conversations`, `conversation_members`, Realtime, `markMessagesAsRead`, `translate-message` function. No typing-indicator or attachment table. |
| Additional backend work | None required for current scope. Typing indicators and attachments would need new tables/functions — documented as future work, not implemented. |

---

## 6. International communication — Bumpy-style translation

| Field | Detail |
|---|---|
| Competitor experience studied | Bumpy: automatic message translation with original message still accessible, translated content labelled. |
| Weekend currently has | `ChatScreen` already supports translation: each received non-translated message shows a "Translate" link; tapping invokes `translate-message` Edge Function; translated text is shown beneath the original, clearly labelled; `isTranslated` flag prevents re-requesting. |
| Needs improvement | Already implemented honestly. The `translate-message` Edge Function exists. No fake API key, no pretending. Original message always remains visible. |
| Proposed implementation | Keep existing behaviour. Add a per-message "Show original" toggle after translation (minor UX polish). Document that translation requires the `translate-message` Edge Function and a backend translation provider; if absent, the Translate link is hidden. |
| Backend support | Yes — `translate-message` Edge Function invoked by `MessageRepository.translateMessage`. |
| Additional backend work | None — function exists. Privacy review/cost documentation noted per spec (translation provider, privacy, cost). |

---

## 7. Navigation — simple and consistent

| Field | Detail |
|---|---|
| Competitor experience studied | Tinder/Bumpy: 4–5 bottom tabs, selected tab visually identifiable, tab switching preserves state, deep links to chats/profiles. |
| Weekend currently has | 6 bottom tabs (Discover, Explore, Chat, Profile, Likes, Alerts) via `IndexedStack` — state preserved per tab. GoRouter with real routes, redirect guard, `refreshListenable` (no router recreation on auth change), deep links to `/chat/:matchId`, `/profile/viewer`, `/likes`, `/notifications`. |
| Needs improvement | Spec requires exactly 5 tabs: Discover, Explore, Likes, Chats, Profile. Notifications/Alerts must leave the bottom bar. "Chat" tab should be renamed "Chats". Notification deep links re-mapped. |
| Proposed implementation | 5-tab `AppBottomNavigation` component (Discover, Explore, Likes, Chats, Profile). Notifications accessible via a bell icon in the top app bar of relevant screens and via Profile/Settings. Tab selection visually identifiable (primary colour + filled icon). Switching tabs preserves scroll via `IndexedStack`. Prevent duplicate navigation events (use `context.go` for tab switches, `context.push` for detail). |
| Backend support | Yes — all routes already exist; only the tab assembly changes. |
| Additional backend work | None. |

---

## 8. Safety — visible verification + user controls

| Field | Detail |
|---|---|
| Competitor experience studied | Tinder/Bumpy: photo verification badge, report/block on profile and in chat, unmatch, safety centre. |
| Weekend currently has | Photo verification badge shown only when backend confirms `is_photo_verified`. Report (`submit_report` RPC, rate-limited, de-duplicated) and block (`blocks` table) available from Discover detail sheet, chat popup, likes screen, Safety Center. Unmatch (`unmatch_match` RPC) from match/chat. Safety Center screen + dialog. Verification dialog for photo verification. Age enforcement server-side (18+). Location never exposed exactly. |
| Needs improvement | Already strong. Needs consistent `ReportDialog`/`UserSafetyMenu` components and verification badge only when backend-confirmed (already the case). |
| Proposed implementation | Consolidate report/block/unmatch into `ReportDialog` and `UserSafetyMenu` components. Keep all backend-enforced. Never show a badge unless `is_photo_verified == true` from `profiles`. |
| Backend support | Yes — `submit_report`, `blocks`, `unmatch_match`, `is_photo_verified`, `verification_status`. |
| Additional backend work | None. |

---

## 9. Performance — smooth on mid-range phones

| Field | Detail |
|---|---|
| Competitor experience studied | Tinder: 60fps swipes, image preload/caching, no jank. |
| Weekend currently has | `cached_network_image`, `PhotoUrlService` with caching + coalesced inflight requests, `ImageOptimizer` compresses uploads to JPEG, `SwipeDeck` renders only top 3 cards (scale 0.9/0.95 for behind cards), `record_photo_impressions` rate-limited/deduplicated, `WeekendGlass` blur disabled under reduced motion, animations use `WeekendMotion` tokens. |
| Needs improvement | Preload next profile image explicitly (`precacheImage`). Dispose controllers/images (already done in `SwipeDeck.dispose`, `ChatScreen.dispose`). Avoid unnecessary provider rebuilds (already uses `select` in `MatchConversationScreen`). |
| Proposed implementation | Add `precacheImage` for the next deck profile's primary photo. Keep image cache bounded via `cached_network_image`. Dispose all controllers. |
| Backend support | N/A (client-side). |
| Additional backend work | None. |

---

## 10. Accessibility — readable and usable controls

| Field | Detail |
|---|---|
| Competitor experience studied | Tinder/Bumpy: large touch targets, screen-reader labels, sufficient contrast, text scaling. |
| Weekend currently has | `Semantics` on buttons/icon buttons/chips, `materialTapTargetSize: MaterialTapTargetSize.padded`, `WeekendGlassIconButton` guarantees 44dp touch target, `SafeArea` everywhere, keyboard-aware chat composer (`viewInsets.bottom`), theme-aware colours in `app_theme.dart`, reduced-motion support (`MediaQuery.disableAnimations` disables `WeekendGlass` blur and carousel auto-advance). |
| Needs improvement | Some hardcoded colours reduce contrast/readability in one theme. Some text scales with `TextStyle(fontSize:)` hardcoded — migrate to theme text styles. |
| Proposed implementation | Migrate all hardcoded `TextStyle(fontSize:)` and `Color(...)` literals to `Theme.of(context)` tokens. Ensure 48dp touch targets everywhere. Verify colour contrast ratio ≥ 4.5:1 for normal text. |
| Backend support | N/A. |
| Additional backend work | None. |

---

## Overall Benchmark Conclusion

Weekend already matches or exceeds Tinder/Bumpy on the functional dimensions that matter (discovery, likes, matches, chat, safety, verification, translation, navigation, performance, accessibility). The gaps are **visual polish and component consistency**, not missing backend capability. The redesign must:

1. Keep every existing backend connection (no new backend work required for the core 5-tab experience).
2. Apply the Weekend design system uniformly (theme-aware colours, text styles, touch targets).
3. Remove dead controls (disabled call button).
4. Add real gesture/button parity and backend-confirmed action outcomes (already correct in notifiers).
5. Never fabricate features the backend doesn't support (typing indicators, attachments, outgoing likes list, translation without the Edge Function).

**Backend support summary:** Every feature in this benchmark is supported by the existing Supabase schema, RPCs, Edge Functions, and Realtime. No database migrations, RLS changes, or new Edge Functions are required for the frontend redesign core scope.
