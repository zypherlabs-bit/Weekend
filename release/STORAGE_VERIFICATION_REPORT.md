# Weekend — Storage Verification Report

**Date:** 2026-12-20 (superseded 2026-12-21)
**Status: RESOLVED — the "missing bucket" was a FALSE POSITIVE.**

> **Correction (2026-12-21):** With a valid Management API token and the
> service-role key, the `profile-photos` bucket is present and correctly
> configured (private, 10 MB, `image/jpeg|png|webp`, created 2026-09-20). The
> prior `NoSuchBucket` was the Storage service's anti-enumeration response to the
> anon key — a private bucket is hidden from anon by design. A live upload test
> (synthetic JPEG, probe account) passed: upload 200, `profile_photos` insert
> 201, read-back `approved`, order/primary OK. **No bucket creation was needed.**
> See `PRODUCTION_CONFIGURATION_REPORT.md`.

## Application expectation (verified from source)

- Bucket name is `profile-photos`, defined once in
  `lib/config/supabase_config.dart:23` (`SupabaseConfig.storageBucket`).
- Upload: `lib/repositories/profile_repository.dart` →
  `client.storage.from(SupabaseConfig.storageBucket).uploadBinary(…)` then a
  `profile_photos` row insert (`moderation_status='pending'`).
- Verification selfies: `lib/repositories/engagement_repository.dart` uses the
  same bucket under `$userId/verification/…`.
- Download: `lib/services/photo_url_service.dart` does NOT read the bucket
  directly; it asks the `get-photo-urls` Edge Function for short-lived signed
  URLs (private bucket), enforcing approved-photo/ownership checks server-side.
- Folder structure: `<user_id>/<file>` — the ownership policy keys on
  `(storage.foldername(name))[1] = auth.uid()::text`.
- Delete: `client.storage.from(…).remove([path])` for own photos; the
  account-deletion function walks the `<user_id>/` prefix (depth ≤ 6, 5000 cap).

## Required bucket configuration (prepared, awaiting approval)

| Property | Value |
|---|---|
| ID / name | `profile-photos` |
| Public | `false` (private) |
| `file_size_limit` | 10485760 (10 MB) |
| `allowed_mime_types` | `image/jpeg`, `image/png`, `image/webp` |

Defined by `supabase/migrations/004_storage_policies.sql`:
```sql
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-photos','profile-photos',false,10485760,
        array['image/jpeg','image/png','image/webp'])
on conflict do nothing;
```
plus `storage.objects` RLS policies (upload/read/update/delete scoped to the
owner folder, with read gated on `moderation_status='approved'`).

## Ownership / isolation review

- Upload/update/delete policies require `auth.uid() = owner folder`.
- Read policy requires an approved `profile_photos` row or folder ownership.
- No policy grants another user the ability to overwrite or delete another
  user's photos.
- Bucket is private; no public access is introduced.

## Current production state (live, 2026-12-20)

- `GET /storage/v1/bucket/profile-photos` → `NoSuchBucket` (S3).
- Authenticated bucket list → `[]` (no buckets).
- Fetching a known photo path → `NoSuchBucket`.

## Verification plan (post-creation, using only probe accounts + synthetic images)

1. Bucket exists and `public = false`.
2. Upload JPEG / PNG / WebP succeed; unsupported MIME (e.g. `image/gif`) rejected.
3. File > 10 MB rejected.
4. Authenticated upload to own folder succeeds; upload to another user's folder
   rejected.
5. Unauthorized (anon) upload/download rejected.
6. Signed-URL download via `get-photo-urls` returns only approved/own photos.
7. Replace primary photo and delete a photo work.
8. No existing customer data is touched.

## Result

**BLOCKED — NOT EXECUTED.** All steps require the bucket to exist and a valid
Management API token / owner dashboard action. See
`OWNER_DECISIONS_REQUIRED.md` §2.
