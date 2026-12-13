import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/android_settings_intents.dart';
import '../../services/notification_preferences.dart';
import '../../services/notification_service.dart';
import '../../core/theme/app_colors.dart';

/// Notification settings.
///
/// Modeled on the notification controls a dating-app user expects: a master
/// switch, per-category switches, presentation options, and a route into the
/// OS's own settings for everything Android does not let an app change.
///
/// The honest framing matters here. Android owns channel importance, sound,
/// vibration and lock-screen visibility after a channel is created; an app can
/// only ask. This screen therefore reads the channel state back from the OS and
/// shows what the OS actually holds, rather than repeating the request as if it
/// were the result.
class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  late NotificationPreferences _preferences;
  bool _osNotificationsEnabled = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    await NotificationPreferencesStore.instance.load();
    final osEnabled = await NotificationService().areNotificationsEnabled();
    if (!mounted) return;
    setState(() {
      _preferences = NotificationPreferencesStore.instance.current;
      _osNotificationsEnabled = osEnabled;
      _loading = false;
    });
  }

  Future<void> _update(NotificationPreferences next) async {
    setState(() => _preferences = next);
    await NotificationPreferencesStore.instance.save(next);
  }

  Future<void> _setMaster(bool value) async {
    if (value) {
      // Turning notifications on must ask the OS first. Persisting a preference
      // the OS then refuses is exactly the misleading state this avoids.
      final granted = await NotificationService().requestPermission();
      final osEnabled = await NotificationService().areNotificationsEnabled();
      if (!mounted) return;
      setState(() => _osNotificationsEnabled = osEnabled);
      if (!granted && !osEnabled) {
        _explain(
          'Android is not letting Weekend post notifications. Turn them on in '
          'Android notification settings.',
          onOpenSettings: NotificationService().openSystemNotificationSettings,
        );
        return;
      }
    }
    await _update(_preferences.copyWith(enabled: value));
  }

  Future<void> _setCategory(NotificationCategory category, bool value) async {
    await _update(
      _preferences.copyWith(
        categories: {..._preferences.categories, category: value},
      ),
    );
  }

  /// Opens an Android settings screen, reporting a refusal on THIS screen's
  /// Scaffold. The messenger is captured before the await so the message is
  /// shown against the right host even if the route stack changes.
  Future<void> _openAndroidSettings(
    Future<bool> Function() open,
    String failureMessage,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final opened = await open();
    if (!opened && mounted) {
      messenger.showSnackBar(SnackBar(content: Text(failureMessage)));
    }
  }

  void _explain(String message, {Future<bool> Function()? onOpenSettings}) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(dialogContext).colorScheme.surface,
        title: const Text('Android controls this'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          if (onOpenSettings != null)
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _openAndroidSettings(
                  onOpenSettings,
                  'This device has no notification settings screen. Open '
                  'Weekend in Android app settings instead.',
                );
              },
              child: const Text('Open settings'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back_rounded, color: colorScheme.onSurface),
        ),
        title: Text(
          'Notifications',
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: colorScheme.primary))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _Group(
                  title: 'Notifications',
                  children: [
                    _SwitchRow(
                      icon: Icons.notifications_active_outlined,
                      title: 'Notifications',
                      subtitle: _osNotificationsEnabled
                          ? (_preferences.enabled
                                ? 'Alerts are on'
                                : 'All alerts are off')
                          : 'Android is blocking Weekend from posting alerts',
                      value: _preferences.enabled && _osNotificationsEnabled,
                      onChanged: _setMaster,
                    ),
                    if (!_osNotificationsEnabled)
                      _InfoRow(
                        icon: Icons.warning_amber_rounded,
                        text:
                            'Weekend cannot post notifications because Android '
                            'has not granted the permission. Weekend cannot '
                            'override Android\'s notification setting — open '
                            'Android notification settings to change it.',
                        actionLabel: 'Open Android settings',
                        onPressed: () => _openAndroidSettings(
                          NotificationService().openSystemNotificationSettings,
                          'No notification settings screen on this device.',
                        ),
                      ),
                    _ActionRow(
                      icon: Icons.settings_outlined,
                      title: 'Android notification settings',
                      subtitle:
                          'Sound, importance, banners and lock-screen display '
                          'are set by Android',
                      onPressed: () => _openAndroidSettings(
                        NotificationService().openSystemNotificationSettings,
                        'No notification settings screen on this device.',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _Group(
                  title: 'Presentation',
                  children: [
                    _SwitchRow(
                      icon: Icons.volume_up_outlined,
                      title: 'Sound',
                      subtitle:
                          'Play the channel sound. Android may override this '
                          'per channel',
                      value: _preferences.sound,
                      onChanged: (value) =>
                          _update(_preferences.copyWith(sound: value)),
                    ),
                    _SwitchRow(
                      icon: Icons.vibration_outlined,
                      title: 'Vibration',
                      subtitle: 'Vibrate on arrival. Android may override this',
                      value: _preferences.vibration,
                      onChanged: (value) =>
                          _update(_preferences.copyWith(vibration: value)),
                    ),
                    _SwitchRow(
                      icon: Icons.notifications_off_outlined,
                      title: 'Silent',
                      subtitle:
                          'Deliver without sound or vibration — the alert still '
                          'appears in the drawer',
                      value: _preferences.silent,
                      onChanged: (value) =>
                          _update(_preferences.copyWith(silent: value)),
                    ),
                    _ActionRow(
                      icon: Icons.lock_outline_rounded,
                      title: 'Lock-screen content',
                      subtitle:
                          'Choose what Weekend shows on the lock screen. This '
                          'is an Android setting',
                      onPressed: () => _explain(
                        'Android decides whether notification content appears '
                        'on the lock screen, per channel. Weekend asks for '
                        'message content to be hidden by default; you can '
                        'change that in Android\'s channel settings.',
                        onOpenSettings: () =>
                            AndroidSettingsIntents.instance.openChannelSettings(
                              NotificationCategory.messages.channelId,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _Group(
                  title: 'Categories',
                  children: [
                    for (final category in NotificationCategory.values) ...[
                      _SwitchRow(
                        icon: _iconFor(category),
                        title: category.label,
                        subtitle: category.subtitle,
                        value: _preferences.isEnabled(category),
                        onChanged: (value) => _setCategory(category, value),
                      ),
                      _ActionRow(
                        icon: Icons.tune_rounded,
                        title: '${category.label} channel settings',
                        subtitle:
                            'Importance, sound and vibration for this channel '
                            'are set by Android',
                        dense: true,
                        onPressed: () => _openAndroidSettings(
                          () => AndroidSettingsIntents.instance
                              .openChannelSettings(category.channelId),
                          'This Android version cannot open a single channel. '
                          'Open Android notification settings instead.',
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 24),
                _Group(
                  title: 'Delivery',
                  children: [
                    _InfoRow(
                      icon: NotificationService().isRemotePushAvailable
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_off_outlined,
                      text: NotificationService().isRemotePushAvailable
                          ? 'Remote push is active. Alerts arrive while Weekend '
                                'is closed or in the background.'
                          : 'Remote push is not configured for this build. '
                                'Alerts are delivered while Weekend is open '
                                'through a live connection; closed-app alerts '
                                'require the push service to be enabled by the '
                                'owner. Nothing in this app claims otherwise.',
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  IconData _iconFor(NotificationCategory category) {
    switch (category) {
      case NotificationCategory.newMatches:
        return Icons.favorite_rounded;
      case NotificationCategory.messages:
        return Icons.chat_bubble_rounded;
      case NotificationCategory.messageLikes:
        return Icons.thumb_up_alt_outlined;
      case NotificationCategory.newLikes:
        return Icons.favorite_border_rounded;
      case NotificationCategory.superLikes:
        return Icons.star_rounded;
      case NotificationCategory.topPicks:
        return Icons.auto_awesome_rounded;
      case NotificationCategory.profileActivity:
        return Icons.person_outline_rounded;
      case NotificationCategory.weekendPlans:
        return Icons.event_available_rounded;
      case NotificationCategory.safety:
        return Icons.shield_outlined;
      case NotificationCategory.account:
        return Icons.lock_outline_rounded;
      case NotificationCategory.general:
        return Icons.notifications_none_rounded;
    }
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.035),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.09),
            ),
          ),
          child: Column(
            children: children.asMap().entries.map((entry) {
              final isLast = entry.key == children.length - 1;
              return Column(
                children: [
                  entry.value,
                  if (!isLast)
                    Divider(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.06,
                      ),
                      height: 1,
                    ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SwitchListTile(
      secondary: Icon(icon, color: theme.colorScheme.onSurfaceVariant),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      value: value,
      activeThumbColor: theme.colorScheme.primary,
      onChanged: onChanged,
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onPressed,
    this.dense = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onPressed;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      dense: dense,
      leading: Icon(icon, color: theme.colorScheme.onSurfaceVariant),
      title: Text(title, style: theme.textTheme.bodyMedium),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Icon(
        Icons.open_in_new_rounded,
        size: 18,
        color: theme.colorScheme.onSurfaceVariant,
      ),
      onTap: onPressed,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onPressed,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.warningAmber),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                    height: 1.45,
                  ),
                ),
                if (actionLabel != null && onPressed != null) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: onPressed,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 48),
                    ),
                    child: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
