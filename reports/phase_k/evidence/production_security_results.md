# Production security results

**Status: NOT EXECUTED.** Production deployment has not happened.

Live read-only probes on 2026-12-13 still reproduced both defects:

- SEC-01: account A could read account B's raw profile coordinates (HTTP 200).
- F-022: `submit_report` against an active target returned `Profile unavailable`.

Post-deployment verification is defined in
`../PRODUCTION_POST_DEPLOYMENT_VERIFICATION.md` and must be completed after an
approved production deployment.
