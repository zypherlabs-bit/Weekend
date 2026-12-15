# Account deletion results

**Status: BLOCKED.**

Account deletion must be tested against a dedicated staging account. No
staging project, no staging accounts and no valid Supabase access exist in this
environment, so the deletion journey could not be executed.

Do not run destructive deletion tests against a production user.

Required to complete: staging project + disposable account C/D, then verify
authentication, deletion confirmation, backend execution, storage cleanup,
profile removal/anonymisation, session invalidation and that the deleted
session cannot be reused.
