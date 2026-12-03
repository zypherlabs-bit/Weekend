# Release Notes — Weekend 2.9.0

**Application ID:** `com.zypherlabs.weekend` (existing Play Store listing preserved)
**Version:** 2.9.0 (`versionCode` 20; upgrades over v2.8.6 `versionCode` 19)
**Signing:** production release key (`CN=Weekend, O=ZypherLabs`); certificate continuity to be verified against the v2.8.6 upload identity before publication.

---

## What this release fixes

Six real defects were found by reading the source and fixed in this pass. None
of them were visible on screen; each was verified by inspecting the code path
that was supposed to run.

**Notifications did nothing at all.** `NotificationService.initialize()` had no
caller anywhere in `lib/`, so the notification channels were never created and
the realtime subscription that raises an alert never existed. No notification of
any kind — match, message, like or plan — was delivered in any build. Startup
now initialises the service before the first frame.

**Notifications ignored the user.** `showNotification` had no preference check,
so a category the user had switched off was still delivered. Delivery now reads
the stored preference and the Android permission, and reports back when it was
blocked.

**Two alerts in the same second collided.** Notification ids came from the
current second, so one silently replaced the other. Ids now come from a dedupe
key (the FCM message id or the database row id).

**Tapping a notification did nothing.** The tap handler was a `debugPrint`.
A tap now navigates to the match, chat, likes, plans, safety centre or home.

**The notification subscription leaked.** It subscribed with a literal
`'unauthenticated'` string and was never cancelled, leaving a live listener
belonging to the previous account after sign-out. It now subscribes only with a
real user id, re-subscribes on auth change, and tears down on sign-out.

**The FCM token went stale.** It was saved once and never refreshed, and never
revoked on sign-out, so a signed-out phone kept receiving the previous user's
alerts. Token refresh is now handled and the token is revoked on sign-out.

**Weekend Plans was unreachable.** `PlansScreen` had no route, so the feature
could not be opened from the app. The route and a Settings entry point now
exist.

---

## New: notification settings

A full notification settings screen, reachable from Settings.

**Master switch.** Turning notifications on asks Android first. The switch only
moves after the OS agrees, because reporting alerts as on while the phone has
refused them is the misleading case.

**Eleven individually configurable categories.** New Matches, Messages, Message
Likes, New Likes, Super Likes, Top Picks, Profile activity, Weekend Plans,
Safety & Security, Account & Login, and General. Each has its own Android
notification channel and its own importance level.

**Presentation.** Sound, vibration and silent delivery.

**Lock-screen content.** Message notifications request private visibility so the
text is not shown on a lock screen.

**Honest about Android's control.** Every presentation option says Android may
override it, because it can: once a channel exists, the OS owns its sound,
vibration, importance and lock-screen visibility. Each category has a link
straight to its channel settings, and the screen has a link to Android's
notification settings.

---

## New: app permissions

A permissions screen showing the real Android state for Location,
Notifications, Camera and Microphone — the only permissions the app's features
use. Each row shows Allowed, Approximate only, Denied or Blocked, and offers
"Allow" while Android will still show a dialog, or a route to Android settings
once it will not.

Contacts is deliberately not requested. There is no fake switch: a control that
cannot change the OS state is worse than none.

---

## New: Android settings shortcuts

Settings → Android app settings opens the real OS screens for notifications,
battery usage, storage and app language. Each launch reports honestly when the
device has no such screen.

---

## New: server-side notification sender

`supabase/functions/send-notification` raises a push without shipping FCM
credentials inside the APK, and without trusting a client-supplied user id to
decide who is notified: it re-derives the match, like, plan and block
relationships from the database, then independently checks the recipient's own
preferences, block list, account state and registered device tokens before it
sends anything.

**Remote push is not active in this build.** No Firebase project is registered
for `com.zypherlabs.weekend`, so alerts are delivered while the app is open and
are not delivered while it is closed. The notification settings screen states
this in plain language. See `docs/PRODUCTION_READINESS_AUDIT.md` for the exact
steps required to enable it.

**Security fix.** The server-side sender re-derived match relationships from the
`matches` table using column names that did not exist in the schema
(`user1_id`/`user2_id`; the table uses `user_a_id`/`user_b_id`), so `new_message`
and `new_match` authorization would have failed. The query now uses the correct
columns. No client-supplied recipient id is ever trusted: every relationship is
re-derived from the database.


---

## Install and upgrade

1. Download the APK.
2. Open it and confirm Android's "install from this source" prompt.
3. Launch Weekend and sign in, or create an account.

**If you already have Weekend installed** (`com.zypherlabs.weekend`), Android
installs this over the top. Do not uninstall first: your account, profile,
photos, matches and messages live on the server and are untouched by the
upgrade. If you previously installed a build under the old
`com.weekend.app` package, that is a separate application and this will install
alongside it rather than replacing it.

Verify the download before installing:

```
Get-FileHash .\Weekend-v2.9.0-release.apk -Algorithm SHA256
```

Compare with the published `.sha256` asset.

---

## Requirements

- Android 7.0 or later (API 24+)
- arm64-v8a, armeabi-v7a or x86_64