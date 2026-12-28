# Performance Report — Weekend

**Date:** 2026-12-14 · **Verdict: NOT MEASURED.** No load test, device profile, or query-plan evidence exists. Nothing in this document claims capacity.

## What exists (host/build metrics only)

| Metric | Value | Source |
|---|---|---|
| Full Flutter test suite wall time | ~4.2 min (552 tests, this machine) | Local run 2026-12-14 |
| `flutter analyze` | ~50–100 s (warm) | Local run |
| Local DB suite (275 checks, PG17) | Minutes-scale, single-threaded psql replay | Local run |
| APK/AAB sizes | Recorded in `release/RELEASE_MANIFEST.md` (stale artifacts; fresh build pending EXT-06) | Existing |

Emulator cold-boot / splash timings recorded historically (72–130 s) are explicitly **not device-representative** and are not used here.

## What was NOT done

- No staging load test (no staging project — EXT-01). No concurrency, latency-percentile, or error-rate numbers exist; none are estimated.
- No on-device frame-time/memory/battery profiles (no devices — EXT-02).
- No `EXPLAIN ANALYZE` on production-like data volumes.
- Realtime reconnection, slow-network, and offline-recovery behaviours unmeasured on hardware.

## Optimisations already in code (unmeasured benefit)

Pagination caps on discovery/search (50/page server-side), bounded 50-message pages with stable cursors, image re-encode/downscale on upload, signed-URL photo delivery with client caching (`cached_network_image`), R8 minify/shrink, explicit column lists on PostgREST queries (no `select *` on hot paths after 046).

## Measurement plan (at STAGING GO)

1. Discovery RPC latency (p50/p95) at 1k/10k synthetic profiles, cold + warm cache; PostGIS `EXPLAIN ANALYZE` for `get_nearby_profiles`/`search_profiles`.
2. Message send→receive latency via Realtime under induced packet loss/rate limits; reconnection storm behaviour.
3. Cold start, login, first-frame on two physical devices (mid-range + flagship); PSS memory during long discovery scroll.
4. Upload pipeline time at 2 MB/5 MB on throttled uplink.
5. Record: concurrency model, percentiles, error rates, infra limits — then set acceptance targets. Targets below are **proposals for owner approval**, not results: discovery p95 < 800 ms (staging, warm), message delivery p95 < 2 s (same-region), cold start < 3 s to interactive on mid-range hardware.
