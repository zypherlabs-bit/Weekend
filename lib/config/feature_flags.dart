/// Compile-time product switches.
///
/// Flags default to the safe, shipped behaviour and are enabled explicitly
/// with `--dart-define` only when the backend capability they depend on has
/// been provisioned and verified.
class FeatureFlags {
  const FeatureFlags._();

  /// Guest ("Explore as Guest") entry on onboarding.
  ///
  /// Guest sessions use Supabase anonymous sign-in. The live backend has
  /// anonymous sign-ins disabled (`anonymous_provider_disabled`), so the entry
  /// is hidden by default rather than leaving a button that cannot work
  /// (F-024). Enable with `--dart-define=GUEST_MODE_ENABLED=true` only after
  /// anonymous auth is enabled server-side, abuse protection is configured,
  /// and anonymous-user permissions have been verified.
  static const bool guestModeEnabled = bool.fromEnvironment(
    'GUEST_MODE_ENABLED',
  );
}
