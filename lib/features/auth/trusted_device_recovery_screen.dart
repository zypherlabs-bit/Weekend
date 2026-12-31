import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../providers/recovery_provider.dart';
import '../../services/trusted_device_service.dart';
import '../../widgets/weekend_design_system.dart';

/// Trusted-device recovery: the user approves the password reset from another
/// device already trusted by their account. The approving device computes an
/// HMAC signature over the recovery challenge and shows an approval code;
/// this screen parses and submits it. Knowing the email address alone is
/// never enough — the signature requires the approving device's key.
class TrustedDeviceRecoveryScreen extends ConsumerStatefulWidget {
  const TrustedDeviceRecoveryScreen({super.key});

  @override
  ConsumerState<TrustedDeviceRecoveryScreen> createState() =>
      _TrustedDeviceRecoveryScreenState();
}

class _TrustedDeviceRecoveryScreenState
    extends ConsumerState<TrustedDeviceRecoveryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _signatureController = TextEditingController();
  bool _verifying = false;

  @override
  void dispose() {
    _signatureController.dispose();
    super.dispose();
  }

  String? _validateSignature(String? v) {
    if (v == null || v.trim().isEmpty) return 'Please enter the approval code';
    if (TrustedDeviceService.parseApproval(v) == null) {
      return 'That does not look like an approval code. Paste the full '
          'code shown on your trusted device.';
    }
    return null;
  }

  Future<void> _verify() async {
    if (_verifying) return;
    if (!_formKey.currentState!.validate()) return;
    final state = ref.read(recoveryProvider);
    final challengeId = state.challengeId;
    if (challengeId == null || challengeId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No active recovery challenge. Please start over.'),
          backgroundColor: AppColors.errorRed,
        ),
      );
      context.go('/forgot-password');
      return;
    }
    final approval = TrustedDeviceService.parseApproval(
      _signatureController.text,
    );
    if (approval == null) return;
    setState(() => _verifying = true);
    try {
      await ref
          .read(recoveryProvider.notifier)
          .verifyTrustedDevice(
            deviceId: approval.deviceId,
            signature: approval.signature,
            timestamp: approval.timestamp,
          );
      if (!mounted) return;
      final next = ref.read(recoveryProvider);
      if (next.error != null) {
        setState(() => _verifying = false);
        return;
      }
      if (next.resetToken != null) {
        context.go('/recover/new-password');
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final recovery = ref.watch(recoveryProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Approve from Trusted Device'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/forgot-password'),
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
                child: Icon(
                  Icons.devices_outlined,
                  size: 36,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Approve from a trusted device',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Open Weekend on another device already trusted by this '
                'account, go to Settings → Trusted devices, and choose '
                '"Approve a recovery request". Paste this challenge code '
                'there, then enter the approval code it shows you here. '
                'If you have no registered trusted device, this method '
                'cannot be used.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              if (recovery.challengeId != null) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
                    borderRadius: BorderRadius.circular(WeekendRadius.md),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Recovery challenge',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        recovery.challengeId!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          letterSpacing: 0.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        icon: const Icon(Icons.copy, size: 18),
                        label: const Text('Copy challenge code'),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await Clipboard.setData(
                            ClipboardData(text: recovery.challengeId!),
                          );
                          if (!mounted) return;
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Challenge code copied.'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _signatureController,
                      decoration: const InputDecoration(
                        labelText: 'Approval code',
                        hintText: 'Paste the code from your trusted device',
                        prefixIcon: Icon(Icons.devices),
                      ),
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      maxLines: 3,
                      validator: _validateSignature,
                    ),
                    const SizedBox(height: 20),
                    WeekendGlassButton(
                      label: _verifying ? 'Verifying…' : 'Submit approval',
                      icon: Icons.check,
                      loading: _verifying,
                      onPressed: _verifying ? null : _verify,
                    ),
                    const SizedBox(height: 16),
                    if (recovery.error != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorRed.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          recovery.error!,
                          style: const TextStyle(color: AppColors.errorRed),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: _verifying
                          ? null
                          : () => context.go('/forgot-password'),
                      child: const Text('Choose another method'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
