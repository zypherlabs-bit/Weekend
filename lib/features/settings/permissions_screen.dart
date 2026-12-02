import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/android_settings_intents.dart';
import '../../services/permission_status_service.dart';

/// App permissions.
///
/// Shows what Android has actually granted, for every permission a shipped
/// feature needs, and offers exactly two routes forward: ask Android (offered
/// only while Android will still show a dialog) or open the app's Android
/// settings. There is no fake switch here — a control that cannot change the
/// OS state is worse than none.
class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen> {
  final PermissionStatusService _service = PermissionStatusService.instance;

  List<AppPermission> _permissions = const [];
  bool _loading = true;
  String? _pendingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final permissions = await _service.readAll();
    if (!mounted) return;
    setState(() {
      _permissions = permissions;
      _loading = false;
    });
  }

  /// Asks Android, then reports the outcome honestly.
  ///
  /// `request` already returns `permanentlyDenied` once Android has recorded a
  /// refusal, so the refusal message offers the settings route instead of
  /// asking the OS for a dialog it will no longer show.
  Future<void> _ask(AppPermission permission) async {
    setState(() => _pendingId = permission.id);
    try {
      final updated = await _service.request(permission.id);
      if (!mounted) return;
      if (updated == null) return;
      setState(() {
        _permissions = [
          for (final row in _permissions)
            if (row.id == updated.id) updated else row,
        ];
      });
      if (!updated.isGranted && !updated.canAskAgain) {
        _showBlocked(updated);
      }
    } finally {
      if (mounted) setState(() => _pendingId = null);
    }
  }

  void _showBlocked(AppPermission permission) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${permission.title} is blocked. Open Weekend\'s Android settings to '
          'allow it.',
        ),
        action: SnackBarAction(
          label: 'Settings',
          onPressed: () => _openSettings(permission),
        ),
      ),
    );
  }

  Future<void> _openSettings(AppPermission permission) async {
    final opened = await _service.openSettings(permission.settingsTarget);
    if (!mounted) return;
    if (!opened) _reportUnavailable();
  }

  Future<void> _openLocationSettings() async {
    final opened = await AndroidSettingsIntents.instance.openLocationSettings();
    if (!mounted) return;
    if (!opened) _reportUnavailable();
  }

  Future<void> _openBatterySettings() async {
    final opened = await AndroidSettingsIntents.instance.openBatterySettings();
    if (!mounted) return;
    if (!opened) _reportUnavailable();
  }

  /// Reports a refused launch against the messenger captured before the await,
  /// so the message always has a live host.
  void _reportUnavailable() {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('This device does not have that settings screen.'),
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
          'App permissions',
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: Icon(Icons.refresh_rounded, color: colorScheme.onSurface),
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: colorScheme.primary))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _ExplanationCard(
                  icon: Icons.info_outline_rounded,
                  title: 'Only what Weekend uses',
                  body:
                      'Weekend asks for the permissions its features need, and '
                      'nothing more. Each one is re-read every time this screen '
                      'opens, because Android can revoke permissions without '
                      'telling an app.',
                  tint: colorScheme.primary,
                ),
                const SizedBox(height: 24),
                for (final permission in _permissions) ...[
                  _PermissionCard(
                    permission: permission,
                    busy: _pendingId == permission.id,
                    onAsk: () => _ask(permission),
                    onOpenSettings: () => _openSettings(permission),
                    onOpenLocationSettings: _openLocationSettings,
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 8),
                _ExplanationCard(
                  icon: Icons.history_rounded,
                  title: 'If Android turned a permission off',
                  body: unusedAppResetExplanation(),
                ),
                const SizedBox(height: 12),
                _ExplanationCard(
                  icon: Icons.battery_saver_outlined,
                  title: 'If alerts arrive late',
                  body:
                      'Phone makers add their own battery restrictions on top '
                      'of Android\'s, and they can delay or drop background '
                      'delivery. Battery optimisation is an Android setting, '
                      'not something Weekend can switch for you.',
                  actionLabel: 'Battery settings',
                  onPressed: _openBatterySettings,
                ),
              ],
            ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.permission,
    required this.busy,
    required this.onAsk,
    required this.onOpenSettings,
    required this.onOpenLocationSettings,
  });

  final AppPermission permission;
  final bool busy;
  final VoidCallback onAsk;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenLocationSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final Color statusColor = permission.isGranted
        ? colorScheme.primary
        : (permission.isPermanentlyDenied
              ? colorScheme.error
              : colorScheme.onSurfaceVariant);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.onSurface.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.onSurface.withValues(alpha: 0.09),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(permission.icon, color: colorScheme.onSurface),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  permission.title,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: busy
                    ? SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: statusColor,
                        ),
                      )
                    : Text(
                        permission.statusLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            permission.rationale,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurface.withValues(alpha: 0.7),
              height: 1.45,
            ),
          ),
          if (permission.isLocationServiceOff) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.gps_off_rounded,
                  size: 16,
                  color: colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Device location is off, so nearby discovery cannot work '
                    'even with the permission allowed.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (permission.canAskAgain && !permission.isGranted)
                FilledButton(
                  onPressed: busy ? null : onAsk,
                  style: FilledButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                  ),
                  child: const Text('Allow'),
                ),
              if (!permission.isGranted)
                OutlinedButton(
                  onPressed: onOpenSettings,
                  child: const Text('Open Android settings'),
                ),
              if (permission.isLocationServiceOff)
                OutlinedButton(
                  onPressed: onOpenLocationSettings,
                  child: const Text('Turn on location'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExplanationCard extends StatelessWidget {
  const _ExplanationCard({
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onPressed,
    this.tint,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onPressed;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.onSurface.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.onSurface.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: tint ?? colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurface.withValues(alpha: 0.7),
              height: 1.45,
            ),
          ),
          if (actionLabel != null && onPressed != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onPressed,
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}