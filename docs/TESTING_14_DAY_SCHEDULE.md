# 14-Day Closed-Testing Schedule — Weekend

Rule: at least **12 testers** must be opted in **continuously** for **14 days**.
Recruit **15–18** so a few dropouts do not break the requirement. A tester who
opts out and rejoins restarts their 14-day clock.

This is a planning template. No adoption, participation or feedback has been
fabricated. Fill it in with real observations.

## Preparation (Day 0)
- [ ] Owner actions OA-01, OA-02, OA-04…OA-08 complete.
- [ ] Tester email list built with 15–18 consenting people.
- [ ] Closed-testing track configured; tester instructions published.
- [ ] AAB `Weekend-v2.10.1-release.aab` uploaded; release in review/active.
- [ ] Feedback channel and spreadsheet ready.

## Daily tracker

| Day | Date | Opted-in count | ≥12? | Focus for testers | Feedback received | Bugs logged | Reminder sent |
|---|---|---|---|---|---|---|---|
| 1 | | | | Install, sign-up / sign-in | | | |
| 2 | | | | Profile + 3 photos | | | |
| 3 | | | | Interests + filters | | | |
| 4 | | | | Location permission variants | | | |
| 5 | | | | Nearby discovery + distance | | | |
| 6 | | | | Like / pass / match | | | |
| 7 | | | | Messaging + delivery failures | | | **Day-7 nudge** |
| 8 | | | | Notifications | | | |
| 9 | | | | Block / report / Safety Centre | | | |
| 10 | | | | Background → foreground, restart | | | |
| 11 | | | | Offline / slow / server unavailable | | | |
| 12 | | | | Session persistence, account settings | | | |
| 13 | | | | Delete flow on a throwaway account | | | |
| 14 | | | | Final sweep + consolidated feedback | | | |

## Rules to keep the clock valid
- Do not remove a tester from the track during the 14 days.
- Do not switch the app to internal/open testing in a way that drops opt-ins.
- If you publish a fix, do it as a **new closed-test release** with a higher
  version code; keep the tester list unchanged.
- Record any tester who opts out and rejoins: their 14 days start again.

## End of period
- [ ] At least 12 testers with a continuous 14-day opt-in recorded.
- [ ] Feedback summarised by theme, with counts and representative quotes.
- [ ] Bugs mapped to fix commits and rebuild version codes.
- [ ] Screenshots of Play Console tester/opt-in state saved (do not fabricate).
- [ ] Ready to complete **Dashboard → Apply for production** (owner decision).

## What to write in the production-access form
- How testers were recruited (personal/professional networks, communities).
- Whether testers used all features and whether usage matched expected
  production behaviour; explain any differences.
- How feedback was collected and a summary of the feedback.
- Changes made as a result of testing.
- How production readiness was determined.
- Confirm working reviewer credentials are supplied in Play Console.
