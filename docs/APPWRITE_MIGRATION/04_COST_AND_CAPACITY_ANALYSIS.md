# Weekend — Cost & Capacity Analysis (Phase 3)

**Date:** 2026-12-31
**Caution:** Platform pricing changes frequently. Figures below are a
directional analysis based on public pricing as of this date and must be
re-confirmed before any commitment. Usage estimates are conservative for a
dating app (photos dominate storage/bandwidth).

## Assumptions

- Profile photos: ~6 images/user, ~1.5 MB stored each (compressed).
- Active discovery: a subset of users querying nearby profiles.
- Realtime: chat among matched users.
- Database: the same 49-table schema + PostGIS.

## Estimated monthly infrastructure cost (USD, directional)

| User count | Supabase (Pro/Scale) | Appwrite A (TablesDB) | Appwrite B (Auth + Managed PG) |
|---|---|---|---|
| 1,000 | ~$25 | ~$15–25 | ~$25–45 |
| 10,000 | ~$25–50 | ~$15–50 | ~$45–100 |
| 50,000 | ~$50–100 | ~$50–150 | ~$100–250 |
| 100,000 | ~$100–300 | ~$150–400 | ~$250–700 |
| 500,000 | ~$300–900 | ~$400–1,500 | ~$700–2,000 |
| 1,000,000 | ~$900–2,500 | ~$1,500–4,000 | ~$2,000–6,000 |

**Drivers:**
- **Storage + bandwidth** dominate at scale and are roughly comparable.
- **Approach B** adds a managed-PostgreSQL charge and (critically) a
  **PostGIS-availability premium/uncertainty**; PostGIS is not a standard
  managed-PostgreSQL feature on every provider, and enabling it may not be
  possible at all.
- **Functions/executions** for the 16 Edge Functions are comparable.

## Non-infrastructure cost (the decisive factor)

| Item | Estimate | Note |
|---|---|---|
| Rewrite 317 RLS `auth.uid()` references | 4–8 engineer-weeks | high regression risk |
| Port 16 Edge Functions | 2–4 engineer-weeks | |
| Re-implement matching triggers + advisory locks (Approach A) | 4–8 engineer-weeks | Approach B keeps SQL |
| Auth migration (passkey re-enrol, session reset) | 1–3 engineer-weeks + user friction | lossy |
| Data migration + integrity verification (49 tables + storage) | 2–4 engineer-weeks | |
| Security re-certification (live) | 2–4 engineer-weeks | |
| **Total engineering** | **~15–31 engineer-weeks** | one-time, high |

## Conclusion

- There is **no clear cost reduction**; Approach B is likely **more expensive**
  at the infrastructure layer and both approaches carry a large one-time
  engineering cost.
- The migration is **not financially justified** to fix a Low–Medium severity,
  zero-user-data vendor issue (EXT-04).

The recommended path — stay on Supabase and execute the EXT-04 vendor action —
is both lower-cost and lower-risk.
