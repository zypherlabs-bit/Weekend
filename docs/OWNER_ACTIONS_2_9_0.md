# Owner Actions Required — Weekend 2.9.0

**Branch:** `production/complete-weekend`
**Audit baseline commit:** `df2e65b` (master, v2.8.6)
**Companion documents:** `docs/PRODUCTION_READINESS_AUDIT.md`, `release_notes.md`

---

## Why this document exists

Some work cannot be done without your accounts, your keystore, your Firebase
project, a physical Android handset or real people. This file gives the exact
command, what it unblocks, and how to confirm the result is genuinely correct.

The companion audit uses only PASS / FAIL / BLOCKED / NOT TESTED /
NOT IMPLEMENTED. Nothing in it is marked PASS because the source code exists.

---

## A1 — Run the test suite

**Unblocks:** every release gate.

```bash
flutter test
```

Expected: all tests pass. Two of the failures in the first run of this branch
were caused by a defect introduced in this pass and have since been fixed; a
clean run is the confirmation.

**How to verify:** the last line reads `All tests passed!` and the exit code is 0.

---

## A2 — Format check

```bash
dart format --set-exit-if-changed .
```

**How to verify:** exit code 0, no files listed. If files are listed, run
`dart format .` and commit the result.

---

## A3 — Build the signed release artifacts

**Unblocks:** the release itself.

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL="https://ocypgybqfushqfzisnvs.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="<your anon key>" \
  -PSUPABASE_URL="https://ocypgybqfushqfzisnvs.supabase.co" \
  -PPASSKEY_REQUIRE_RP_ID=true

flutter build appbundle --release \
  --dart-define=SUPABASE_URL="https://ocypgybqfushqfzisnvs.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="<your anon key>" \
  -PSUPABASE_URL="https://ocypgybqfushqfzisnvs.supabase.co" \
  -PPASSKEY_REQUIRE_RP_ID=true
```

`-PSUPABASE_URL` and `-PPASSKEY_REQUIRE_RP_ID=true` are not optional: without
them the manifest ships an empty `android.credentials.webauthn.relying_party_id`
and passkeys silently stop working on the release build.

**How to verify the signing:**

```bash
"$ANDROID_HOME/build-tools/36.1.0/apksigner" verify --verbose --print-certs \
  build/app/outputs/flutter-apk/app-release.apk
```

The subject **must** be `CN=Weekend, O=ZypherLabs` with the same SHA-256
recorded for v2.8.6 (`15b2f91a…c2594`). `CN=Android Debug` means the keystore
was not picked up — stop, because that artifact is not updatable in place.

---

## A4 — Verify the application ID and version

```bash
# From the built APK or AAB
"$ANDROID_HOME/build-tools/36.1.0/aapt2" dump badging \
  build/app/outputs/flutter-apk/app-release.apk | grep -E "package:|versionCode"
```

Expected: `package='com.zypherlabs.weekend'`, `versionCode='20'`,
`versionName='2.9.0'`.

**How to verify:** `com.zypherlabs.weekend` unchanged, versionCode 20 >
the 19 already used for v2.8.6.

---

## A5 — Apply the pending migrations

**Unblocks:** server-side adults-only enforcement, and per-category notification
preferences for the push sender.

```bash
supabase login
supabase link --project-ref ocypgybqfushqfzisnvs
# Back up first: Dashboard → Database → Backups
supabase db push --linked
supabase migration list --linked
```

Pending: **027** (device tokens), **028** (adults-only enforcement), **037**
(notification preferences).

**How to verify:** `027`, `028` and `037` all show as applied, and after 037:

```sql
select user_id, push_notifications_enabled, notify_new_match, notify_new_message
  from public.user_settings
 limit 5;
```

Every column reads `true` for users who never touched the setting. A `false`
would mean the default retroactively muted existing accounts.

---

## A6 — Decide and configure remote push (FCM)

**Status: BLOCKED — no Firebase project is registered for
`com.zypherlabs.weekend`.**

Choose one:

**(a) Keep foreground-only.** Do nothing further. The app already states this
honestly on the notification settings screen: alerts arrive while the app is
open, and not while it is closed. Update the Play Data Safety form to declare
**Device identifiers = No**, because the build generates no FCM token.

**(b) Enable remote push.** In order:

1. Firebase console → Add app → Android → package **`com.zypherlabs.weekend`**.
2. Download `google-services.json` into `android/app/`.
3. Apply the plugin in `android/app/build.gradle.kts`:
   `id("com.google.gms.google-services")`, and add
   `classpath("com.google.gms:google-services:<version>")` to
   `android/build.gradle.kts`.
4. Run `flutterfire configure --project=<your-project>` to regenerate
   `lib/firebase_options.dart`, replacing the `String.fromEnvironment`
   placeholders with the real values.
5. Deploy the sender:
   ```bash
   supabase functions deploy send-notification
   supabase secrets set FCM_PROJECT_ID=... FCM_CLIENT_EMAIL=... FCM_PRIVATE_KEY=...
   ```
   Set the secrets **through Supabase**, never in a file in this repository.
6. If you chose (a) previously, update the Data Safety form to declare the FCM
   token as collected and shared with Google for push delivery. Do not leave the
   "No" declaration in place while a token is now being generated — that would
   be a false statement in a Google-owned form.

**How to verify (b):** send a message to a second account with the app closed,
and confirm it appears in the tray and routes to the conversation on tap.

---

## A7 — Physical-device test pass

**Unblocks:** the Play submission.

No Android device is attached to this machine, so none of this has been run.
Use the matrix in `docs/HUMAN_ACTIONS_REQUIRED.md` §5, plus these new cases:

| Case | What to confirm |
|---|---|
| Notification while app open | Delivered (works today). |
| Notification while backgrounded | Only with A6(b). |
| Notification while terminated | Only with A6(b). |
| Notification tap → deep link | Lands on the conversation, not the home screen. |
| Individual category disabled | The disabled category does not arrive. |
| Notifications off at OS level | The settings screen says so, and does not claim otherwise. |
| Channel muted in Android settings | The categories screen still shows the real channel state. |
| Location: precise | Nearby discovery returns results. |
| Location: approximate | Discovery still works; the card shows approximate handling. |
| Location denied | App explains and offers the settings route, no crash. |
| Location service off | The "Turn on device location" prompt appears. |
| Upgrade over the existing build | Installs over the top, session intact, server data untouched. |
| Unused-app permission reset | Enable the reset in Developer options, wait for the period, then reopen the app: the permissions screen shows the revoked state and the feature still recovers. |

**How to verify:** a results table with item, PASS / FAIL / NOT VERIFIED, device
model, Android version, date and evidence.

---

## A8 — Play Console and closed testing

Unchanged from `docs/play_store_readiness_report.md` §Outstanding actions and
`docs/HUMAN_ACTIONS_REQUIRED.md` §8. Both remain with you.

---

## Summary

| # | Action | Blocks |
|---|---|---|
| A1 | `flutter test` | release |
| A2 | `dart format --set-exit-if-changed .` | release |
| A3 | Build signed APK + AAB | release |
| A4 | Verify ID and versionCode | release |
| A5 | Apply migrations 027 / 028 / 037 | adults-only, per-category push |
| A6 | Decide and configure FCM | remote push, Data Safety declaration |
| A7 | Physical-device matrix | Play submission |
| A8 | Play Console + closed testing | production access |