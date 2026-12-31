# Weekend — Nearby Discovery & Matching Architecture

**Date:** 2026-12-31
**Scope:** Location acquisition → discovery → like/pass → mutual match → chat → notifications.

## 1. Authoritative decision boundary

| Layer | Responsibility | NOT responsible for |
|---|---|---|
| **PostgreSQL (RPC + triggers)** | The single authority for eligibility, distance, mutual-match, block and age-floor decisions. | Nothing is deferred to the client. |
| **Flutter (repositories)** | Renders exactly what the RPCs return; sends the user's *own* filters and actions. | Never filters a downloaded list to widen/narrow results. |
| **Edge Functions** | Photo URL minting (`get-photo-urls`), FCM send. | No matching decisions. |

There is **one** server-side matching decision path: `record_like` → (AFTER INSERT trigger) `check_mutual_like`. Discovery is served by `get_nearby_profiles` (deck) and `search_profiles` (advanced search). No conflicting matching rule exists in Flutter or Edge Functions.

## 2. End-to-end journey

```
Registration (auth)
  └─ Profile creation           → profiles (+ user_settings via handle_new_user)
       ├─ gender (self)         → profiles.gender
       ├─ interested_in (self)  → profiles.interested_in text[]   (022)
       ├─ preferred_age_min/max → profiles.preferred_age_min/max  (001)
       └─ discovery prefs (transient) → DiscoveryPreferences (client), sent per RPC call
Location permission            → permission_handler (locationWhenInUse)
GPS acquisition                → geolocator.getCurrentPosition (medium accuracy, 10s timeLimit)
Location validation (client)   → LocationService: range checks, approximate grid
Geospatial persistence         → profiles.latitude/longitude (2km-grid APPROXIMATE)
                                  user_location_buckets.geohash_7 (crossed-paths)
Nearby discovery               → get_nearby_profiles(uuid, ...)  (031/042)
                                  ST_Distance(ST_Point(...)::geography)/1000
Advanced search                → search_profiles(...)             (031/034)
Eligibility filtering          → WHERE clause (server-side, mandatory)
Ranking                        → ORDER BY is_spotlit, distance, compatibility_score, last_active
Presentation                   → DiscoverDeck (Flutter), renders RPC rows only
Like / Pass                    → record_like(uuid, boolean, text) / record_pass (032/048)
Mutual-like detection          → check_mutual_like() AFTER INSERT trigger on likes (048)
Match creation                 → matches (unique user_a_id,user_b_id) + conversations
Chat                           → messages + enforce_message_rules (blocking/initiation/rate)
Notifications                  → notifications table + notify_on_like/notify_on_message + FCM
```

## 3. Key objects (latest authoritative definition)

| Object | Defined in | Notes |
|---|---|---|
| `likes` | 001, 032, 042 | `unique (liker_id, liked_id)` |
| `matches` | 001, 032 | `unique (user_a_id, user_b_id)` (ordered) |
| `conversations` | 001, 032 | `unique (match_id)` (048 adds index) |
| `get_nearby_profiles` | 031 + 042 (ban exclusion) | 9-arg overload |
| `search_profiles` | 031 + 034 | 21-arg overload |
| `record_like` | 032 + 048 (advisory lock) | 3-arg |
| `record_pass` | 026 | 2-arg |
| `check_mutual_like` | 032 + 048 | AFTER INSERT trigger |
| `enforce_message_rules` | 032 | message initiation/block/rate |
| `is_adult_user` | 028 | age floor (18+) |
| `caller_account_blocked` | 042/048 | ban exclusion |

## 4. Distance model

- Server-side PostGIS geodesic: `ST_Distance(ST_Point(lon,lat)::geography, ST_Point(lon,lat)::geography) / 1000`.
- The viewer's own stored coordinates are a **2 km grid approximation** (client self-obfuscation in `DiscoveryRepository.updateLocation`), so displayed distances are coarse by design (privacy), not a calculation defect.
- Privacy labels: `<1 km` → "Nearby"; `<10 km` → whole km; else 5 km steps (`distance_label`, migration 034, mirrored in `LocationService.formatDistanceWithAway`).
- Raw coordinates never cross the wire to another user; only `distance_km`/`distance_label` and `city`.

## 5. Eligibility predicate (server-enforced in `get_nearby_profiles`)

A candidate `p` is discoverable by viewer `v` iff ALL of:
1. `p.id <> v.id` (no self)
2. `p.is_active AND p.deleted_at IS NULL AND p.dating_profile_activated`
3. `p.display_name` non-empty
4. adult floor: `age(p.date_of_birth) >= 18`
5. viewer age range: `age(p) BETWEEN p_age_min AND p_age_max`
6. viewer gender preference: `p.gender = ANY(p_preferred_genders)` (when set)
7. not snoozed; not incognito (unless they liked the viewer)
8. recently-active window (when requested)
9. mode filter (nearby/global/city/crossed_paths/travel)
10. no block (either direction); no pass; no like; no report; no existing match
11. not banned/deleted (042: `caller_account_blocked` on the viewer side too)

## 6. Match predicate (server-enforced)

```
Match(A,B) ⇔ Like(A,B) AND Like(B,A)
           AND is_adult(A) AND is_adult(B)
           AND NOT Blocked(A,B) AND NOT Blocked(B,A)
           AND NOT Deleted(A) AND NOT Deleted(B)
```

**Defect (053, implemented not applied):** the current predicate is missing
`AgeCompatible(A,B)` and `GenderCompatible(A,B)` (mutual). See
`AGE_COMPATIBILITY_MATRIX.md` and `UNRESOLVED_ISSUES.md`.

## 7. Concurrency and uniqueness

- `likes` unique `(liker_id, liked_id)`; `matches` unique `(user_a_id, user_b_id)`; `conversations` unique `(match_id)`.
- `record_like` (048) takes `pg_advisory_xact_lock` keyed on the ordered pair so concurrent reciprocal likes cannot both miss the match (P1-4).
- `record_like` uses `INSERT … ON CONFLICT DO UPDATE` → idempotent re-like.

## 8. Blocking / reporting / safety

- Symmetric block checks precede discovery, like, match, and message writes.
- `enforce_message_rules` blocks both directions after a block; blocks also unwind matches (`enforce_block_unwind`).
- Reports are recorded server-side via `submit_report` (040); reporter identity is not exposed to the reported user.
- Ban/suspension: `auth_user_state` + `caller_account_blocked` exclude banned accounts from discovery and from acting.
