# Play Store Release Report — Weekend

**Application ID:** `com.zypherlabs.weekend` (existing listing preserved — no new listing created)
**Release version:** `2.9.0` / `versionCode` 20
**Previous production release:** v2.8.6 / `versionCode` 19 / `versionName` 2.8.6
**Signing:** production release key (certificate continuity to be verified — see `docs/RELEASE_SIGNING_VERIFICATION.md`)

---

## 1. Listing identity (to be confirmed in Play Console)

| Field | Value | Status |
|-------|-------|--------|
| Package name | `com.zypherlabs.weekend` | PASS — source + manifest |
| Current production versionName | 2.8.6 | to confirm in Play Console |
| Current production versionCode | 19 | to confirm in Play Console |
| New versionCode | 20 (> 19, valid upgrade) | PASS — source |
| Target API / targetSdk | `flutter.targetSdkVersion` | to confirm meets Play requirement |
| Upload certificate | production key | BLOCKED — verify in Play Console |
| Play App Signing | enabled | to confirm in Play Console |

**Rule:** Do not create a second application listing. Do not change the package name. Do not publish a debug-signed artifact.

---

## 2. AAB prepared for the existing listing

The release AAB (`Weekend-v2.9.0-release.aab`) is built signed with the production key and versionCode 20, ready to upload to the existing `com.zypherlabs.weekend` track.

**Status:** BLOCKED — AAB not yet built (Gradle/pwsh environment issue).

---

## 3. Store listings & declarations (owner actions — unchanged from v2.8.6)

| Item | Status | Notes |
|------|--------|-------|
| Privacy policy URL | to confirm | `docs/privacy.md` |
| Terms URL | to confirm | `docs/terms.md` |
| App access instructions | to confirm | for reviewer sign-in |
| Data Safety declarations | to confirm | `docs/google-play-data-safety.md`; FCM token must be declared if remote push enabled |
| Age rating | to confirm | dating service → likely "18+" / adults-only |
| Dating-service certification | to confirm | required for dating apps |
| Content rating | to confirm | |

**Data Safety note:** If FCM is enabled (A5), the Data Safety form must declare the FCM token as collected and shared with Google for push delivery. Leaving "Device identifiers = No" while an FCM token is generated would be a false statement.

---

## 4. Closed testing (owner action)

- Required tester group must be provided by the owner.
- If Play Console requires 12 opted-in testers for 14 continuous days: verify the current requirement, invite at least that number, confirm opt-in status, monitor participation, record start/end dates.
- Invitations sent ≠ requirement satisfied.

**Status:** BLOCKED — owner must provide tester group and access.

---

## 5. Release artifacts (to be produced)

| Artifact | Path | SHA-256 | Status |
|----------|------|---------|--------|
| Signed APK | `build/app/outputs/flutter-apk/app-release.apk` | PENDING | BLOCKED |
| Signed AAB | `build/app/outputs/bundle/release/app-release.aab` | PENDING | BLOCKED |
| APK checksum | `*.sha256` | PENDING | BLOCKED |
| AAB checksum | `*.sha256` | PENDING | BLOCKED |

---

## 6. Install / upgrade behaviour

- APK signed with the same certificate as v2.8.6 installs as an in-place update over the existing `com.zypherlabs.weekend` app.
- Users must NOT be instructed to uninstall.
- Existing accounts and server-side data remain accessible.

**Status:** BLOCKED — requires device verification.
