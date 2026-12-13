# Phase K — Production Post-Deployment Verification

**Status: NOT EXECUTED** (no deployment).

Checklist to complete after an approved production deployment:

## SEC-01

- [ ] Unauthenticated access to profiles coordinates denied.
- [ ] Account C cannot read account D's raw coordinates (REST, views, RPCs).
- [ ] Account D cannot read account C's raw coordinates.
- [ ] Public profile columns still readable.
- [ ] Cross-account coordinate writes denied (0 rows).
- [ ] Owner-only coordinate update still works.
- [ ] Discovery RPC still returns distance, never coordinates.

## F-022

- [ ] Valid active target accepted and report persisted.
- [ ] Deleted/banned/unknown/null target rejected.
- [ ] Self-report rejected.
- [ ] Invalid category rejected.
- [ ] Duplicate prevention works.
- [ ] Rate limiting works.
- [ ] Unauthenticated caller rejected.
- [ ] Reports remain private to authorised roles.

## Application health

- [ ] Discover loads.
- [ ] Report submission succeeds in the app.
- [ ] No new errors in Supabase logs or the Edge Function logs.

If any check fails: mark the release **NO-GO**, investigate, prepare a
corrective migration, obtain approval, re-test.
