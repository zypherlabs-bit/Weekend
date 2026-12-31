# Weekend — Age Compatibility Matrix

**Date:** 2026-12-31

## Formal rule (required by spec)

```
AgeCompatible(A, B) = AgeOf(B) ∈ AgeRange(A) AND AgeOf(A) ∈ AgeRange(B)
```

- `AgeOf(X)` is computed **server-side** from `profiles.date_of_birth`
  (`date_part('years', age(date_of_birth))`). A client-supplied age is never
  trusted.
- `AgeRange(X) = [preferred_age_min, preferred_age_max]` with defaults
  `coalesce(min, 18)` and `coalesce(max, 120)`.
- A NULL `date_of_birth` (unknown age) is never auto-compatible.

## Current behaviour vs. required

| Check | Where | Status |
|---|---|---|
| Adult floor (age ≥ 18) | `is_adult_user` in `record_like`, `check_mutual_like`, `search_profiles`, `get_nearby_profiles` | **ENFORCED** (028) |
| Discovery directional age filter | `get_nearby_profiles` / `search_profiles` apply the viewer's `p_age_min`/`p_age_max` to the candidate | **ENFORCED** |
| Mutual age compatibility at match | `check_mutual_like` | **NOT ENFORCED — defect** (fixed in 053, not applied) |

## Permutation matrix (predicate level)

For `AgeOf` and `AgeRange` each, compute `AgeOf(B) ∈ AgeRange(A)` (dir A→B)
and `AgeOf(A) ∈ AgeRange(B)` (dir B→A); mutual = both true.

| Case | A→B | B→A | Mutual |
|---|---|---|---|
| Both within each other's ranges | T | T | **T (match allowed)** |
| A eligible for B, B not eligible for A | T | F | **F** |
| B eligible for A, A not eligible for B | F | T | **F** |
| Both outside each other's ranges | F | F | **F** |
| AgeOf(B) == AgeRange(A).min exactly | T (inclusive) | per B | per B |
| AgeOf(B) == AgeRange(A).max exactly | T (inclusive) | per B | per B |
| AgeOf(B) == AgeRange(A).min − 1 | **F** | per B | F |
| AgeOf(B) == AgeRange(A).max + 1 | **F** | per B | F |
| AgeRange(A).min == .max (single age) | equality only | per B | per B |
| AgeRange(A).min > .max (invalid) | normalize (swap) | per B | per B |
| Missing age preference | defaults 18..120 | defaults 18..120 | per other |
| Preference changed after a like | recompute at match time | — | recompute |
| Birthday after an existing match | existing match unaffected | — | n/a |
| Leap-year birthday | server `age()` handles | — | n/a |
| Timezone boundary | server `age()` (UTC date part) | — | n/a |
| DOB manipulation | server-only source; no client write path | — | n/a |

Boundaries are **inclusive** (`BETWEEN`), matching the discovery RPCs.

## Verification status

- Adult floor + directional age filter: **PASS (static)** — read from 028/031/034.
- Boundary/normalization logic: existing Dart `DiscoveryPreferences.normalized()`
  tests cover client-side clamping/ordering (min/max swap, 18/100 clamp).
  **PASS (unit)** via `discovery_preferences_test.dart`.
- Mutual age compatibility: **FAIL (defect)** before 053. Fix written, NOT
  applied/tested. Live database matrix: **NOT TESTED**.
