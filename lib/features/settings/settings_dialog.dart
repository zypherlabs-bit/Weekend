import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import 'package:url_launcher/url_launcher.dart';

import '../safety/safety_dialogs.dart';
import 'privacy_modes_dialog.dart';
import 'support_dialog.dart';
import '../../services/biometric_auth_service.dart';
import '../../services/app_lock_service.dart';
import '../../services/notification_service.dart';
import '../../services/notification_preferences.dart';
import '../../services/android_settings_intents.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../config/supabase_config.dart';
import '../../config/legal_links.dart';
import '../../theme/app_theme.dart';
import '../../widgets/weekend_design_system.dart';
import '../../core/theme/app_colors.dart';

/// Weekend account settings: privacy toggles, biometric app lock,
/// account security (2FA / change password / sessions / delete).
class SettingsDialog extends ConsumerStatefulWidget {
  const SettingsDialog({super.key});

  @override
  ConsumerState<SettingsDialog> createState() => _SettingsDialogState();
}

enum _AndroidSettingsTarget {
  notifications,
  battery,
  storage,
  language,
  appInfo,
}

class _SettingsDialogState extends ConsumerState<SettingsDialog> {
  bool _pushNotifications = true;

  bool _biometricLock = false;

  bool _isLoadingBiometric = true;
  bool _togglingBiometric = false;
  bool _isMfaEnabled = false;
  bool _isLoadingMfa = true;

  /// Passkeys registered to the signed-in account.
  bool _isLoadingPasskeys = true;
  int _passkeyCount = 0;

  final _authRepository = AuthRepository();

  @override
  void initState() {
    super.initState();
    _loadBiometricSetting();
    _loadMfaStatus();
    _loadPasskeys();
    _loadPushSetting();
  }

  /// Read the stored push-notification preference.
  ///
  /// `user_settings.push_notifications_enabled` has existed since migration 001
  /// and had no reader, so this switch was hardcoded to `true` and reset on
  /// every open.
  Future<void> _loadPushSetting() async {
    // The device-level master switch is read first: it is the value the phone
    // actually acts on, and it exists before any backend call.
    await NotificationPreferencesStore.instance.load();
    if (!mounted) return;
    setState(
      () => _pushNotifications =
          NotificationPreferencesStore.instance.current.enabled,
    );

    final client = SupabaseConfig.client;
    if (client == null) return;

    final userId = SupabaseConfig.currentUserId;
    if (userId == 'me' || userId == 'unauthenticated') return;

    try {
      final rows = await client
          .from('user_settings')
          .select('push_notifications_enabled')
          .eq('user_id', userId)
          .limit(1);
      if (!mounted || rows.isEmpty) return;
      final stored = rows.first['push_notifications_enabled'];
      // The server value only wins while the device value has never been set
      // away from its default: an explicit local OFF is respected, otherwise
      // deleting the app's local data would silently re-enable alerts the
      // server had already been told were off.
      if (stored is bool &&
          NotificationPreferencesStore.instance.current.isDefault) {
        setState(() => _pushNotifications = stored);
        await NotificationPreferencesStore.instance.setEnabled(stored);
      }
    } catch (_) {
      // A failed read leaves the value already shown; the toggle still works
      // and the next open will re-read.
    }
  }

  /// Persist the push-notification preference.
  ///
  /// Turning notifications ON asks for the OS permission first. `requestPermission`
  /// had no caller anywhere in `lib/`, so the permission was never actually
  /// requested and the switch only changed a local field. If the user declines
  /// at the OS prompt the switch snaps back, because leaving it on while
  /// nothing is delivered is the more misleading state.
  Future<void> _setPushNotifications(bool value) async {
    if (value && !_pushNotifications) {
      // Turning ON asks the OS first. `requestPermission` reports what Android
      // actually granted, so the switch is only moved after the OS agrees.
      try {
        await NotificationService().requestPermission();
      } catch (e) {
        debugPrint('Push permission request failed: ${e.runtimeType}');
      }
      final osEnabled = await NotificationService().areNotificationsEnabled();
      if (!osEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Android is not letting Weekend post notifications. Open Android '
              'notification settings to allow them.',
            ),
          ),
        );
        await _loadPushSetting();
        return;
      }
    }

    // The device master switch is written first, because it is what the phone
    // acts on even if the backend write fails.
    await NotificationPreferencesStore.instance.load();
    await NotificationPreferencesStore.instance.setEnabled(value);
    if (!mounted) return;
    setState(() => _pushNotifications = value);

    final client = SupabaseConfig.client;
    if (client == null) return;
    final userId = SupabaseConfig.currentUserId;
    if (userId == 'me' || userId == 'unauthenticated') return;

    try {
      await client.from('user_settings').upsert({
        'user_id': userId,
        'push_notifications_enabled': value,
      }, onConflict: 'user_id');
    } catch (e) {
      if (!mounted) return;
      // The device switch stays on: it is the value that governs delivery, and
      // the server row being stale does not change what the user sees. The
      // failure is reported rather than hidden.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Alerts are on on this device, but the setting could not be saved '
            'to your account.',
          ),
        ),
      );
    }
  }

  /// Read how many passkeys the account has.
  ///
  /// Failure is not surfaced: "0 passkeys" simply shows the add affordance,
  /// and a transient network error should not block the settings sheet.
  Future<void> _loadPasskeys() async {
    try {
      final passkeys = await _authRepository.listPasskeys();
      if (mounted) {
        setState(() {
          _passkeyCount = passkeys.length;
          _isLoadingPasskeys = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingPasskeys = false);
    }
  }

  /// Offer to register a new passkey, or remove an existing one.
  Future<void> _openPasskeys() async {
    if (_passkeyCount == 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Add a passkey?'),
          content: const Text(
            'Your phone will ask for your fingerprint, face or device PIN. '
            'The passkey is stored in this device\'s secure hardware and can '
            'sign you in without a password.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      final ok = await ref
          .read(authStateProvider.notifier)
          .registerPasskey(friendlyName: 'Weekend on this device');
      if (!mounted) return;
      await _loadPasskeys();
      // Re-checked after the second await: the state may have been disposed
      // while the passkey list was being refetched.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Passkey added. You can now sign in without a password.'
                // The notifier already set a user-safe message; reuse it.
                : ref.read(authStateProvider).error ??
                      'Could not add a passkey.',
          ),
        ),
      );
      return;
    }

    // Existing passkeys: offer removal of the most recent one.
    final passkeys = await _authRepository.listPasskeys();
    if (!mounted || passkeys.isEmpty) return;
    final target = passkeys.first;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove passkey?'),
        content: Text(
          'This removes "${target.friendlyName ?? 'Passkey'}" from your '
          'account. You can add it again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final result = await _authRepository.deletePasskey(target.id);
    if (!mounted) return;
    await _loadPasskeys();
    // Re-checked after the second await: the state may have been disposed
    // while the passkey list was being refetched.
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.message.isEmpty ? 'Passkey removed' : result.message,
        ),
      ),
    );
  }

  Future<void> _loadBiometricSetting() async {
    final enabled = await BiometricAuthService.isBiometricEnabled();
    if (mounted) {
      setState(() {
        _biometricLock = enabled;
        _isLoadingBiometric = false;
      });
    }
  }

  Future<void> _loadMfaStatus() async {
    try {
      final enabled = await _authRepository.isMfaEnabled();
      if (mounted) {
        setState(() {
          _isMfaEnabled = enabled;
          _isLoadingMfa = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingMfa = false);
      }
    }
  }

  /// Turning the app lock on/off.
  ///
  /// Enabling requires a real prompt FIRST: the flag is only persisted after a
  /// successful authentication, so a user can never end up locked out by a
  /// toggle they could not satisfy. Disabling writes through
  /// [AppLockService] so the live lock state stays in sync with storage.
  Future<void> _toggleBiometricLock(bool value) async {
    if (_togglingBiometric) return;
    setState(() => _togglingBiometric = true);
    try {
      if (value) {
        final result = await BiometricAuthService.authenticate(
          localizedReason: 'Confirm to enable Weekend app lock',
          stickyAuth: true,
        );
        if (!result.success) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  result.errorMessage ??
                      'Could not enable app lock. Please try again.',
                ),
              ),
            );
          }
          // The switch stays where the user last saw it: unchanged.
          await _loadBiometricSetting();
          return;
        }
        await AppLockService.instance.setLockEnabled(true);
        if (mounted) setState(() => _biometricLock = true);
      } else {
        await AppLockService.instance.setLockEnabled(false);
        if (mounted) setState(() => _biometricLock = false);
      }
    } catch (e) {
      await _loadBiometricSetting();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _togglingBiometric = false);
    }
  }

  Future<void> _changePassword() async {
    final email = SupabaseConfig.client?.auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No email on this account â€” cannot send reset link.'),
        ),
      );
      return;
    }
    try {
      await _authRepository.resetPassword(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password reset link sent to $email.')),
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not send reset email. Try again.')),
      );
    }
  }

  Future<void> _openSecurity() async {
    Navigator.pop(context);
    if (context.mounted) {
      context.push('/mfa-enrollment');
    }
  }

  Future<void> _openRecoveryRoute(String route) async {
    Navigator.pop(context);
    if (context.mounted) {
      context.push(route);
    }
  }

  /// Opens the Android settings for Weekend.
  ///
  /// Every destination here is owned by the OS — notifications, battery,
  /// storage and language all live in Android's screens, and none of them can
  /// be changed from inside Weekend. Offering a shortcut is the honest thing
  /// an app can do; building a lookalike control that does nothing is not.
  Future<void> _openAndroidSettings(BuildContext dialogContext) async {
    final choice = await showDialog<_AndroidSettingsTarget>(
      context: dialogContext,
      builder: (context) => SimpleDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Android settings'),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          _androidTarget(
            context,
            icon: Icons.notifications_outlined,
            label: 'Notifications',
            value: _AndroidSettingsTarget.notifications,
          ),
          _androidTarget(
            context,
            icon: Icons.battery_saver_outlined,
            label: 'Battery usage',
            value: _AndroidSettingsTarget.battery,
          ),
          _androidTarget(
            context,
            icon: Icons.storage_outlined,
            label: 'Storage',
            value: _AndroidSettingsTarget.storage,
          ),
          _androidTarget(
            context,
            icon: Icons.language_outlined,
            label: 'App language',
            value: _AndroidSettingsTarget.language,
          ),
          _androidTarget(
            context,
            icon: Icons.info_outline_rounded,
            label: 'App info',
            value: _AndroidSettingsTarget.appInfo,
          ),
        ],
      ),
    );
    if (choice == null || !dialogContext.mounted) return;

    final opened = await switch (choice) {
      _AndroidSettingsTarget.notifications =>
        AndroidSettingsIntents.instance.openNotificationSettings(),
      _AndroidSettingsTarget.battery =>
        AndroidSettingsIntents.instance.openBatterySettings(),
      _AndroidSettingsTarget.storage =>
        AndroidSettingsIntents.instance.openStorageSettings(),
      _AndroidSettingsTarget.language =>
        AndroidSettingsIntents.instance.openAppLocaleSettings(),
      _AndroidSettingsTarget.appInfo =>
        AndroidSettingsIntents.instance.openAppDetailsSettings(),
    };

    if (!dialogContext.mounted) return;
    if (!opened) {
      ScaffoldMessenger.of(dialogContext).showSnackBar(
        const SnackBar(
          content: Text(
            'This device does not have that settings screen. Open Weekend in '
            'Android app settings instead.',
          ),
        ),
      );
    }
  }

  Widget _androidTarget(
    BuildContext context, {
    required IconData icon,
    required String label,
    required _AndroidSettingsTarget value,
  }) {
    final theme = Theme.of(context);
    return SimpleDialogOption(
      onPressed: () => Navigator.pop(context, value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 14),
            Text(label, style: theme.textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    Widget tile({
      required IconData icon,
      required String title,
      String? subtitle,
      Widget? trailing,
      VoidCallback? onTap,
      Color? titleColor,
      Color? iconColor,
    }) {
      return ListTile(
        leading: Icon(
          icon,
          color: iconColor ?? theme.colorScheme.onSurfaceVariant,
        ),
        title: Text(
          title,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: titleColor ?? theme.colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
        trailing: trailing,
        onTap: onTap,
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: WeekendGlass.strong(
          padding: EdgeInsets.zero,
          radius: WeekendRadius.xl,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Settings',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    WeekendGlassIconButton(
                      icon: Icons.close_rounded,
                      semanticLabel: 'Close settings',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _AppearanceSelector(),
                      const SizedBox(height: 6),
                      const _LegalLinks(),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        secondary: Icon(
                          Icons.notifications_active_outlined,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        title: Text(
                          'Push Notifications',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          _pushNotifications
                              ? 'Match and message alerts are on'
                              : 'You will only be alerted while the app is open',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                        value: _pushNotifications,
                        onChanged: (value) => _setPushNotifications(value),
                      ),
                      tile(
                        icon: Icons.notifications_outlined,
                        title: 'Notification settings',
                        subtitle:
                            'Master switch, categories, sound, vibration and '
                            'lock-screen content',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          if (context.mounted) {
                            context.push('/notification-settings');
                          }
                        },
                      ),
                      tile(
                        icon: Icons.notifications_none_rounded,
                        title: 'Notifications',
                        subtitle:
                            'Matches, likes, messages and plan activity '
                            'for your account',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          if (context.mounted) {
                            context.push('/notifications');
                          }
                        },
                      ),
                      tile(
                        icon: Icons.admin_panel_settings_outlined,
                        title: 'App permissions',
                        subtitle:
                            'Location, notifications, camera and microphone '
                            'status',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          if (context.mounted) {
                            context.push('/permissions');
                          }
                        },
                      ),
                      tile(
                        icon: Icons.event_available_rounded,
                        title: 'Weekend Plans',
                        subtitle: 'Create, browse and join plans around you',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          if (context.mounted) {
                            context.push('/plans');
                          }
                        },
                      ),
                      tile(
                        icon: Icons.settings_suggest_outlined,
                        title: 'Android app settings',
                        subtitle:
                            'Notifications, battery, storage and language are '
                            'controlled by Android',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () => _openAndroidSettings(context),
                      ),
                      if (_isLoadingBiometric)
                        tile(
                          icon: Icons.fingerprint_rounded,
                          title: 'Biometric App Lock',
                          subtitle: 'Checking this device…',
                          trailing: const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else
                        SwitchListTile(
                          secondary: Icon(
                            Icons.fingerprint_rounded,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          title: Text(
                            'Biometric App Lock',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            'Use fingerprint or face to unlock the app',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                            ),
                          ),
                          value: _biometricLock,
                          onChanged: _toggleBiometricLock,
                        ),
                      tile(
                        icon: Icons.shield_outlined,
                        title: 'Security & 2FA',
                        subtitle: _isLoadingMfa
                            ? 'Checking…'
                            : (_isMfaEnabled
                                  ? 'Two-factor authentication is ON'
                                  : 'Two-factor authentication is OFF'),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: _openSecurity,
                      ),
                      tile(
                        icon: Icons.key_rounded,
                        title: 'Passkeys',
                        subtitle: _isLoadingPasskeys
                            ? 'Checking…'
                            : (_passkeyCount == 0
                                  ? 'Sign in without a password using your '
                                        'fingerprint, face or device PIN'
                                  : '$_passkeyCount passkey'
                                        '${_passkeyCount == 1 ? '' : 's'} on this '
                                        'account'),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: _isLoadingPasskeys ? null : _openPasskeys,
                      ),
                      tile(
                        icon: Icons.phone_android_rounded,
                        title: 'Authenticator app (recovery)',
                        subtitle:
                            'Use Google Authenticator or a similar app to '
                            'recover your account',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () =>
                            _openRecoveryRoute('/settings/authenticator'),
                      ),
                      tile(
                        icon: Icons.devices_rounded,
                        title: 'Trusted devices',
                        subtitle:
                            'Approve password recovery from another '
                            'registered device',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () =>
                            _openRecoveryRoute('/settings/trusted-devices'),
                      ),
                      tile(
                        icon: Icons.password_rounded,
                        title: 'Change password',
                        subtitle: 'Email a reset link',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: _changePassword,
                      ),
                      tile(
                        icon: Icons.language_rounded,
                        title: 'Language',
                        subtitle: 'English (more languages planned)',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'English is the supported language in this '
                                'release.',
                              ),
                            ),
                          );
                        },
                      ),
                      tile(
                        icon: Icons.visibility_off_outlined,
                        title: 'Privacy',
                        subtitle:
                            'Incognito, snooze, away note, travel mode '
                            'and online status',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          showDialog(
                            context: context,
                            builder: (dialogContext) =>
                                const PrivacyModesDialog(),
                          );
                        },
                      ),
                      tile(
                        icon: Icons.support_agent_rounded,
                        title: 'Support',
                        subtitle: 'Questions, safety concerns and scam reports',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          showDialog(
                            context: context,
                            builder: (dialogContext) => const SupportDialog(),
                          );
                        },
                      ),
                      tile(
                        icon: Icons.location_on_outlined,
                        title: 'Location settings',
                        subtitle: 'Discovery radius and location sharing',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          if (context.mounted) {
                            context.push('/location-settings');
                          }
                        },
                      ),
                      tile(
                        icon: Icons.health_and_safety_outlined,
                        title: 'Safety Center',
                        subtitle: 'Blocking, reporting and safety tools',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          showDialog(
                            context: context,
                            builder: (context) => const SafetyCenterDialog(),
                          );
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                        child: Divider(
                          color: theme.colorScheme.error.withValues(
                            alpha: 0.22,
                          ),
                        ),
                      ),
                      tile(
                        icon: Icons.delete_outline_rounded,
                        title: 'Delete Account',
                        titleColor: theme.colorScheme.error,
                        iconColor: theme.colorScheme.error,
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: theme.colorScheme.error,
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          _showDeleteAccountDialog(context);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDeleteAccountDialog(BuildContext dialogContext) {
    final messenger = ScaffoldMessenger.of(dialogContext);
    // Held outside the builder so they survive the StatefulBuilder rebuilds
    // below and are not recreated (and cleared) on every keystroke.
    final passwordController = TextEditingController();
    final confirmationController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    // Not barrier-dismissible: a half-submitted irreversible deletion must
    // not be dismissible by tapping outside while the server is deciding.
    showDialog<void>(
      context: dialogContext,
      barrierDismissible: false,
      builder: (context) {
        var deleting = false;
        var understood = false;
        String? deletionError;
        String? deletionReference;
        String? deletionStatus;

        /// Shared by the button and the keyboard "done" action, so both paths
        /// validate first and both report a failure the same way.
        Future<void> confirmDelete(StateSetter setState) async {
          if (deleting) return;
          if (!(formKey.currentState?.validate() ?? false)) return;
          if (!understood) {
            setState(
              () => deletionError = 'Tick the confirmation box to continue.',
            );
            return;
          }

          setState(() {
            deleting = true;
            deletionError = null;
          });
          final deleted = await ref
              .read(authStateProvider.notifier)
              .deleteAccount(password: passwordController.text);

          if (!context.mounted) return;

          final notifier = ref.read(authStateProvider.notifier);
          if (deleted) {
            final reference = notifier.lastDeletionReference;
            messenger.showSnackBar(
              SnackBar(
                duration: const Duration(seconds: 8),
                content: Text(
                  reference == null
                      ? 'Your account has been deleted.'
                      : 'Your account has been deleted. Reference: $reference',
                ),
              ),
            );
            Navigator.pop(context);
            if (dialogContext.mounted) {
              dialogContext.go('/onboarding');
            }
            return;
          }

          // Stay on the dialog so the user can correct a mistyped password
          // rather than being dropped back into settings with no idea what
          // happened. The lifecycle reference/status (when the backend
          // supplied them) are shown inline as well as in the snackbar.
          setState(() {
            deleting = false;
            deletionError =
                ref.read(authStateProvider).error ??
                'Account deletion failed. Try again.';
            deletionReference = notifier.lastDeletionReference;
            deletionStatus = notifier.lastDeletionStatus;
          });
          messenger.showSnackBar(SnackBar(content: Text(deletionError!)));
        }

        return StatefulBuilder(
          builder: (context, setState) => WeekendGlassDialog(
            title: 'Delete Account',
            destructive: true,
            icon: Icons.delete_forever_outlined,
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'This permanently deletes your Weekend account. The '
                    'following will be removed:',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '• Your sign-in account, profile and date of birth\n'
                    '• Your photos and verification images\n'
                    '• Your likes, matches, conversations and the messages '
                    'you sent\n'
                    '• Your preferences, location/discovery settings, device '
                    'tokens and notifications\n'
                    '• Your plans, blocks, reports you filed and other '
                    'account records',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Limited exception: a record may be retained only where '
                    'required for an active safety investigation, fraud '
                    'prevention or a legal obligation. Where this applies, '
                    'direct identifiers are removed where possible and '
                    'access is restricted to authorised personnel. Deletion '
                    'cannot be undone; to use Weekend again you would need a '
                    'new account.',
                  ),
                  const SizedBox(height: 16),
                  // Deletion is irreversible, and a live session token is
                  // routinely long-lived and left in a device cache, so the
                  // server requires the account password as proof before it
                  // will act. Without this field the request is rejected.
                  TextFormField(
                    controller: passwordController,
                    obscureText: true,
                    enabled: !deleting,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm your password',
                      helperText: 'Required to delete your account',
                    ),
                    validator: (value) => (value == null || value.isEmpty)
                        ? 'Enter your password to confirm.'
                        : null,
                    onFieldSubmitted: (_) => confirmDelete(setState),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmationController,
                    enabled: !deleting,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Type DELETE to confirm',
                      helperText: 'Type DELETE exactly as shown',
                    ),
                    validator: (value) =>
                        (value ?? '').trim().toUpperCase() == 'DELETE'
                        ? null
                        : 'Type DELETE to confirm.',
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: understood,
                    onChanged: deleting
                        ? null
                        : (value) =>
                              setState(() => understood = value ?? false),
                    title: const Text(
                      'I understand this permanently deletes my account '
                      'and cannot be undone.',
                    ),
                  ),
                  if (deletionReference != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Reference: $deletionReference'
                      '${deletionStatus != null ? ' · Status: $deletionStatus' : ''}',
                    ),
                  ],
                  if (deletionError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      deletionError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: deleting ? null : () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: deleting ? null : () => confirmDelete(setState),
                child: deleting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        'Delete permanently',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      passwordController.dispose();
      confirmationController.dispose();
    });
  }
}

/// Public policy documents, reachable from inside the app.
///
/// Google Play requires the privacy policy and the account-deletion page to be
/// easy to find, including for reviewers testing a signed build. These links
/// point only at the verified GitHub Pages copies; the parked `weekend.app`
/// domain is intentionally never used here.
class _LegalLinks extends StatelessWidget {
  const _LegalLinks();

  Future<void> _open(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    void showFailure() {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Could not open that page. Check your connection.'),
        ),
      );
    }

    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) showFailure();
    } catch (_) {
      if (context.mounted) showFailure();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Legal & safety information',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 3),
          Text(
            'Policies and safety guidance are published online.',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 6),
          for (final entry in WeekendLegalLinks.entries)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.open_in_new_rounded, size: 18, color: muted),
              title: Text(entry.label, style: theme.textTheme.bodyMedium),
              onTap: () => _open(context, entry.url),
            ),
        ],
      ),
    );
  }
}

/// Day / Night / Auto appearance selector.
///
/// The three cards are real controls over [themeModeProvider]; the selected
/// value is persisted before the next frame.  `Auto` maps to
/// `ThemeMode.system`, so it follows the device without resetting the choice.
class _AppearanceSelector extends ConsumerWidget {
  const _AppearanceSelector();

  static const _options = <(ThemeMode, String, String, IconData)>[
    (ThemeMode.light, 'Day', 'Always light', Icons.wb_sunny_rounded),
    (ThemeMode.dark, 'Night', 'Always dark', Icons.nightlight_round),
    (ThemeMode.system, 'Auto', 'Follows device', Icons.phone_android_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final current = ref.watch(themeModeProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Appearance', style: theme.textTheme.titleMedium),
          const SizedBox(height: 3),
          Text(
            'Choose how Weekend looks. Auto follows your device.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var index = 0; index < _options.length; index++) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(
                  child: _AppearanceCard(
                    mode: _options[index].$1,
                    label: _options[index].$2,
                    description: _options[index].$3,
                    icon: _options[index].$4,
                    selected: current == _options[index].$1,
                    onTap: () => ref
                        .read(themeModeProvider.notifier)
                        .set(_options[index].$1),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _AppearanceCard extends StatelessWidget {
  final ThemeMode mode;
  final String label;
  final String description;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _AppearanceCard({
    required this.mode,
    required this.label,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      button: true,
      selected: selected,
      label: '$label appearance, $description',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(WeekendRadius.md),
          onTap: onTap,
          child: AnimatedContainer(
            duration: WeekendMotion.standard,
            curve: WeekendMotion.curve,
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(WeekendRadius.md),
              gradient: selected
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        theme.colorScheme.primary.withValues(alpha: 0.22),
                        AppColors.violet.withValues(alpha: 0.16),
                      ],
                    )
                  : null,
              color: selected
                  ? null
                  : (isDark
                        ? Colors.white.withValues(alpha: 0.045)
                        : Colors.black.withValues(alpha: 0.025)),
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary.withValues(alpha: 0.72)
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? theme.colorScheme.primary.withValues(alpha: 0.18)
                            : theme.colorScheme.onSurface.withValues(
                                alpha: 0.055,
                              ),
                      ),
                      child: Icon(
                        icon,
                        size: 22,
                        color: selected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (selected)
                      Positioned(
                        right: -6,
                        top: -6,
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 17,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
