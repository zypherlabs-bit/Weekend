# Weekend Full Application Audit — Performance Audit

**Verdict: VERIFIED (code-level). Live load/performance testing not performed (no credentials / no hardware).**

## Discovery / swipe performance (code-level)

| Operation | Implementation | Complexity |
|---|---|---|
| Initial discovery load | Single `get_nearby_profiles` RPC | O(limit) with indexes |
| Next card | Paginated RPC (`p_limit`/`p_offset`) | O(limit) |
| Swipe submission | Single `record_like` RPC (atomic) | O(1) + advisory lock |
| Match creation | Inside `check_mutual_like` trigger (same txn) | O(1) |
| Match list | `get_matches_for_user` RPC | O(limit) |
| Message load | Cursor pagination `(created_at, id)` | O(limit) |
| Photo URLs | Batched `PhotoUrlService.resolve()` | O(paths) one call |

### Query efficiency
- Discovery excludes dealt/blocked/matched/deleted/banned via `NOT EXISTS` with indexed columns
- Distance computed server-side (PostGIS); no raw coordinates to client
- Photo URL resolution batched (one Edge Function call per page)
- No N+1 queries in Flutter (direct row mapping)

### Image performance
- `ImageOptimizer`: max 10MB upload, 8000px input cap, 2048px stored, JPEG quality 85, EXIF stripped
- Thumbnail tier produces much smaller file
- Disk cache cleared on account deletion
- Signed URLs 1-hour TTL (expire naturally)

### Memory
- Realtime channels owned and cancelled (no subscription leaks)
- `mergeChatMessages` bounded by id keying
- `loadMessagesPage` bounded to 50 per page
- Image cache bounded (cached_network_image)

## Not measurable locally
- Real-device swipe latency
- Initial discovery load time (no backend)
- Match creation latency (no backend)
- Concurrent synthetic traffic
- Memory leaks over long sessions
- CPU/battery impact

## Bottleneck risk (code-level)
- `get_nearby_profiles` correlated subqueries (primary photo, interests) per row — acceptable for page sizes <= 50
- Advisory lock on `record_like` serializes per-pair only; unrelated likes never contend
