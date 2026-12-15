# Play Console version-code verification — owner instructions (Weekend v2.10.0)

**Product:** Weekend (`com.zypherlabs.weekend`)  
**Intended release:** v2.10.0 (`versionCode` 24)  
**Repository:** https://github.com/zypherlabs-bit/Weekend  
**Branch:** `release/staging-live-verification-v2.10.0`  
**Date:** 2026-12-14  
**Blocker:** B-07 — version code `24` availability unconfirmed

---

## Why this is required

Google Play never allows reuse of a published version code. The local
`pubspec.yaml` declares `2.10.0+24` (version name `2.10.0`, version code `24`).

A public GitHub release named `v2.10.0` exists
(https://github.com/zypherlabs-bit/Weekend/releases/tag/v2.10.0), but its
attached APK/AAB were independently inspected on 2026-12-14 and are **version
2.9.3, version code 23** — not 24. Therefore that release does **not** prove
that code 24 was consumed on Play.

Version code `24` cannot be inferred from Git tags or local build files. It
must be confirmed in Play Console before any artifact claiming v2.10.0+24 is
built or published.

---

## What the owner must confirm

In Play Console (https://play.google.com/console), for app
`com.zypherlabs.weekend`:

1. Open **Release overview** (or **Releases**).
2. Review every released and draft release across all tracks
   (internal, closed, open, production).
3. Determine whether **version code `24`** has ever been uploaded
   (look for version name `2.10.0` / version code `24`, or any build with code
   `24` under any version name).
4. Report back one of:
   - **Code 24 is unused** → it is available for v2.10.0+24. Preserve version
     name `2.10.0` and version code `24`; proceed to build/sign/publish.
   - **Code 24 has been used** → it is consumed. Increment to the next unused
     version code (e.g. `25`), update `pubspec.yaml` version to `2.10.0+25`
     (and the manifest/notes consistently), rebuild all artifacts, and update
     release documentation.

**Never reuse a published version code.**

---

## What to report back

- The Play Console finding: code 24 unused OR used (with the release/track it
  appears under).
- If used: the new unused version code you authorize (e.g. `25`).
- Written owner authorization to proceed with production deployment and public
  release (Blocker 4).

Until this confirmation is received, no artifact claiming v2.10.0+24 may be
built, signed or published, and PUBLIC RELEASE GO remains blocked.
