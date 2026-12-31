import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/recovery_provider.dart';
import '../../widgets/weekend_design_system.dart';

/// How many of the four character classes (lowercase, uppercase, digit,
/// symbol) [v] contains. Mirrors the server-side password policy.
int passwordClassCount(String v) {
  var n = 0;
  if (RegExp(r'[a-z]').hasMatch(v)) n++;
  if (RegExp(r'[A-Z]').hasMatch(v)) n++;
  if (RegExp(r'[0-9]').hasMatch(v)) n++;
  if (RegExp(r'[^a-zA-Z0-9]').hasMatch(v)) n++;
  return n;
}

/// 0 (weak) .. 4 (strong) for the strength meter.
int passwordStrengthOf(String v) {
  const common = {
    'password',
    '123456',
    '123456789',
    '12345678',
    '12345',
    '1234567',
    'qwerty',
    'abc123',
    'password1',
    'monkey',
    'dragon',
    'master',
    'welcome',
    'login',
    'admin',
    'pass',
    'letmein',
    'football',
    'iloveyou',
  };
  if (v.isEmpty || common.contains(v.toLowerCase())) return 0;
  var score = 0;
  if (v.length >= 10) score++;
  if (v.length >= 16) score++;
  final classes = passwordClassCount(v);
  if (classes >= 3) score++;
  if (classes == 4 && v.length >= 12) score++;
  return score;
}

/// Shared strong password validator matching the server policy in
/// `password-recovery-complete`. Used by both recovery and email-link reset
/// screens so the password policy is consistent everywhere.
String? validateStrongPassword(String? v) {
  const common = {
    'password',
    '123456',
    '123456789',
    '12345678',
    '12345',
    '1234567',
    'qwerty',
    'abc123',
    'password1',
    'monkey',
    'dragon',
    'master',
    'welcome',
    'login',
    'admin',
    'pass',
    'letmein',
    'football',
    'iloveyou',
  };
  if (v == null || v.isEmpty) return 'Please enter a password';
  if (v.length < 10) return 'Password must be at least 10 characters';
  if (v.length > 128) return 'Password is too long';
  if (common.contains(v.toLowerCase())) {
    return 'This password is too easy to guess. Please choose a harder one.';
  }
  if (passwordClassCount(v) < 3) {
    return 'Use at least three of: lowercase, uppercase, digit, symbol';
  }
  return null;
}

/// Sets a new password after a recovery factor has been verified. The reset
/// token is single-use and comes from the backend; the client submits it to
/// the `password-recovery-complete` Edge Function which updates the password
/// through the privileged Admin API and revokes all sessions.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key});

  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends ConsumerState<NewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String? _validatePassword(String? v) => validateStrongPassword(v);

  String? _validateConfirm(String? v) {
    if (v == null || v.isEmpty) return 'Please confirm your password';
    if (v != _passwordController.text) return 'Passwords do not match';
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;
    final resetToken = ref.read(recoveryProvider).resetToken;
    if (resetToken == null || resetToken.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No recovery token. Please start over.'),
          backgroundColor: AppColors.errorRed,
        ),
      );
      if (!mounted) return;
      context.go('/forgot-password');
      return;
    }
    setState(() => _submitting = true);
    try {
      final success = await ref
          .read(recoveryProvider.notifier)
          .completePasswordReset(_passwordController.text);
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Password updated. Your sessions were revoked. Please sign in.',
            ),
          ),
        );
        // The backend revoked this user's sessions when the password
        // changed; sign out locally too so no stale session is reused.
        // Best-effort: the token may already be invalid.
        try {
          await ref.read(authRepositoryProvider).signOut();
        } catch (_) {
          // Already signed out server-side.
        }
        if (!mounted) return;
        ref.read(recoveryProvider.notifier).cancel();
        if (!mounted) return;
        context.go('/auth');
      } else {
        final state = ref.read(recoveryProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(state.error ?? 'The password could not be updated.'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Set a new password'),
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
                    Icons.lock_outline,
                    size: 36,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Set a new password',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Your identity has been verified. Choose a new password — '
                  'all your existing sessions will be signed out.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'New password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: _validatePassword,
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _passwordController,
                  builder: (context, value, _) {
                    final strength = passwordStrengthOf(value.text);
                    const labels = [
                      'Too weak',
                      'Weak',
                      'Fair',
                      'Good',
                      'Strong',
                    ];
                    const colors = [
                      Colors.red,
                      Colors.red,
                      Colors.orange,
                      Colors.amber,
                      Colors.green,
                    ];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            for (var i = 0; i < 4; i++) ...[
                              Expanded(
                                child: Container(
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: i < strength
                                        ? colors[strength]
                                        : theme
                                              .colorScheme
                                              .surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                              if (i < 3) const SizedBox(width: 6),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          value.text.isEmpty
                              ? 'At least 10 characters with three of: lowercase, '
                                    'uppercase, digit, symbol.'
                              : 'Password strength: ${labels[strength]}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _confirmController,
                  obscureText: _obscure,
                  decoration: const InputDecoration(
                    labelText: 'Confirm password',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                  validator: _validateConfirm,
                ),
                const SizedBox(height: 18),
                WeekendGlassButton(
                  label: _submitting ? 'Updating…' : 'Update password',
                  icon: Icons.lock,
                  loading: _submitting,
                  onPressed: _submitting ? null : _submit,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _submitting
                      ? null
                      : () => context.go('/forgot-password'),
                  child: const Text('Back to recovery'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
