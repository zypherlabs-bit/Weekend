# Weekend — Security Audit Report

**Date:** 2026-12-20
**Scope:** client source, Android project, git-ignored config, dependencies, and
live production behaviour via read-only/guarded probes.

## Results

| # | Area | Result |
|---|---|---|
| 1 | Hardcoded secrets in `lib/` | **PASS** — no service-role key, JWT secret, private key, or token |
| 2 | Service-role key in Flutter/APK | **PASS** — absent; `service_role` marker not found in APK binary |
| 3 | `.env` / `supabase/.env` | **PASS** — anon key only; no service-role key; `supabase/.env` absent |
| 4 | Anon key scoping | **PASS** — JWT `ref` = `ocypgybqfushqfzisnvs`, role `anon` |
| 5 | RLS (anon) | **PASS** — private tables return 401 to anon |
| 6 | RLS (object ownership) | **PASS** — foreign photo set-primary → 403 |
| 7 | Anti-enumeration | **PASS** — recover 200 `{}`; bad creds 400; bad OTP 403 |
| 8 | Storage access | **FAIL** — `profile-photos` bucket missing (photo upload broken) |
| 9 | Input validation | **PASS** — RPC guards (adult, FK, ownership) fire correctly |
| 10 | Debug logging | **PASS** — no credentials/passwords/tokens logged |
| 11 | Network security config | **PASS** — cleartext disabled, system trust only |
| 12 | Certificate pinning | **NOT IMPLEMENTED** — system trust anchors only |
| 13 | Android backup | **PASS** — `allowBackup=false`; secure prefs/DB excluded |
| 14 | Android permissions | **PASS** — minimal (no RECORD_AUDIO, no storage) |
| 15 | Exported components | **PASS** — only MainActivity (launcher) + WebAuthn intent |
| 16 | Dependency scan (`flutter pub outdated`) | **PASS (no known CVE)** — Guava pinned to 33.7.2-android (GHSA-xxph-c9ww-hj94); several minor version lags only |

## Live security findings

- Anonymous probes confirm private tables are not readable by anon.
- Authenticated probes confirm ownership guards and service-role-only RPCs are
  denied to `anon`/`authenticated` where intended.
- No secret or credential exposure was found in source, git-ignored config, or
  the built APK.

## Limitations

- This is static analysis + live anon/authenticated probing, **not** a
  penetration test.
- Management-API-backed schema/RLS introspection was blocked by a stale token
  (401), so full policy enumeration could not be performed.
- Certificate pinning is not enabled.

## Conclusion

No secrets or credential-exposure defects found. RLS, ownership, and
anti-enumeration behave correctly live. The sole security-relevant defect is
the missing `profile-photos` storage bucket, which removes the storage
destination the RLS policies protect (B1 in the certification).
