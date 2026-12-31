# Weekend — Block / Unmatch / Report Lifecycle

**Date:** 2026-12-31

## Blocking (overrides everything)

Blocking is symmetric and server-enforced at every boundary:

| Stage | Enforcement |
|---|---|
| Discovery | `get_nearby_profiles` excludes both directions (`blocker_id`/`blocked_id`) |
| Received likes | `get_received_likes` excludes blocked pairs |
| Like | `record_like` raises on block (either direction) |
| Match/extend | `check_mutual_like` + `extend_match` check block |
| Message | `enforce_message_rules` symmetric block guard |
| Match list | `get_matches_for_user` hides blocked matches |

`enforce_block_unwind` (trigger) removes/unwinds the match when a block lands.

| Scenario | Expected |
|---|---|
| A blocks B before like | like fails |
| A blocks B after like | match hidden; new likes fail |
| A blocks B after match | match unwound; no messages |
| B blocks A | symmetric — same as above |
| Both block each other | same |
| A reports B | report saved; B unaware of reporter |
| A suspended/banned | A excluded from discovery + cannot act |
| A deleted | A excluded everywhere (047) |
| A under investigation | no automatic block; moderation-driven |

## Reporting

`submit_report` (040) validates target eligibility, dedupes repeated reports,
records category/severity for authorized moderators. Reporter identity is
never exposed to the reported user.

## Verification status

- Block guards: **PASS (static)** — read from 026/032/042/048.
- Unwind/lifecycle triggers: **PASS (static)** — present and wired.
- Live block/unmatch lifecycle: **NOT TESTED**.
