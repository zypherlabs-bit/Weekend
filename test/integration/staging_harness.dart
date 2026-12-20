// Shared harness for the staging-only integration / RLS / deletion suites.
//
// HARD RULES (see docs/WEEKEND_STAGING_SETUP.md):
//   * These tests talk to a REAL Supabase backend — no mocks, no fixtures.
//   * They run ONLY when staging credentials are supplied via --dart-define.
//   * When staging is unavailable every test is registered as SKIPPED with an
//     explicit "NOT_EXECUTED" reason. A skip is not a pass.
//   * Never print a password. Emails of disposable accounts are safe evidence.
//   * Never point these tests at the production project.
//
// Run ONLY this folder with staging defines:
//
//   flutter test test/integration/ \
//     --dart-define=SUPABASE_URL=https://<staging-ref>.supabase.co \
//     --dart-define=SUPABASE_ANON_KEY=<staging-anon-key> \
//     --dart-define=WK_A_EMAIL=... --dart-define=WK_A_PASSWORD=... \
//     --dart-define=WK_B_EMAIL=... --dart-define=WK_B_PASSWORD=... \
//     --dart-define=WK_C_EMAIL=... --dart-define=WK_C_PASSWORD=... \
//     --dart-define=WK_D_EMAIL=... --dart-define=WK_D_PASSWORD=...
//
// Do NOT run the whole `flutter test` suite with dart-defines: the unit test
// `test/live_wiring_test.dart` intentionally asserts that no backend is
// configured and therefore must be run without defines.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:weekend/config/supabase_config.dart';
import 'package:weekend/repositories/auth_repository.dart';

/// Disposable Staging accounts A/B/C/D. Credentials are compile-time only;
/// nothing is hardcoded and passwords are never logged.
class StagingAccounts {
  const StagingAccounts._();

  static const String aEmail = String.fromEnvironment('WK_A_EMAIL');
  static const String aPassword = String.fromEnvironment('WK_A_PASSWORD');
  static const String bEmail = String.fromEnvironment('WK_B_EMAIL');
  static const String bPassword = String.fromEnvironment('WK_B_PASSWORD');
  static const String cEmail = String.fromEnvironment('WK_C_EMAIL');
  static const String cPassword = String.fromEnvironment('WK_C_PASSWORD');
  static const String dEmail = String.fromEnvironment('WK_D_EMAIL');
  static const String dPassword = String.fromEnvironment('WK_D_PASSWORD');

  static const Map<String, (String, String)> all = {
    'A': (aEmail, aPassword),
    'B': (bEmail, bPassword),
    'C': (cEmail, cPassword),
    'D': (dEmail, dPassword),
  };
}

/// Returns a non-null reason when the suite must NOT execute, or null when a
/// live staging backend and its disposable accounts are fully configured.
String? stagingSkipReason() {
  if (!SupabaseConfig.isConfigured) {
    return 'NOT_EXECUTED: no staging SUPABASE_URL/SUPABASE_ANON_KEY dart-defines. '
        'Staging must be provisioned by the owner (docs/WEEKEND_STAGING_SETUP.md).';
  }
  for (final entry in StagingAccounts.all.entries) {
    if (entry.value.$1.isEmpty || entry.value.$2.isEmpty) {
      return 'NOT_EXECUTED: staging account ${entry.key} credentials missing '
          '(WK_${entry.key}_EMAIL / WK_${entry.key}_PASSWORD dart-defines).';
    }
  }
  return null;
}

/// Registers a staging test. With no staging configured the registered test is
/// SKIPPED (reported as such by flutter test), never silently passed.
void stagingTest(String name, Future<void> Function() body) {
  final reason = stagingSkipReason();
  test(name, reason == null ? body : () async {}, skip: reason);
}

/// Initialise the Supabase client for a staging run. Safe to call once per
/// test file; guarded because Supabase.initialize throws on a second call.
Future<void> initStagingBackend() async {
  if (!SupabaseConfig.isConfigured) return;
  try {
    Supabase.instance.client;
    return; // already initialised
  } catch (_) {
    // Not initialised yet — initialise below.
  }
  // Host `flutter test` has no platform plugins: without mock values
  // Supabase.initialize throws MissingPluginException on
  // SharedPreferences.getAll, which made every staging suite unrunnable
  // on the host (they only appeared to "skip"). In-memory storage is
  // sufficient here because each process signs in fresh per file.
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.anonKey,
  );
}

/// Runtime ids of the disposable staging accounts, captured when each account
/// signs in. No id is hardcoded in the test sources.
class StagingRuntime {
  static final Map<String, String> ids = <String, String>{};

  static String id(String account) =>
      ids[account] ??
      (throw StateError('Staging $account has not signed in yet'));
}

/// Sign in as one of the disposable staging accounts. The caller must have
/// called [initStagingBackend] first.
Future<void> signInAs(String account) async {
  final credentials = StagingAccounts.all[account];
  if (credentials == null) {
    throw ArgumentError('Unknown staging account $account');
  }
  await AuthRepository().signInWithEmail(credentials.$1, credentials.$2);
  StagingRuntime.ids[account] = currentUserId;
}

/// Sign out the current staging session so the next account can sign in.
Future<void> signOutCurrent() async {
  await AuthRepository().signOut();
}

/// The authenticated user id of the currently signed-in staging account.
String get currentUserId => SupabaseConfig.currentUserId;

/// The live client. Never null inside a configured staging run.
SupabaseClient get stagingClient {
  final client = SupabaseConfig.client;
  if (client == null) {
    throw StateError('stagingClient accessed without a staging backend.');
  }
  return client;
}

/// Emits a captureable evidence line. Contains NO password or token.
void evidence(String area, String check, String detail) {
  // ignore: avoid_print
  print('[STAGING-EVIDENCE] $area | $check | $detail');
}
