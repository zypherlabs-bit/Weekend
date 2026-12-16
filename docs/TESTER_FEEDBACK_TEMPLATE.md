# Tester Feedback Template — Weekend

Please copy this block for each report. One report per issue is fine; a short
daily summary is also welcome.

```
Weekend tester feedback
-----------------------
Date:
Tester (name/alias):
Device manufacturer + model:
Android version:
App version shown in Play (expect 2.10.1):
Signed in with a real test account?      yes / no

Area tested (tick all that apply):
[ ] Registration / login / logout
[ ] Session after restart
[ ] Profile creation / editing
[ ] Photo upload / multiple photos / delete
[ ] Location permission (granted / denied / permanently denied)
[ ] Nearby discovery / distance
[ ] Like / pass / match / unmatch
[ ] Messaging / delivery / failure handling
[ ] Notifications (permission / foreground / background)
[ ] Block / report / Safety Centre
[ ] Account deletion
[ ] Background → foreground behaviour
[ ] Offline / slow network / server unavailable

What I did (steps):
1.
2.
3.

What I expected:

What actually happened:

Severity:  blocker / major / minor / nit / not-a-bug

Screenshots or logcat attached?  yes / no

Anything confusing or misleading (including anything that looks fake/mock):

Other comments:
```

## How the owner should use this
- Record each submission in the tester spreadsheet with date and status.
- Reproduce before treating as a defect; do not assume every report is a bug.
- Link each confirmed bug to a fix commit and a rebuild with the next version
  code. Summarise "feedback received → changes made" for the production-access
  application.
- Keep raw feedback; Google asks how feedback was collected and summarised.
