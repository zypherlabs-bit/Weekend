# Phase K — Staging Migration Evidence

**Status: BLOCKED** (no staging project / no valid credential).
**Local equivalent: PASS.**

## 1. Local disposable PostgreSQL (17.11)

A disposable cluster was created on port 55432 (no Docker, no production access).
The Phase J harness applied migrations 039 and 040 to a Supabase-compatible
schema (roles `anon`/`authenticated`, `auth.uid()`, RLS, SECURITY DEFINER) and
all assertions passed. Both migrations were then applied a second time to prove
idempotency (REVOKE/GRANT/DO completed, self-verification passed).

The Phase K addendum extended this to both identity directions, `SELECT *`,
`WHERE`/`ORDER BY` on coordinates, non-granted column writes, a SECURITY DEFINER
distance RPC, reverse reporting, duplicate-across-category absorption,
per-reporter rate-limit isolation and rejected-target no-write. Every marker
passed.

Transcripts:

- `reports/phase_k/evidence/two_identity_harness.txt`
- `reports/phase_k/evidence/two_identity_harness_phase_k.txt`

## 2. Staging apply checklist (not executed)

1. Confirm staging project identity (`supabase projects list`, compare ref).
2. Confirm a current staging backup.
3. `supabase migration list --project-ref <staging-ref>` — confirm 039/040 are not applied.
4. Apply 039, verify, then 040 (`supabase db push` or SQL editor one file at a time).
5. Inspect grants: `has_table_privilege('authenticated','public.profiles','SELECT')` must be false.
6. Inspect the function: `\df+ public.submit_report`.
7. Run the migration self-verification DO blocks.
8. Record the output in this file.

No migration was applied to any live project in Phase K.
