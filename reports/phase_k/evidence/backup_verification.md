# Backup verification

**Status: NOT VERIFIED.**

No Supabase Management API or database credential is valid in this
environment (both stored tokens return HTTP 401; the direct database host does
not resolve), so the latest production backup, its timestamp, integrity and
restore procedure could not be inspected or test-restored.

A backup must not be treated as verified because a backup job reports success.
Before any production migration: confirm the latest backup in the Supabase
dashboard, record its timestamp, and perform a restore test into an isolated
project.
