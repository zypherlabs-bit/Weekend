# Release Signing Verification — Weekend

**Application ID:** `com.zypherlabs.weekend` (never changed)
**Release version:** `2.9.0` / `versionCode` 20

---

## 1. Signing configuration (verified in source)

| Item | Value | Source | Verified |
|------|-------|--------|----------|
| `applicationId` / `namespace` | `com.zypherlabs.weekend` | `android/app/build.gradle.kts:149,133` | PASS — read |
| Keystore file | `android/weekend-release-keystore.jks` | `android/key.properties` `storeFile` | PASS — file present |
| Keystore path resolution | relative to `android/` root | `build.gradle.kts` `File(rootDir, raw)` | PASS — read |
| Key alias | `weekend-release-key` | `android/key.properties` `keyAlias` | PASS — read |
| `storePassword` | set (value withheld) | `android/key.properties` | PASS — present (not logged) |
| `keyPassword` | set (value withheld) | `android/key.properties` | PASS — present (not logged) |
| Release signing guard | fails unless `key.properties` complete | `build.gradle.kts` lines 205-267 | PASS — read |
| `-PallowDebugSigning` | NOT used for release | build command | PASS — not used |

**Passwords:** never logged, never committed, never included in this report. `key.properties`, `*.jks`, `*.keystore` are all git-ignored.

---

## 2. Build requirement

Signed release artifacts must be produced with:

```
flutter build apk --release \
  --dart-define=SUPABASE_URL="https://ocypgybqfushqfzisnvs.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  -PSUPABASE_URL="https://ocypgybqfushqfzisnvs.supabase.co" \
  -PPASSKEY_REQUIRE_RP_ID=true

flutter build appbundle --release \
  --dart-define=SUPABASE_URL="https://ocypgybqfushqfzisnvs.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  -PSUPABASE_URL="https://ocypgybqfushqfzisnvs.supabase.co" \
  -PPASSKEY_REQUIRE_RP_ID=true
```

`--dart-define=SUPABASE_ANON_KEY` and `-PSUPABASE_ANON_KEY` must come from a local secret/environment variable, never committed.

---

## 3. Certificate continuity (BLOCKED — requires built artifacts)

The following must be compared once the APK and AAB are built:

| Artifact | Command | SHA-256 fingerprint | Subject | Matches v2.8.6? |
|----------|---------|---------------------|---------|-----------------|
| Existing v2.8.6 APK (reference) | `apksigner verify --print-certs` | `15b2f91a…c2594` | `CN=Weekend, O=ZypherLabs` | — (reference) |
| New v2.9.0 APK | `apksigner verify --verbose --print-certs app-release.apk` | PENDING | PENDING | BLOCKED |
| New v2.9.0 AAB | `keytool` / `jarsigner` on extracted `base.apk` | PENDING | PENDING | BLOCKED |

**Recorded v2.8.6 reference fingerprint:** SHA-256 `15b2f91a…c2594`, subject `CN=Weekend, O=ZypherLabs` (per `OWNER_ACTIONS_2_9_0.md` §A3).

**Decision rule:** If the new APK/AAB signing certificate SHA-256 does not match the Play Console upload identity for `com.zypherlabs.weekend`, stop publication and report the mismatch. Never regenerate the key to force a match.

**Status:** BLOCKED — no signed artifacts exist yet.

---

## 4. Update compatibility

The new APK (`versionCode` 20) signed with the same certificate as v2.8.6 (`versionCode` 19) installs as an in-place update over the existing `com.zypherlabs.weekend` installation. Existing accounts and server-side data are untouched.

**Status:** BLOCKED — requires a device with a prior install to verify.

---

## 5. Checksums (to be produced after build)

| Artifact | SHA-256 |
|----------|---------|
| `Weekend-v2.9.0-release.apk` | PENDING |
| `Weekend-v2.9.0-release.aab` | PENDING |
