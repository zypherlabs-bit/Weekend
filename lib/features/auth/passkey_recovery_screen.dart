import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/supabase_config.dart';
import '../../providers/recovery_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../services/passkey_service.dart';
import '../../widgets/weekend_design_system.dart';
import '../../core/theme/app_colors.dart';

// ignore_for_file: experimental_member_use

/// Passkey recovery: verifies a registered passkey through a secure
/// server-side challenge-response flow, then authorizes a password reset.
///
/// The native Supabase passkey API performs the WebAuthn ceremony; the
/// resulting session is sent to the backend, which confirms the session was
/// minted by a passkey ceremony after the recovery challenge was issued
/// (token `amr` + `iat` claims) before issuing a single-use reset token.
class PasskeyRecoveryScreen extends ConsumerStatefulWidget {
  const PasskeyRecoveryScreen({super.key});

  @override
  ConsumerState<PasskeyRecoveryScreen> createState() =>
      _PasskeyRecoveryScreenState();
}

class _PasskeyRecoveryScreenState extends ConsumerState<PasskeyRecoveryScreen> {
  bool _verifying = false;
  String? _error;
  bool _checkedSupport = false;
  bool _passkeyAvailable = false;

  @override
  void initState() {
    super.initState();
    _checkSupport();
  }

  Future<void> _checkSupport() async {
    final available = await AuthRepository.isPasskeySupported();
    if (!mounted) return;
    setState(() {
      _passkeyAvailable = available;
      _checkedSupport = true;
    });
  }

  Future<void> _recover() async {
    if (_verifying) return;
    final client = SupabaseConfig.client;
    if (client == null) {
      setState(() => _error = 'Weekend is not connected to a backend.');
      return;
    }
    final challengeId = ref.read(recoveryProvider).challengeId;
    if (challengeId == null || challengeId.isEmpty) {
      setState(
        () => _error = 'No active recovery challenge. Please start over.',
      );
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      // Step 1 - server challenge for an unauthenticated passkey ceremony.
      final start = await client.auth.passkey.startAuthentication();

      // Step 2 - the device signs the challenge with user verification.
      final ceremony = await PasskeyService.instance.getCredential(
        start.options,
      );
      if (!ceremony.success || ceremony.credential == null) {
        if (!mounted) return;
        setState(() {
          _verifying = false;
          _error = ceremony.message;
        });
        return;
      }

      // Step 3 - server validates the assertion and issues a real session.
      final response = await client.auth.passkey.verifyAuthentication(
        challengeId: start.challengeId,
        credential: PasskeyService.credentialToJson(ceremony.credential!),
      );
      final session = response.session;
      if (session == null || session.accessToken.isEmpty) {
        if (!mounted) return;
        setState(() {
          _verifying = false;
          _error = 'Passkey sign-in did not establish a session.';
        });
        return;
      }

      // Step 4 - the backend authorizes a password reset from the session.
      if (!mounted) return;
      await ref
          .read(recoveryProvider.notifier)
          .verifyPasskey(session.accessToken);
      if (!mounted) return;
      final recovery = ref.read(recoveryProvider);
      if (recovery.error != null || recovery.resetToken == null) {
        // Never leave a mismatched or failed passkey session signed in.
        try {
          await client.auth.signOut();
        } catch (_) {
          // Best effort cleanup.
        }
        if (!mounted) return;
        setState(() {
          _verifying = false;
          _error =
              recovery.error ??
              'Passkey verification failed. Please try again.';
        });
        return;
      }
      // The reset token stays in memory (RecoveryProvider), never in a URL.
      context.go('/recover/new-password');
    } on PasskeyException catch (e) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _error = 'Passkey verification failed. Please try again.';
      });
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
        title: const Text('Recover using Passkey'),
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
                  Icons.login_outlined,
                  size: 36,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Verify with your passkey',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Use the passkey registered to your account to prove it is you. '
                'Once verified, you can set a new password.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              if (!_checkedSupport)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (!_passkeyAvailable) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.warningAmber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: AppColors.warningAmber,
                        size: 32,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Passkeys are not available on this device.',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Choose a different recovery method, or sign in with '
                        'your password and add a passkey from Settings.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                TextButton(
                  onPressed: () => context.go('/forgot-password'),
                  child: const Text('Choose another method'),
                ),
              ] else ...[
                WeekendGlassButton(
                  label: _verifying ? 'Verifying passkey…' : 'Verify passkey',
                  icon: Icons.login,
                  loading: _verifying,
                  onPressed: _verifying ? null : _recover,
                ),
                const SizedBox(height: 16),
                if (_error != null)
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
                TextButton(
                  onPressed: _verifying
                      ? null
                      : () => context.go('/forgot-password'),
                  child: const Text('Choose another method'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
