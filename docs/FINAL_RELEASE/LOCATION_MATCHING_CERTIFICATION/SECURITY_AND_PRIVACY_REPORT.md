# Weekend — Security & Privacy Report (Location / Matching)

**Date:** 2026-12-31

## Coordinate privacy

- `profiles.latitude/longitude` store the **2 km-grid approximate** coordinate,
  never the raw GPS fix.
- Discovery/search RPCs return only `distance_km`/`distance_label`/`city`; raw
  coordinates never cross the wire to another user.
- Migration 046 revoked client `SELECT` on raw coordinate columns; only
  SECURITY DEFINER RPCs read them.
- `get_distance_to_user` returns a scalar distance, not coordinates.

## RLS / grants

- `get_nearby_profiles`, `search_profiles`, `record_like`, `record_pass`,
  `get_matches_for_user` are SECURITY DEFINER, `search_path`-pinned, granted
  to `authenticated` only.
- Helper functions (`is_adult_user`, `caller_account_blocked`, and the new
  `ages_compatible`/`genders_compatible` in 053) are revoked from clients.

## Threat tests (static / reason-based)

| Threat | Assessment |
|---|---|
| Arbitrary coordinate injection | mitigated — client stores its own approximate coord; no other user's coord is writeable; but no server-side finite/range validation on the self-reported coord (gap) |
| Location spoofing | inherent to client GPS; mitigated by 2 km grid + no raw-coordinate exposure; no server-side jump detection (gap) |
| Excessive location updates | `last_active_at` writes; no rate limit on `updateLocation` (gap) |
| Unauthorized discovery | RPC WHERE + RLS; ban/block/deleted exclusion |
| API param tampering | server re-validates age/gender/limit; `p_age_min` clamped to ≥18 |
| RLS bypass | SECURITY DEFINER + pinned search_path |
| Cross-account like | `auth.uid()` = `v_me`; self-like rejected |
| Duplicate match | `matches` unique constraint |
| Match IDOR | `assert_self` / member checks |
| Unauthorized conversation | `conversation_members` + block guard |
| Exact coordinate leakage | never selected for other users |
| Age manipulation | server computes age from DOB; no client DOB write |
| Block bypass | symmetric checks at every boundary |

## Verification status

- RLS/grants/privileges: **PASS (static)** — read across 002/036/038/046.
- Live negative/IDOR probes: **NOT TESTED** (no cluster); prior live read-boundary
  checks passed (see external blocker certification).
- Server-side coordinate validation/jump detection/update rate-limit: **gap**
  (documented, not implemented).
