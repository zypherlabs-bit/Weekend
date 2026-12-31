# Weekend — Location Accuracy Report

**Date:** 2026-12-31

## Acquisition path

- `permission_handler` (locationWhenInUse) → `geolocator.getCurrentPosition`
  (medium accuracy, 10 s timeLimit) → geohash + approximate-grid persist.
- Fallbacks: `getLastKnownPosition`, `isLocationServiceEnabled` checks.
- iOS permission path present in code but not exercised (no iOS device).

## Coordinate validation (client `LocationService`)

- Latitude must be within −90..+90; longitude −180..+180.
- Non-finite values are rejected by the geolocator return (no NaN path
  observed); no explicit finite check exists in `updateLocation` (see
  unresolved issues — a defensive server-side check is absent too).
- Impossible jumps / staleness: not detected beyond the geolocator's own
  `distanceFilter`; the client persists whatever it receives (self-reported).
  See UNRESOLVED_ISSUES.md.

## Freshness policy

- `profiles.last_active_at` is updated on each `updateLocation`.
- Discovery can filter by `p_last_active_hours`; `is_online` requires a 5-minute
  window.
- There is **no** enforced "location age" ceiling that treats a coordinate
  older than N hours as non-fresh for discovery. The 2 km grid is a privacy
  measure, not a freshness policy. Documented gap.

## Accuracy policy

The client stores a **2 km-grid rounded** coordinate (privacy), so every
computed distance carries ±~2 km uncertainty. Displayed distances are already
coarsened to bands. The boundary inclusion is inclusive (`<=`) on the coarse
coordinate. No additional false-precision correction is applied.

## Verification status

- `isWithinRadius` / `distanceInKm` / `toApproximateCoordinates` / geohash:
  **PASS** (unit, `location_service_test.dart`, `geohash_test.dart`).
- Freshness/staleness enforcement: **NOT IMPLEMENTED** (gap).
- Finite-coordinate / jump detection: **NOT IMPLEMENTED** (gap).
