# Weekend — Like / Pass / Match Matrix

**Date:** 2026-12-31

## Operations

| Op | RPC / path | Idempotent? |
|---|---|---|
| LIKE | `record_like(uuid, boolean, text)` (032/048) | yes — `ON CONFLICT DO UPDATE` |
| PASS | `record_pass(uuid)` (026) | yes |
| SUPER_LIKE | `record_like(..., p_is_stand_out)` — server-computed weight | yes |
| UNDO | reverse via like-after-pass (`record_like` deletes the pass) | n/a |
| UNMATCH | `unmatch_match` | yes |
| BLOCK | `block_user` → unwind trigger | yes |
| REPORT | `submit_report` (040) | deduped |

## Match formula (server-enforced in `check_mutual_like`)

```
Match(A,B) ⇔ Like(A,B) AND Like(B,A) AND adult(A) AND adult(B)
           AND NOT Blocked(A,B) AND NOT Blocked(B,A)
           AND NOT Deleted(A) AND NOT Deleted(B)
           [AND AgeCompatible(A,B) AND GenderCompatible(A,B)   — 053, not yet applied]
```

## Like/pass combination matrix

| A | B | Result |
|---|---|---|
| Like | Like | **one match** |
| Like | none | no match |
| none | Like | no match |
| Pass | Like | no match (pass excludes; B's like is one-sided) |
| Like | Pass | no match |
| Pass | Pass | no match |
| Pass | none | no match |
| none | Pass | no match |
| Like ×2 | Like | **one match** (idempotent re-like) |
| Like | Like ×2 | **one match** |
| Like×N | Like×N | **one match** (unique constraints) |

**Pass reversal:** `record_like` deletes the viewer's pass before inserting the
like (`delete from passes where user_id = v_me and target_id = p_target_id`),
so a user may reverse their own pass by liking later. A pass by the *other*
party still prevents a match (their like is required).

## Concurrency (all server-enforced)

| Scenario | Guarantee |
|---|---|
| A likes B while B likes A | advisory lock on ordered pair serializes; one trigger sees the other's committed like |
| same request ×N | `ON CONFLICT DO UPDATE` → one like row |
| network retry / resubmit | idempotent |
| two workers, reciprocal likes | advisory lock + unique constraints |
| block races with like | block check precedes like insert |
| unmatch races with like | match unique constraint + rematch gate |
| deletion races with match | deleted check precedes like |

## Lifecycle

| Event | Effect |
|---|---|
| Match created | `matches` row + `conversations` + 2 `conversation_members` + 24h initiation window |
| First message | window cleared (`settle_first_message_window`) |
| Unmatch | conversation/messages retained server-side but inaccessible to the unmatched pair (authorization), match hidden |
| Block | symmetric; unwinds match, hides discovery, blocks messages |
| Report | moderator-visible; reporter identity protected |
| Suspension/ban | excluded from discovery + cannot act (042/048) |
| Deletion | excluded everywhere (047) |
| Preference change | discovery recomputes; mutual-compat gate re-evaluates only at (re)match |

## Verification status

- Like/pass idempotency + unique constraints: **PASS (static)** — read from
  001/032/048.
- Dart `interactions_contract_test.dart` (LikeOutcome, received-likes mapping,
  report categories): **PASS** (unit, ran this session).
- Live like/pass/match matrix against the DB: **NOT TESTED**.
- Mutual-compat gate: **IMPLEMENTED, NOT APPLIED** (053).
