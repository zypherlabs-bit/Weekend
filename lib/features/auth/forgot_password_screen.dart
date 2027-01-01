import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_radii.dart';
import '../../providers/recovery_provider.dart';
import '../../services/biometric_device_service.dart';
import '../../services/passkey_service.dart';
import '../../widgets/weekend_design_system.dart';
import '../../core/theme/app_colors.dart';

/// Forgot password / account recovery entry point.
///
/// The user enters their account identifier, then chooses one of three
/// recovery methods. Every method is verified by the backend before a
/// password reset is authorized - the client never changes a password on its
/// own authority.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _identifierController.dispose();
    super.dispose();
  }

  String? _validateIdentifier(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Please enter your email address';
    if (!v.contains('@') || !v.contains('.')) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  Future<void> _start(String method) async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;
    final identifier = _identifierController.text.trim();
    setState(() => _submitting = true);
    try {
      await ref.read(recoveryProvider.notifier).setIdentifier(identifier);
      if (!mounted) return;
      await ref.read(recoveryProvider.notifier).startRecovery(method);
      if (!mounted) return;
      final state = ref.read(recoveryProvider);
      if (state.error != null) {
        setState(() => _submitting = false);
        return;
      }
      switch (method) {
        case 'passkey':
          context.go('/recover/passkey');
          break;
        case 'trusted_device':
          context.go('/recover/trusted-device');
          break;
        case 'biometric_device':
          context.go('/recover/biometric-device');
          break;
        case 'hardware_key':
          context.go('/recover/hardware-key');
          break;
        case 'totp':
          context.go('/recover/totp');
          break;
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recoveryState = ref.watch(recoveryProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Forgot password'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/auth'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                Text(
                  'Forgot your password?',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Enter your email address, then choose how you would like '
                  'to verify your identity.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _identifierController,
                  decoration: const InputDecoration(
                    labelText: 'Email address',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: _validateIdentifier,
                ),
                const SizedBox(height: 24),
                Text(
                  'Choose a recovery method',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                _MethodCard(
                  icon: Icons.login_outlined,
                  title: 'Recover using Passkey',
                  subtitle:
                      'Verify with the passkey registered to this account.',
                  available: PasskeyService.isSupportedPlatform,
                  onPressed: _submitting ? null : () => _start('passkey'),
                ),
                const SizedBox(height: 14),
                _MethodCard(
                  icon: Icons.devices_outlined,
                  title: 'Approve from Trusted Device',
                  subtitle:
                      'Approve the recovery request from another trusted device.',
                  available: true,
                  onPressed: _submitting
                      ? null
                      : () => _start('trusted_device'),
                ),
                const SizedBox(height: 14),
                _MethodCard(
                  icon: Icons.fingerprint,
                  title: 'Biometric Device Recovery',
                  subtitle:
                      'Verify with biometrics on your registered trusted device.',
                  available: true,
                  onPressed: _submitting
                      ? null
                      : () => _start('biometric_device'),
                ),
                const SizedBox(height: 14),
                _MethodCard(
                  icon: Icons.security,
                  title: 'Hardware Security Key',
                  subtitle:
                      'Use a FIDO2-compatible security key (USB, NFC, USB-C).',
                  available: AuthRepository.isPasskeySupported(),
                  onPressed: _submitting
                      ? null
                      : () => _start('hardware_key'),
                ),
                const SizedBox(height: 14),
                _MethodCard(
                  icon: Icons.phone_android,
                  title: 'Verify using Authenticator App',
                  subtitle:
                      'Enter the 6-digit code from your authenticator app.',
                  available: true,
                  onPressed: _submitting ? null : () => _start('totp'),
                ),
                if (recoveryState.error != null) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorRed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      recoveryState.error!,
                      style: const TextStyle(color: AppColors.errorRed),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                TextButton(
                  onPressed: _submitting ? null : () => context.go('/auth'),
                  child: const Text('Back to sign in'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool available;
  final VoidCallback? onPressed;

  const _MethodCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.available,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = available && onPressed != null;
    return WeekendGlassCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: (enabled ? scheme.primary : scheme.surfaceContainerHigh)
                  .withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              color: enabled ? scheme.primary : scheme.onSurfaceVariant,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: enabled ? scheme.onSurface : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.3,
                  ),
                ),
                if (!available) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Not available on this device.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
          FilledButton(
            onPressed: enabled ? onPressed : null,
            style: FilledButton.styleFrom(
              backgroundColor: enabled ? scheme.primary : null,
              foregroundColor: enabled ? scheme.onPrimary : null,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(WeekendRadius.xl),
              ),
            ),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }
}
