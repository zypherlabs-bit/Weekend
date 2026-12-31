import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../providers/recovery_provider.dart';
import '../../widgets/weekend_design_system.dart';

/// TOTP recovery: enters a 6-digit authenticator-app code to verify identity
/// during password recovery. The backend validates the code against the
/// recovery challenge and issues a single-use reset token on success.
class TotpRecoveryScreen extends ConsumerStatefulWidget {
  const TotpRecoveryScreen({super.key});

  @override
  ConsumerState<TotpRecoveryScreen> createState() => _TotpRecoveryScreenState();
}

class _TotpRecoveryScreenState extends ConsumerState<TotpRecoveryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  bool _verifying = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  String? _validateCode(String? v) {
    if (v == null || v.isEmpty) return 'Please enter the code';
    final digits = v.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 6) return 'Enter a 6-digit code';
    return null;
  }

  Future<void> _verify() async {
    if (_verifying) return;
    if (!_formKey.currentState!.validate()) return;
    final challengeId = ref.read(recoveryProvider).challengeId;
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
    final code = _codeController.text.trim();
    setState(() => _verifying = true);
    try {
      await ref.read(recoveryProvider.notifier).verifyTotp(code);
      if (!mounted) return;
      final state = ref.read(recoveryProvider);
      if (state.error != null) {
        setState(() => _verifying = false);
        return;
      }
      if (state.resetToken != null) {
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

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Verify using Authenticator App'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/forgot-password'),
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
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(
                    Icons.phone_android,
                    size: 36,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Enter your authenticator code',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Open your authenticator app and enter the 6-digit code '
                  'for Weekend. The code changes every 30 seconds.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _codeController,
                  decoration: const InputDecoration(
                    labelText: '6-digit code',
                    hintText: '123 456',
                    prefixIcon: Icon(Icons.phone_android),
                  ),
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: _validateCode,
                ),
                const SizedBox(height: 20),
                WeekendGlassButton(
                  label: _verifying ? 'Verifying…' : 'Verify code',
                  icon: Icons.check,
                  loading: _verifying,
                  onPressed: _verifying ? null : _verify,
                ),
                const SizedBox(height: 16),
                if (ref.watch(recoveryProvider).error != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorRed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      ref.watch(recoveryProvider).error!,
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
        ),
      ),
    );
  }
}
