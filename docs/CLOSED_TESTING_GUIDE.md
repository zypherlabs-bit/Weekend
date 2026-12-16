# Closed Testing Guide — Weekend 2.10.1+25

For a **new personal Google Play Developer account** (created after 13 Nov
2023), Google requires a closed test with **at least 12 testers opted in
continuously for 14 days** before you can apply for production access.
Internal testing does **not** qualify.

Official source: [App testing requirements for new personal developer accounts](https://support.google.com/googleplay/android-developer/answer/14151465).

> This guide contains instructions only. No tester identities, opt-in records,
> or participation evidence are fabricated here. Nothing is uploaded to Play
> without the owner's explicit authorisation.

## 0. Prerequisites (owner actions)
Complete `OWNER_ACTION_REQUIRED.md` first, especially OA-01, OA-02, OA-04,
OA-05, OA-06, OA-07 and OA-08. Confirm the upload uses version code 25 and
that it has not been used before.

## 1. Build the email list
1. Create a spreadsheet with columns: `Name`, `Email`, `Device model`,
   `Android version`, `Invited on`, `Opted in on`, `Day 1…Day 14 check`,
   `Feedback received`, `Notes`.
2. Recruit **15–18 testers** (not just 12) to absorb opt-outs, late joiners and
   device issues.
3. Prefer people who match the app's audience (adults, Android users,
   different manufacturers/OS versions).
4. Never add testers without their consent. Do not invent addresses.

## 2. Configure the closed-testing track
1. Sign in to Play Console → select the Weekend app.
2. Complete **app setup** on the dashboard (store listing, app content,
   Data safety, target audience, content rating, Child Safety self-certification).
3. Go to **Test and release → Testing → Closed testing**.
4. Click **Create track** (or edit the existing closed-testing track).
5. Name the track, e.g. `Weekend 2.10.1 closed test`.
6. Under **Testers**, choose **Email list** and paste or upload the opted-in
   email addresses (Google Groups is an alternative; if used, keep the group
   membership stable for the full 14 days).
7. Add the tester instruction text from `TESTER_INVITATION_MESSAGE.md`.
8. Save.

## 3. Upload the AAB
1. In the closed-testing track click **Create new release**.
2. Upload `play_store_submission/Weekend-v2.10.1-release.aab`.
   Use the AAB, not the APK — Play generates device-optimised APKs from it.
3. Enter release name `2.10.1` and release notes from
   `play_store_submission/RELEASE_NOTES.txt`.
4. Confirm the console shows version code **25**, package
   `com.zypherlabs.weekend`, target API **36**.
5. Save and review. If Play App Signing enrolment is requested, follow OA-09;
   do not change the existing signing identity.

## 4. Submit for Google review
1. Click **Start rollout to Closed testing** and confirm.
2. The release enters review. Do not expect immediate availability.
3. Address any Play Console rejection by fixing the declared cause, then
   upload a new AAB with a **higher version code** (never reuse 25).

## 5. How testers opt in
1. Each tester receives the Play Console invitation link (or joining link for
   the email list / Google Group).
2. They must sign in with a Google account, open the link, and accept
   **Join the test**.
3. They then install Weekend from Play (or via the tester Play Store link) and
   must remain opted in without leaving the test.

## 6. Verify the 12 testers are opted in
1. Play Console → **Test and release → Testing → Closed testing** → the track.
2. Open the **Testers** tab and check the opted-in count and list.
3. Cross-check against your spreadsheet; record the `Opted in on` date for
   each person. You need **≥12 people whose continuous opt-in spans ≥14 days**
   at the moment you apply.
4. If a tester opts out, their clock resets if they rejoin; keep 15–18 invited
   so you retain a buffer.

## 7. Maintain 14 consecutive days
1. Use `TESTING_14_DAY_SCHEDULE.md` and tick one row per day.
2. Do not remove testers from the list during the period.
3. Do not publish a new track that invalidates the opt-in.
4. Send a gentle day-7 reminder; collect feedback continuously.
5. Keep the app installed and used — passive opt-in without usage weakens the
   production-access application.

## 8. Collect meaningful feedback
1. Send `TESTER_FEEDBACK_TEMPLATE.md` with the invitation.
2. Ask for feature coverage, not just "it works": auth, profile/photos,
   location, discovery, likes/matches, messaging, notifications, safety,
   account deletion.
3. Collect via a shared form/email plus Play Console **Testing feedback**
   (**Monitor and improve → Ratings and reviews → Testing feedback**).
4. Store raw responses; you must summarise them in the production-access form.

## 9. Document bugs and fixes
1. Log each bug with device, Android version, app version 2.10.1+25, steps,
   expected/actual, screenshot/logcat if available, severity and status.
2. Fix genuine defects, re-run quality gates, and only then build a new AAB
   with the next version code (26+).
3. Record which feedback led to which change — the production-access form asks
   what you changed based on testing.
4. Never mark an unverified item as PASS.

## 10. Apply for production access
1. Only after ≥12 testers have been continuously opted in for ≥14 days, open
   Play Console **Dashboard → Apply for production**.
2. Answer the three sections: *About your closed test*, *About your app*,
   *About your production readiness*.
3. Provide working **reviewer credentials** (OA-05), your tester recruitment
   method, feedback summary, and changes made.
4. Review typically completes within seven days but can take longer. If Google
   asks for more testing, continue the closed test and reapply.
5. Production launch remains a **separate owner approval decision**.

## Important distinction
- **Internal testing**: up to a small trusted group, available quickly, does
  **not** satisfy the 12/14 rule.
- **Closed testing**: the qualifying track for a new personal account.
- **Open testing / Production**: only available after production access.
