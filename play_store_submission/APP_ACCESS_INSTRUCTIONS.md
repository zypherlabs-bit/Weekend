# App Access / Reviewer Instructions — Weekend 2.10.1+25

Google Play requires working sign-in details for any sign-in-gated app.
**These are instructions, not credentials.** The owner must create a real test
account in the live Supabase project and paste its details into Play Console
(App access). Do not use a real user's account and do not invent credentials.

## Reviewer steps
1. Install Weekend from the closed-testing track (or open the Play listing and
   choose Install).
2. On the sign-in screen choose **Email**, enter the reviewer email and
   password supplied in Play Console App access.
3. If an MFA challenge appears, use the test code supplied by the owner.
4. After signing in, open **Settings → Legal & safety information** to confirm
   the Privacy Policy, Terms, Delete Account, Dating Safety, Child Safety and
   Community Guidelines pages open.
5. Open **Explore / Home** to confirm nearby discovery renders with real data
   from the configured backend.
6. Open a match and send a test message if a seeded reviewer match exists.
7. Open **Safety Centre** to confirm Block and Report are reachable.
8. Delete the test account through Settings only if the owner says it is a
   throwaway account.

## Owner must supply in Play Console
- Reviewer email: [REAL TEST ACCOUNT — owner input]
- Reviewer password: [REAL TEST ACCOUNT — owner input]
- MFA code, if MFA is enabled on that account: [owner input]
- Any seeded match/conversation needed to demonstrate chat: [owner input]
- A short note that the app requires location permission for discovery.

## Do not
- Do not give reviewers the service-role key, `.env`, signing password or any
  production credential.
- Do not point the review build at a fake/local backend.
- Do not leave the App access fields blank — the app cannot be reviewed without
  a working account.
