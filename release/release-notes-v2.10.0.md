# Weekend v2.10.0 release notes (artifact build; not published)

## Highlights

- **V-05 fixed:** `public.profiles` INSERT is now column-scoped. Clients can only
  supply their own `id` and the 25 user-editable profile columns; backend-owned
  fields (`is_active`, `deleted_at`, `verification_status`, `trust_score`,
  `profile_completion`, `has_minimum_photos`, `referral_code`, timestamps) can
  no longer be injected. The orphan-recovery save path and the signup trigger
  are preserved.
- **V-06 fixed:** profile-photo storage policies now apply to `authenticated`
  only (anonymous access removed), and approved photos are readable only while
  the owner is active, not deleted, not banned and not blocked. The
  `get-photo-urls` Edge Function enforces the same rules and validates object
  paths (no `.`/`..` segments).
- **V-03 documented:** `spatial_ref_sys` is vendor-owned (`supabase_admin`) in
  production. Customer migrations cannot revoke its grants; tracked as an
  accepted vendor exception with held migration 029.

## Verification

- Local real-schema suite: **252 SQL checks passed, 0 failed**; 12 PostgREST
  assertions passed. Full migration chain 001→045 replayed; 045 re-applied for
  idempotency.
- Flutter: `flutter analyze` clean; **543 tests passed, 36 skipped**.
- Admin: typecheck, unit tests and production build passed.
- Signed APK/AAB built with the established release identity and verified.

## Known limitations

- No staging Supabase project is available in this environment, so live auth,
  storage, realtime, Edge Function and account-deletion tests were **not
  executed**.
- No production deployment was performed or authorized.
- Dependency advisories remain in the admin toolchain (major upgrades needed);
  see `reports/release_v2.10/DEPENDENCY_SECURITY_REGISTER.md`.
- Signed Android artifacts are not published: no tag and no GitHub release.
