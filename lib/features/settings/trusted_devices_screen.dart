import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../services/trusted_device_service.dart';
import '../../widgets/weekend_design_system.dart';

/// Settings screen for managing trusted devices. Lists the caller's trusted
/// devices (metadata only, no key material), registers this device with a
/// freshly generated cryptographic key held in secure storage, revokes
/// devices, and approves password-recovery requests started on another
/// device.
class TrustedDevicesScreen extends ConsumerStatefulWidget {
  const TrustedDevicesScreen({super.key});

  @override
  ConsumerState<TrustedDevicesScreen> createState() =>
      _TrustedDevicesScreenState();
}

class _TrustedDevicesScreenState extends ConsumerState<TrustedDevicesScreen> {
  bool _loading = true;
  String? _error;
  List<TrustedDevice> _devices = const [];
  bool _registering = false;
  final _nameController = TextEditingController(
    text: TrustedDeviceService.defaultDeviceName(),
  );
  final _challengeController = TextEditingController();
  String? _approvalPayload;

  @override
  void dispose() {
    _nameController.dispose();
    _challengeController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final devices = await ref
          .read(authRepositoryProvider)
          .listTrustedDevices();
      if (!mounted) return;
      setState(() {
        _devices = devices;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load trusted devices.';
      });
    }
  }

  Future<void> _register() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a device name.');
      return;
    }
    setState(() {
      _registering = true;
      _error = null;
    });
    try {
      // The device key is generated on this device and stored in secure
      // storage; it is never typed in or shown.
      final result = await TrustedDeviceService.registerThisDevice(
        repo: ref.read(authRepositoryProvider),
        deviceName: name,
      );
      if (!mounted) return;
      if (result.success) {
        setState(() => _registering = false);
        await _load();
      } else {
        setState(() {
          _registering = false;
          _error = result.error ?? 'Could not register this trusted device.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _registering = false;
        _error = 'Could not register this trusted device.';
      });
    }
  }

  Future<void> _approveRecovery() async {
    final challengeId = _challengeController.text.trim();
    if (challengeId.isEmpty) {
      setState(
        () => _error =
            'Paste the recovery challenge code from the '
            'other device first.',
      );
      return;
    }
    setState(() {
      _error = null;
      _approvalPayload = null;
    });
    final payload = await TrustedDeviceService.approveChallenge(
      challengeId,
      _devices,
    );
    if (!mounted) return;
    if (payload == null) {
      setState(
        () => _error =
            'This device holds no trusted-device key for '
            'this account, so it cannot approve recovery. Register this '
            'device first, or approve from a device that is registered.',
      );
      return;
    }
    setState(() => _approvalPayload = payload);
  }

  Future<void> _revoke(String deviceId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Revoke trusted device?'),
        content: const Text(
          'This device will no longer be able to approve password recovery '
          'for your account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _error = null);
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .revokeTrustedDevice(deviceId);
      if (!mounted) return;
      if (result.success) {
        await TrustedDeviceService.forgetKey(deviceId);
        await _load();
      } else {
        setState(
          () => _error = result.error ?? 'Could not revoke this device.',
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not revoke this device.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Trusted devices'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(Icons.devices, size: 36, color: scheme.primary),
              ),
              const SizedBox(height: 24),
              Text(
                'Trusted devices',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Trusted devices can approve password recovery for this '
                'account. Register each device you use regularly.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else ...[
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorRed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AppColors.errorRed),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_devices.isEmpty) ...[
                  Text(
                    'No trusted devices yet.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                ] else ...[
                  ..._devices.map(
                    (device) => _DeviceTile(
                      device: device,
                      onRevoke: () => _revoke(device.id),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                WeekendGlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Register a new trusted device',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Device name',
                          hintText: 'My phone',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Weekend generates a cryptographic key on this '
                        'device and stores it in secure storage. It is '
                        'never shown to you.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      WeekendGlassButton(
                        label: _registering
                            ? 'Registering…'
                            : 'Register this device',
                        icon: Icons.add,
                        loading: _registering,
                        onPressed: _registering ? null : _register,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                WeekendGlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Approve a recovery request',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'On the locked-out device, Weekend shows a recovery '
                        'challenge code. Paste it here to create an approval '
                        'code, then enter that approval code on the other '
                        'device. The request expires after 10 minutes.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _challengeController,
                        decoration: const InputDecoration(
                          labelText: 'Recovery challenge code',
                          hintText: 'Paste the code from the other device',
                        ),
                      ),
                      const SizedBox(height: 16),
                      WeekendGlassButton(
                        label: 'Create approval code',
                        icon: Icons.verified_user_outlined,
                        onPressed: _approveRecovery,
                      ),
                      if (_approvalPayload != null) ...[
                        const SizedBox(height: 16),
                        SelectableText(
                          _approvalPayload!,
                          style: const TextStyle(fontFamily: 'monospace'),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          icon: const Icon(Icons.copy),
                          label: const Text('Copy approval code'),
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            await Clipboard.setData(
                              ClipboardData(text: _approvalPayload!),
                            );
                            if (!mounted) return;
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('Approval code copied.'),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  final TrustedDevice device;
  final VoidCallback onRevoke;

  const _DeviceTile({required this.device, required this.onRevoke});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final expired = device.isExpired;

    return WeekendGlassCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color:
                  (device.isActive && !expired
                          ? AppColors.successGreen
                          : scheme.onSurfaceVariant)
                      .withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              device.isActive && !expired ? Icons.check_circle : Icons.error,
              color: device.isActive && !expired
                  ? AppColors.successGreen
                  : scheme.onSurfaceVariant,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.deviceName.isNotEmpty
                      ? device.deviceName
                      : 'Unnamed device',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  expired
                      ? 'Expired ${_ago(device.expiresAt)}'
                      : device.isActive
                      ? 'Active'
                      : 'Inactive',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: expired || !device.isActive
                        ? AppColors.errorRed
                        : AppColors.successGreen,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (device.lastApprovedAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Last approved ${_ago(device.lastApprovedAt!)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => onRevoke(),
            tooltip: 'Revoke device',
          ),
        ],
      ),
    );
  }

  static String _ago(DateTime when) {
    final diff = DateTime.now().difference(when);
    if (diff.inDays > 0) return '${diff.inDays} day(s) ago';
    if (diff.inHours > 0) return '${diff.inHours} hour(s) ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes} minute(s) ago';
    return 'just now';
  }
}
