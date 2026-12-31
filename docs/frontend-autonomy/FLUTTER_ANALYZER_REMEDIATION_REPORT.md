# Flutter Analyzer Remediation Report

**Date:** 2026-12-20
**Status:** PASS — full-project `flutter analyze` now reports "No issues found!".

## Original defect

`lib/repositories/auth_repository.dart:269:44`

```
error: The getter 'statusCode' isn't defined for the type 'FunctionException'. (undefined_getter)
```

The offending line, inside `AuthRepository.deleteAccountWithResult`:

```dart
} on FunctionException catch (e) {
  ...
  return AccountDeletionResult.failure(
    'Account deletion failed (HTTP ${e.statusCode}). Please try again.',  // <-- statusCode
    null,
    null,
  );
}
```

## Root cause

`FunctionException` (from the `functions_client` package, the Supabase
Functions HTTP client) has never exposed a `statusCode` getter. Its real
surface is:

- `status` (`int`) — the HTTP status, or `0` for a transport failure
- `details` (`dynamic`) — the parsed error body (a `Map` when the Edge
  Function returned a JSON error body)
- `reasonPhrase` (`String?`)

The code assumed the `http.Response`-style `statusCode` naming, which does
not exist on this exception type.

## Installed package / API findings

- `functions_client` **2.7.1** (transitive via `supabase_flutter` **2.17.2**).
- Verified in
  `C:\Users\Admin\AppData\Local\Pub\Cache\hosted\pub.dev\functions_client-2.7.1\lib\src\types.dart`
  (lines 29–43):

```dart
class FunctionException implements Exception {
  final int status;
  final dynamic details;
  final String? reasonPhrase;
  ...
}
```

Subclasses that also flow through the same catch block:

- `FunctionsFetchException` — `status: 0` (no response reached the client)
- `FunctionsRelayException` — carries the relay's status
- `FunctionsHttpException` — carries the Edge Function's HTTP status

No dependency upgrade or downgrade was performed; the installed API already
supported the intended behaviour.

## Exact correction

Single-line change in `lib/repositories/auth_repository.dart` (the
`FunctionException` fallback branch of `deleteAccountWithResult`):

```diff
-        'Account deletion failed (HTTP ${e.statusCode}). Please try again.',
+        'Account deletion failed (HTTP ${e.status}). Please try again.',
```

Why this preserves behaviour:

- The primary error path is unchanged: when the Edge Function returns a
  non-2xx, `functions_client` throws `FunctionsHttpException` with `details`
  set to the parsed JSON body. That body (a `Map`) is parsed by
  `AccountDeletionResult.fromBody`, which extracts the lifecycle
  `reference`/`status`/`error` — exactly as before.
- The fallback branch (non-Map `details`, e.g. a transport/relay failure)
  now reads the correct `status` field to classify the HTTP outcome instead
  of referencing a non-existent getter. A failure is still returned as a
  `failure` result — never a success.
- Only the integer status number is surfaced to the user (plus fixed text);
  no internal `details`, stack trace, or secret is exposed.

## Other analyzer issues discovered

None. After `flutter pub get`, the first full `flutter analyze` immediately
reported `No issues found!` (63.8s). Re-run after adding the regression test
file again reported `No issues found!` (21.3s). There were no warnings,
infos, deprecations, unused imports, or dead-code diagnostics to suppress.

No `ignore_for_file` / `ignore` directives were added. The pre-existing
file-level `// ignore_for_file: experimental_member_use` in
`auth_repository.dart` (line 8) is the owner's prior, documented opt-in for
the still-`@experimental` Supabase passkey API and was left untouched.

## Files changed (this mission)

- Modified: `lib/repositories/auth_repository.dart` — one line:
  `e.statusCode` → `e.status`.
- Added: `test/auth_repository_test.dart` — 8 focused unit tests for the
  account-deletion result parsing / error-handling contract (see below).

All other uncommitted files in the working tree are pre-existing owner work
(account-deletion lifecycle, settings dialog, auth provider, pubspec, and
backend files) and were preserved untouched.

## Regression tests added

`test/auth_repository_test.dart` (8 tests, all passing):

1. `AccountDeletionResult.fromBody` maps an explicit success body.
2. `fromBody` treats a lifecycle `status == 'completed'` as success.
3. `fromBody` maps an error body without treating it as success.
4. `fromBody` normalises the backend `"null"` string sentinel to `null`.
5. `fromBody` tolerates missing fields.
6. `AccountDeletionException` carries the lifecycle `reference`/`status`.
7. `deleteAccountWithResult` (unconfigured backend) returns a failure, not
   a fabricated success.
8. `deleteAccount` (unconfigured backend) throws `AccountDeletionException`
   with the real failure message.

The `statusCode` → `status` type correctness is additionally enforced by the
now-passing full `flutter analyze` (compile-time type check). The
`FunctionException`-with-non-Map-`details` fallback branch itself requires a
live/mocked `SupabaseClient.functions.invoke`, which is not exercised in the
host unit suite; the classification logic it feeds into is covered by tests
1–6 above.

## Remaining issues

None in the Flutter analyzer scope. The 36 skipped `flutter test` cases are
staging integration tests gated behind `--dart-define` staging credentials
(see `FLUTTER_FULL_TEST_REPORT.md`), not analyzer or unit-test defects.
