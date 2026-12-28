# Android Security Audit — Weekend

**Date:** 2026-12-14 · **Scope:** `android/app` (Gradle, manifest, network config, ProGuard), Flutter embedding behaviour, SDK pins. Device testing: **none executed** (EXT-02) — everything below is static/config verification.

## Verified configuration

| Area | State |
|---|---|
| Application ID | `com.zypherlabs.weekend` (namespace + applicationId, Gradle) |
| SDK levels | minSdk **24** (explicit; Credential Manager floor), target/compile **36** via pinned Flutter 3.41.9 (CI-pinned) |
| Cleartext | `usesCleartextTraffic="false"` + network-security-config denies cleartext globally/per-domain; **system CAs only** (user MITM CAs rejected even in debug-overrides) |
| Backup | `allowBackup="false"`; backup rules exclude secure prefs/sharedprefs (dead pre-API-31 config coexists — D5, harmless while false) |
| Exported components | Only `MainActivity` (launcher + autoVerify RP-host VIEW filter placeholder `${weekendRpId}`) |
| Permissions | INTERNET, ACCESS_NETWORK_STATE, CAMERA (QR), COARSE+FINE location, POST_NOTIFICATIONS, USE_BIOMETRIC (+legacy USE_FINGERPRINT). **No** storage/contacts/background-location. `RECORD_AUDIO` **removed** this pass (dead voice service deleted, FL-13) |
| Signing guard | Release build **throws** without complete `key.properties` unless explicit debug opt-in (loud, non-distributable); keystore/key.properties gitignored + untracked |
| R8 | `isMinifyEnabled` + `isShrinkResources` on; legacy R8 mode + broad keeps (D4, accepted) |
| Wrapper | Gradle 8.14 with `distributionSha256Sum` pinned (this pass, D2) |
| Dependencies | AGP 8.11.1 / Kotlin 2.2.20 exact; repos google()+mavenCentral() only; Guava 33.7.2-android constraint fixes GHSA-xxph-c9ww-hj94 |
| WebAuthn RP | Derived from `SUPABASE_URL` at build; release CI requires it (`PASSKEY_REQUIRE_RP_ID=true`) — local/CI verification builds may carry empty RP host (D3, unpublished artifacts only) |
| Screenshots | `FLAG_SECURE` + recents suppression on non-debuggable builds (MainActivity) |

## Findings disposition

| ID | Sev | Status |
|---|---|---|
| D1 No Play Integrity | Medium | **Decision required** (register): cloned/modded clients with the public anon key get full client API access (RLS still applies). Integrating Play Integrity = new dependency + server-side verdict checks. Owner/product decision before PUBLIC RELEASE |
| D2 Wrapper checksum | Low | **Fixed** |
| D3 Empty RP-ID in verification builds | Low | Accepted (release path gated; artifacts never published) |
| D4 ProGuard blanket keeps | Low | Accepted (obfuscation weakened, not a vuln) |
| D5 Dead backup config | Low | Accepted (`allowBackup=false` dominates; revisit if ever flipped) |
| D6 targetSdk indirection | Info | Accepted (Flutter pinned in CI; pin literals at next toolchain bump) |
| FL-18 FINE_LOCATION breadth | Low | Accepted with justification (precise fix centres distance math server-side; only 2 km-grid values stored). Play declaration review tracked |
| FL-17 Session storage (SharedPrefs default) | Low | Accepted residual; secure-storage adapter planned (tracker) |

## Compatibility

No physical-device testing has ever been executed (all historical device evidence is emulator). Claims of wide API-range support must not be made until EXT-02 completes: install, upgrade-from-2.9.3, passkey/biometric ceremonies, location denial/unavailable, camera QR, notifications, background FCM (requires Firebase config — currently inert, see privacy doc). Emulator runs do not satisfy the gate.
