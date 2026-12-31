# Weekend — Gender & Discovery Preference Compatibility Matrix

**Date:** 2026-12-31
**Vocabulary (from `profiles` CHECK + `PreferredMatchOptions`):**
`Woman`, `Man`, `Non-binary`, `Prefer not to say`.

**Model (distinct axes, never conflated):**

| Axis | Column | Meaning |
|---|---|---|
| Self-described gender | `profiles.gender` | Who the user IS |
| Discovery preference | `profiles.interested_in text[]` | Whom the user WANTS to discover |

Gender preference is **never inferred from a user's own gender**. A man may be
interested in men; a woman may be interested in women or in everyone.

## Product rule

- `interested_in` empty (`'{}'`) = **all genders** (documented, matches discovery).
- Otherwise a candidate `B` is "wanted by A" iff `B.gender = ANY(A.interested_in)`.
- Mutual discovery compatibility (`053` gate): `A wants B AND B wants A`.

## Directional discovery (current, server-side)

`get_nearby_profiles`/`search_profiles` apply the **viewer's** filter
(`p_preferred_genders` / `p_genders` / `p_interested_in`) to the candidate's
`gender`. This is directional by design: A sees B when B matches A's preference.

## Ordered-pair matrix (A → B and B → A)

For every `(gender, interested_in)` value pair, the rule is symmetric at the
*predicate* level (each direction independently computed), so the matrix below
uses the abstract predicates:

| A interested_in | B.gender | A wants B | B wants A (sym.) | Mutual |
|---|---|---|---|---|
| `{}` (all) | any | true | per B's pref | per B's pref |
| `['Man']` | Man | true | per B's pref | only if B wants A |
| `['Man']` | Woman | **false** | per B's pref | false |
| `['Woman']` | Woman | true | per B's pref | only if B wants A |
| `['Woman']` | Man | **false** | per B's pref | false |
| `['Non-binary']` | Non-binary | true | per B's pref | only if B wants A |
| `['Man','Woman']` | Man/Woman | true | per B's pref | only if B wants A |
| `['Prefer not to say']` | Prefer not to say | true | per B's pref | only if B wants A |
| unset (NULL) | any | **false*** | per B's pref | false* |

\* A NULL `interested_in` is treated as "no stated interest", which the 053
gate treats as **not compatible** for a match (mirrors "unknown never
auto-compatible"), even though discovery's empty-array case means "all". The
discovery RPC treats a NULL and an empty array differently is **not** the case
in practice — the column is `NOT NULL default '{}'`, so NULL only occurs on a
partially-written legacy row.

## Verification status

- **Discovery directional filtering:** verified by existing Dart tests
  (`gender_preference_test.dart`, `filter_logic_test.dart`, `search_filters_test.dart`)
  and by the SQL WHERE clauses read from 031/034. **PASS (static + unit).**
- **Mutual compatibility at match time:** **FAIL (defect)** — not enforced
  before migration 053. Documented; fix written; NOT applied/tested.
- Full ordered-pair **live** matrix against the running database: **NOT TESTED**
  (no disposable PostGIS cluster; see UNRESOLVED_ISSUES.md).
