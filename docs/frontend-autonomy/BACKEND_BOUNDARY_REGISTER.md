# Backend Boundary Register

**Effective date:** 2026-12-09  
**Rule:** no file, external resource, schema, record, endpoint or security policy in this register may be modified during the frontend assignment.

## 1. Fully protected backend source and configuration

### Supabase — entire tree

Protect `supabase/**`, including untracked/generated/local content. This includes:

- `supabase/migrations/**` (001–038, every SQL migration)
- `supabase/migrations-held/**`
- `supabase/functions/**` (`account-deletion`, `date-ideas`, `get-photo-urls`, `icebreaker`, `passkey-authenticate`, `passkey-register`, `photo-verification`, `send-notification`, `serve-ad`, `translate-message`)
- `supabase/test/**` (RLS, orphan and security SQL tests)
- `supabase/config.toml`, `supabase/config.example.toml`, `supabase/.env.example`
- `supabase/.env`, `supabase/.temp/**` and any linked project refs/secrets

There are 55 tracked Supabase files at the audited revision. Directory-level protection intentionally covers future and untracked files too.

### Backend-affecting scripts and probes

Do not modify or execute against any environment:

- `scripts/audit_weekend_live.py`
- `scripts/live_supabase_e2e.py`
- `supabase_setup.ps1`
- Existing `tool/` scripts that query, seed, provision, migrate, inject, restore, create users, set passwords or inspect live data, including but not limited to `apply_*`, `db_query.*`, `*_migration*`, `live_*`, `probe_*`, `seed_*`, `setup_live_*`, `create_probe_account.py`, `authenticated_probe.py`, `dump_*`, `extract_client_rpcs.py`, `recover_newlines.dart`, `_restore_pipeline.*`, `_run_pipeline.*`, `_setup_schemas.sql` and `_inject_*`.
- Existing `tests/python/` backend/RLS/Supabase/security checks are not modified or run with live credentials.

Because `tool/` mixes safe asset/UI tools with backend-mutating tools, **every pre-existing file in `tool/` is protected by default**. Only newly created `tool/frontend_qa/**` is approved frontend tooling.

## 2. Remote backend resources — protected even without a local path

No agent may create, update, delete, seed, deploy or reconfigure:

- Supabase Postgres schemas, tables, views, functions/RPCs, triggers, indexes, constraints or extensions.
- Row Level Security policies, grants, roles or `search_path` settings.
- Auth users, identities, sessions, MFA factors, passkeys, providers or Auth configuration.
- Storage buckets, objects, signed-url policy or moderation state.
- Realtime publications/subscriptions on the server.
- Edge Functions, function secrets or deployment versions.
- Production or staging database records and production media.
- Firebase/FCM projects, credentials, topics or server configuration.
- API endpoints, request/response contracts, status/error contracts and server-side business rules.

Read-only use of the existing frontend integration during explicitly authorised staging tests is separate from mutation; production probes and record creation are not authorised.

## 3. Admin application mixed-ownership protection

The complete `admin/**` tree is left untouched in this assignment because it combines frontend components with server-only code and shared dependencies.

Specific protected server/backend areas include:

- `admin/src/lib/**` (admin auth, sessions, crypto, rate limiting, data stores, evidence and configuration)
- `admin/src/app/**/actions.ts`
- `admin/scripts/**`
- `admin/data/**`, `admin/.data/**`
- `admin/.env.local` and every other env/secret file
- `admin/package.json` and `admin/package-lock.json` (shared client/server dependency boundary)

Admin UI was inspected and baseline-tested, but no admin source, configuration or dependency remediation is attempted without a separately approved ownership split.

## 4. Credentials, signing and generated sensitive configuration

Never read into logs, edit, regenerate or commit:

- `.env`, `.env.local`, `.env.production`, `admin/.env.local`
- `android/key.properties` and all keystores/certificates
- Any `google-services.json`, `GoogleService-Info.plist`, service-role key or Firebase private key discovered later
- `lib/firebase_options.dart` and backend environment identifiers (generated integration configuration)
- `.vscode/launch.json` if it contains backend credentials
- `.github/workflows/release.yml` and deployment/signing workflows (no releases or deployments)

`android/key.properties.example` may be inspected as documentation but is not needed for this assignment. Placeholder-only examples for the OpenCode development provider belong under `.opencode/`, never in Dart or Android application configuration.

## 5. Contract-sensitive frontend files (modifiable only without contract change)

These are frontend files, not backend files. They may be changed only for a demonstrated frontend defect while preserving all integration semantics:

- `lib/config/supabase_config.dart`
- `lib/repositories/**`
- `lib/models/**`
- `lib/providers/**`
- `lib/services/**`
- `lib/routing/vpn_route_guard.dart`
- `lib/features/security/**`
- `lib/features/auth/**`
- Android/iOS permission manifests and method channels

No change to authentication mechanisms, RPC names, endpoints, serialised keys, model shapes, RLS assumptions or server error handling is permitted. Prefer leaving these files unchanged unless evidence requires a frontend-only correction.

## 6. Approved frontend/test/tooling scope

Subject to preserving unrelated user work:

- `lib/features/**` presentation and frontend interaction code
- `lib/widgets/**`, `lib/core/theme/**`, `lib/core/widgets/**`
- `lib/theme/**`, `lib/routing/app_router.dart` (not a router replacement)
- `test/**` unit/widget tests and explicitly staging-only integration test code
- `assets/**`
- `android/**` and `ios/**` frontend host configuration, excluding secrets/signing and backend identifiers
- `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`
- `.github/workflows/ci.yml` and new frontend-only CI workflows
- New `.opencode/**` development-agent configuration
- New `tool/frontend_qa/**`
- New `docs/frontend-autonomy/**`

## 7. Ownership decisions that prevent ambiguity

- `app/` native Kotlin prototype: **untouched**; no confirmed build ownership.
- Existing `scripts/`: **untouched**.
- Existing `tool/`: **untouched**, except the new isolated `tool/frontend_qa/` subdirectory.
- `tests/python/`: **untouched**; Flutter/admin tests are the executable frontend baseline.
- `admin/`: **untouched**, including its vulnerable shared dependencies; findings are reported rather than fixed by guessing server impact.
- Existing modified/untracked user docs and `test/integration/`: preserved. Any new test is added under a distinct filename.

## 8. Compliance verification procedure

At every audit checkpoint run:

```powershell
git diff --name-only
git diff --cached --name-only
git status --short
```

The changed-file set must contain only approved frontend/test/tooling/report paths and pre-existing user modifications. A backend path appearing in a new diff is a stop condition: report the exact path and change, and do not automatically revert user-owned work.

External backend compliance is also behavioural: no Supabase migrations, Edge Function deploys, live seed/probe scripts, production account creation or production data mutation may be run.
