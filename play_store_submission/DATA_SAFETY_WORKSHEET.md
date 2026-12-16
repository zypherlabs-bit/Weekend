# Data Safety Declaration Worksheet — Weekend 2.10.1+25

Worksheet only. The owner must submit the form in Play Console. Each answer
below is derived from the audited implementation; where behaviour is not
verified, it is marked as such rather than assumed.

## Collected data

| Data | Collected? | Purpose | Shared? | Evidence |
|---|---|---|---|---|
| Email address / account id | Yes | Authentication, account recovery | With Supabase (processor); not sold | Supabase auth; `auth_provider.dart` |
| Date of birth / age | Yes | 18+ eligibility, age filters | With other users only as derived age | Signup wizard, `profile_repository.dart` |
| Profile text (name, bio, interests, intent) | Yes | Discovery and matching | Yes, with other users as part of a profile | `profiles` table + RLS 046 |
| Photos | Yes | Profile display | Yes, only approved photos through signed URLs | Private `profile-photos` bucket |
| Approximate location | Yes | Nearby discovery | No raw coordinates; ~2 km grid + geohash, coarse distance | `location_service.dart`, `discovery_repository.dart` |
| Likes / passes / matches | Yes | Matchmaking | Yes, match participants | RPC `record_like`, `record_pass` |
| Messages | Yes | Chat | Yes, conversation members only | `messages` RLS + Realtime |
| Device push identifier | Yes (when FCM configured) | Delivering notifications | With FCM/Google as push processor | `notification_service.dart`; hashed token id |
| Reports / blocks / support tickets | Yes | Safety and moderation | With moderators | `safety_repository.dart`, edge functions |
| MFA / passkey metadata | Yes (if enabled) | Account security | With Supabase auth | `auth_repository.dart` |
| Precise GPS coordinates | No | — | — | Only approximated before leaving device |
| Contacts / SMS / call logs | No | — | — | Not requested |
| Advertising ID | No SDK found | — | — | No ad SDK in `pubspec.yaml` |

## Processing / sharing third parties
- **Supabase** (`ocypgybqfushqfzisnvs.supabase.co`): database, auth, storage,
  edge functions, realtime. Processor.
- **Google Firebase Cloud Messaging**: push delivery **only if** Firebase
  config is supplied (OA-12). This build has no Firebase config, so push is
  inactive; declare according to the final release configuration.
- **Gemini (via Supabase Edge Functions)**: processes message text and photos
  for translation, photo verification, icebreakers and date ideas. Owner must
  decide the corresponding AI/data-processing declarations.
- No data is sold. No third-party analytics SDK is bundled.

## Deletion
- In-app: Settings → Delete Account, with password re-auth; server edge function
  deletes auth user, storage objects and associated rows.
- Web: public deletion page URL in `STORE_METADATA.txt`; **functionality of the
  web request path is an owner blocker (OA-02)**.
- Data Safety deletion questions must be completed in Play Console, with the
  web URL entered in the designated field.

## Security practices
- Transport encrypted; cleartext disabled; R8/minify enabled; no debug signing.
- Server-side RLS and JWT-verified edge functions.
- Passwords never logged; FCM token hashed; signing secrets untracked.

## Open declarations to confirm before submission
- Whether the in-app ads UI actually displays ads from the app's own `serve-ad`
  backend (ads tables/edge function exist; no ad SDK in the app).
- Whether Gemini AI disclosures are required for generated content.
- Retention periods for reports/moderation records and support tickets.
- Final data-deletion retention exceptions (fraud/security) disclosed in policy.

Do not mark "No" for any practice that the final release actually performs.
