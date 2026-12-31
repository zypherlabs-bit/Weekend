import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../widgets/weekend_design_system.dart';

/// Stage of the authenticator enrolment flow.
enum _AuthStage { disabled, enrolling, enrolled }

/// Settings screen for the password-recovery authenticator app (TOTP).
///
/// This factor is for ACCOUNT RECOVERY if you forget your password; it is
/// separate from Supabase's native login MFA (Security & 2FA). Enrolment
/// shows the provisioning URI and QR code exactly once; the user scans it
/// with Google Authenticator (or any standard TOTP app), then enters the
/// first OTP to enable the factor. Replacing or disabling requires a valid
/// current code, enforced and rate-limited by the backend.
class AuthenticatorSettingsScreen extends ConsumerStatefulWidget {
  const AuthenticatorSettingsScreen({super.key});

  @override
  ConsumerState<AuthenticatorSettingsScreen> createState() =>
      _AuthenticatorSettingsScreenState();
}

class _AuthenticatorSettingsScreenState
    extends ConsumerState<AuthenticatorSettingsScreen> {
  _AuthStage _stage = _AuthStage.disabled;
  bool _loading = false;
  String? _error;
  AuthenticatorEnrollment? _enrollment;
  String? _enrolledFactorId;

  final _codeController = TextEditingController();
  final _nameController = TextEditingController(text: 'Authenticator app');

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
    });
    try {
      // The recovery authenticator is the custom factor (Edge Function),
      // not Supabase's native login MFA.
      final factors = await ref
          .read(authRepositoryProvider)
          .listAuthenticatorFactors();
      final active = factors.where((f) => f.isActive).toList();
      if (!mounted) return;
      setState(() {
        _stage = active.isNotEmpty ? _AuthStage.enrolled : _AuthStage.disabled;
        _enrolledFactorId = active.isNotEmpty ? active.first.id : null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load authenticator settings.';
      });
    }
  }

  Future<void> _enroll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final enrollment = await ref
          .read(authRepositoryProvider)
          .enrollAuthenticator(name: _nameController.text.trim());
      if (!mounted) return;
      if (enrollment == null) {
        setState(() {
          _loading = false;
          _error = 'Enrolment could not be started. Please try again.';
        });
        return;
      }
      setState(() {
        _enrollment = enrollment;
        _stage = _AuthStage.enrolling;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Enrolment could not be started. Please try again.';
      });
    }
  }

  Future<void> _verifyEnrollment() async {
    final enrollment = _enrollment;
    if (enrollment == null) return;
    final code = _codeController.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Please enter a 6-digit code.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ok = await ref
          .read(authRepositoryProvider)
          .verifyAuthenticator(factorId: enrollment.factorId, code: code);
      if (!mounted) return;
      if (ok) {
        setState(() {
          _stage = _AuthStage.enrolled;
          _enrolledFactorId = enrollment.factorId;
          _loading = false;
          _enrollment = null;
          _codeController.clear();
        });
      } else {
        setState(() {
          _loading = false;
          _error = 'Invalid code. Please try again.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Verification failed. Please try again.';
      });
    }
  }

  Future<void> _disable() async {
    final factorId = _enrolledFactorId;
    if (factorId == null) return;
    final code = _codeController.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Please enter your current 6-digit code.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ok = await ref
          .read(authRepositoryProvider)
          .disableAuthenticator(factorId: factorId, code: code);
      if (!mounted) return;
      if (ok) {
        _codeController.clear();
        await _load();
      } else {
        setState(() {
          _loading = false;
          _error = 'Invalid code. The recovery authenticator is still enabled.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not disable the authenticator app. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Authenticator app'),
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
                child: Icon(
                  Icons.phone_android,
                  size: 36,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Authenticator app',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Add a Google Authenticator-compatible factor for password '
                'recovery. If you forget your password, you can prove your '
                'identity with a code from your authenticator app.',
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
              else if (_stage == _AuthStage.disabled) ...[
                WeekendGlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.security, color: scheme.onSurfaceVariant),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Recovery authenticator off',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Only your password protects this account.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Device name',
                          hintText: 'My phone',
                        ),
                      ),
                      const SizedBox(height: 16),
                      WeekendGlassButton(
                        label: 'Set up authenticator app',
                        icon: Icons.add,
                        loading: _loading,
                        onPressed: _loading ? null : _enroll,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ] else if (_stage == _AuthStage.enrolling &&
                  _enrollment != null) ...[
                WeekendGlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        'Scan this with your authenticator app',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      QrImageView(
                        data: _enrollment!.totpUri,
                        version: QrVersions.auto,
                        size: 200,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _enrollment!.secret,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          letterSpacing: 2,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Enter the 6-digit code from your app to finish setup.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _codeController,
                        decoration: const InputDecoration(
                          labelText: '6-digit code',
                          hintText: '123 456',
                        ),
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                      const SizedBox(height: 16),
                      WeekendGlassButton(
                        label: _loading
                            ? 'Verifying…'
                            : 'Enable recovery authenticator',
                        icon: Icons.check,
                        loading: _loading,
                        onPressed: _loading ? null : _verifyEnrollment,
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _loading
                            ? null
                            : () {
                                _codeController.clear();
                                setState(() {
                                  _enrollment = null;
                                  _error = null;
                                  _stage = _AuthStage.disabled;
                                });
                              },
                        child: const Text('Cancel'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ] else if (_stage == _AuthStage.enrolled) ...[
                WeekendGlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.check_circle,
                            color: AppColors.successGreen,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Recovery authenticator on',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'If you forget your password, you can recover '
                                  'your account with a code from this app.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _codeController,
                        decoration: const InputDecoration(
                          labelText: 'Current 6-digit code',
                          hintText: '123 456',
                        ),
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                      const SizedBox(height: 16),
                      WeekendGlassButton(
                        label: _loading
                            ? 'Disabling…'
                            : 'Turn off recovery authenticator',
                        icon: Icons.delete_outline,
                        loading: _loading,
                        primary: false,
                        onPressed: _loading ? null : _disable,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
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
            ],
          ),
        ),
      ),
    );
  }
}
