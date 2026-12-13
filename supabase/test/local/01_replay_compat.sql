-- ============================================================
-- Replay compatibility for a from-scratch local database
-- ============================================================
-- The production project applied these migrations incrementally, with
-- operator cleanup in between. PostgreSQL cannot `create or replace` a
-- function when the OUT-column list changes, so a pure replay of 001-040
-- stops at 006. The functions below are all redefined by later migrations;
-- dropping them here reproduces the state production was in and does not
-- change the final schema or any privilege.
--
-- This file is ONLY for the disposable local harness.
-- ============================================================

\set ON_ERROR_STOP on

-- 003 -> 006 changed the OUT columns of these discovery RPCs.
drop function if exists public.get_nearby_profiles(
    uuid, integer, integer, double precision, text[], integer, integer, text
);
drop function if exists public.get_matches_for_user(uuid, integer, integer);

-- 006 grants UPDATE on these display fields, but 012 is the migration that
-- adds them. The live project had the columns before 006 ran (verified drift).
-- Add them with 012's exact definition so the later ADD COLUMN IF NOT EXISTS
-- is a no-op and the final schema is identical.
alter table public.profiles
    add column if not exists occupation text not null default '',
    add column if not exists education text not null default '',
    add column if not exists favorite_music text not null default '',
    add column if not exists ideal_weekend text not null default '';
