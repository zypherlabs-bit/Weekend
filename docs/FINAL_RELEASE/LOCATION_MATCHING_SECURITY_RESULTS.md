# Weekend — Location & Matching Security Results (Disposable PostGIS)

**Date:** 2027-01-01
**Environment:** disposable Docker PostGIS (PostgreSQL 17.12 / PostGIS 3.7.0),
database `weekend_replay`, synthetic accounts A–K only.

## Method

SQL real-schema harness (`supabase/test/local/`) exercising RLS and grants as the
API roles (`anon`, `authenticated`, `service_role`) via `harness.act()` JWT-GUC
emulation. No live Supabase project, no real accounts.

## Results (all PASS)

| Area | Checks | Result |
|---|---|---|
| RLS / authorization matrix | 79 | 79 PASS |
| SEC-01 coordinate privacy | 45 | 45 PASS |
| F-022 reporting target eligibility | 21 | 21 PASS |
| V-05/V-06 media/insert scope | 33 | 33 PASS |
| Discovery exclusions (blocked/deleted/banned/inactive) | 23 | 23 PASS |
| Blocks / unmatch | 28 | 28 PASS |
| Account deletion ownership + cascade | 27 | 27 PASS |
| Mutual compatibility (053) | 7 | 7 PASS |
| Coordinate integrity/freshness (054) | 5 | 5 PASS |
| Spatial index / distance (055) | 5 | 5 PASS |

## Key verified guarantees

- Account A cannot read B's raw latitude/longitude (SEC-01).
- Anonymous users cannot read protected records.
- Cross-account UPDATE/INSERT/DELETE denied.
- Blocked users cannot interact; blocking unwinds matches/conversations.
- Deleted/banned accounts are excluded from discovery and cannot match.
- One-sided likes never create a match; an age-incompatible mutual like creates
  **no** match (053).
- `delete_user_account` is service_role-only after 052.
- Raw coordinates are never returned by discovery RPCs.

## NOT TESTED

- Live HTTP/PostgREST REST probes (SQL-level only in this run).
- Rate limiting at the network/IP layer.
- Physical-device FCM delivery.

## Conclusion

No critical or high security finding in the location/matching engine on the
disposable schema. All authorization checks pass at the SQL/RLS level.
