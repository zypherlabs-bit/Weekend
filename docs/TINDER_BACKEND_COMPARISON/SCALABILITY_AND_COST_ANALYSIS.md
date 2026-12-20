# Scalability & Cost Analysis — Weekend

**Date:** 2026-12-20
**Status:** Planning model only. No claim of actual traffic. No load test was run against a live project (see `PERFORMANCE_TEST_REPORT.md`).

---

## 1. Architecture as-is

Single Supabase project (managed PostgreSQL 15+PostGIS + PostgREST + Realtime + Storage + Edge Functions). No self-managed services. No Kafka/Redis/Kubernetes. Data is relational; discovery is a single-node geospatial query.

---

## 2. Growth scenario modelling

### Assumptions (per active user, per day)
- Discovery fetches: 20 sessions/day, 20 profiles each (server caps 50/page)
- Swipes: 100/day (like+pass)
- Matches: ~1/day per 20 active users → 0.05/day
- Messages: 5/day
- Photos: 4 stored (compressed ~150 KB avg after client resize)
- Notifications: ~6/day

### Estimated steady-state load

| Registered users | Active (10%) | Swipes/day | Discovery rows/day | Msgs/day | DB size (profiles+photos) | Storage (photos) |
|---|---|---|---|---|---|---|
| 1,000 | 100 | 10k | 2k | 500 | ~0.2 GB | ~60 MB |
| 10,000 | 1,000 | 100k | 20k | 5k | ~2 GB | ~0.6 GB |
| 100,000 | 10,000 | 1M | 200k | 50k | ~20 GB | ~6 GB |
| 1,000,000 | 100,000 | 10M | 2M | 500k | ~200 GB | ~60 GB |
| 10,000,000 | 1,000,000 | 100M | 20M | 5M | ~2 TB | ~600 GB |

> These are order-of-magnitude planning figures. Supabase managed Postgres comfortably handles the 100k-user tier; 1M+ users requires connection pooling (Supabase PgBouncer/Supavisor), read replicas, and storage CDN tuning, not new services.

---

## 3. Bottlenecks & thresholds

| Component | Bottleneck | Threshold where it bites | Mitigation (only when measured) |
|---|---|---|---|
| **Discovery query** (`get_nearby_profiles`) | Per-candidate `NOT EXISTS` on likes/passes/matches/reports + correlated `ST_Distance` | 100k+ actioned profiles/caller (Tinder hits this at ~10k and uses Roaring bitmaps) | Compress exclusions (bitmap/roaring or a per-user `dealt` table); precomputed distance buckets |
| **Geospatial index** | GIST on `ST_Point(lon,lat)::geography` is correct but single-node | 10M+ users | PostGIS partitioning or geosharding (S2/H3); **not before** |
| **Connection pool** | PostgREST/pooler connection count | hundreds of concurrent clients | Supavisor/PgBouncer (Supabase-managed) |
| **Realtime** | `supabase_realtime` WAL fan-out per subscriber | high concurrent chats | channel batching; no change now |
| **Match race** | (fixed 048) advisory lock serialises per pair | only pairs that like each other concurrently | already handled |
| **Notifications** | per-message trigger fan-out | fine; FCM disabled anyway | rate-limit edge (residual F14-R) |
| **Storage/image delivery** | private bucket + signed URLs (1h cache client-side) | fine | Supabase CDN |
| **Edge functions** | Gemini-backed functions have **no per-user rate limit** | cost abuse | per-user buckets (residual F14-R) |

---

## 4. Recommended infrastructure — and why almost none of it is needed now

The task explicitly forbids introducing Kafka/Redis/Kubernetes "merely because they are popular". Assessment:

| Component | Needed? | Why / why not |
|---|---|---|
| **Read replica / Supavisor pooler** | At 1M+ users | Measurable query contention; Supabase-native, low ops |
| **PostGIS geo-sharding** | At 10M+ users | Tinder's Elasticsearch geosharding solves a scale Weekend will not hit in closed testing |
| **Redis deck cache** | Not now | Weekend's deck is a direct query (≤50 rows); caching would add staleness without a measured latency problem |
| **Message/worker queue (Kafka)** | Not now | No async pipeline requires it; deletion is synchronous and idempotent |
| **Kubernetes** | Never | Supabase is managed |
| **CDN** | Already | Supabase Storage CDN (config) |
| **APM / monitoring** | Now | Supabase dashboards + Sentry-style error capture are cheaper than bespoke infra |

### Cost estimate (rough, Supabase Pro pricing class, USD/mo)

| Tier | Pro plan | +Storage | +Compute | Notes |
|---|---|---|---|---|
| 1k–100k users | ~$25 | ~$5–15 | included | Pro tier suffices |
| 1M users | $25 + usage | ~$50–150 | read replica + pooler | consider Team plan |
| 10M users | custom | — | — | geo-sharding + dedicated infra; **not applicable to this product stage** |

---

## 5. Conclusion

Weekend's **single-node Supabase design is correct and cost-efficient for 1k–100k registered users** (the plausible closed-testing → launch range). The only load-bearing improvements worth doing *before* that ceiling are the residuals already tracked (F14-R edge rate limits, FL-08 per-user query budgets). Geosharding/Redis/Kafka are justified only at the 1M+ tier and are explicitly **not recommended now**.
