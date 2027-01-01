import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/weekend_design_system.dart';
import '../../providers/recovery_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../services/biometric_device_service.dart';

/// Biometric device-bound recovery: the user verifies their identity using
/// biometrics (fingerprint, face, or device PIN) on a previously registered
/// trusted device. The device signs a server-generated challenge using the
/// Android Keystore private key, and the backend verifies the signature.
///
/// This method does NOT require an email address or password - only the
/// user's previously registered device with biometric capabilities.
class BiometricDeviceRecoveryScreen extends ConsumerStatefulWidget {
  const BiometricDeviceRecoveryScreen({super.key});

  @override
  ConsumerState<BiometricDeviceRecoveryScreen> createState() =>
      _BiometricDeviceRecoveryScreenState;
}

class _BiometricDeviceRecoveryScreenState
    extends ConsumerState<BiometricDeviceRecoveryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _challengeIdController = TextEditingController();
  final _signatureController = TextEditingController();
  bool _verifying = false;
  String? _error;
  BiometricDeviceAuthResult? _authResult;
  String? _registeredPublicKey;
  String? _keyId;
  String? _keyAlgorithm;

  @override
  void dispose() {
    _challengeIdController.dispose();
    _signatureController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final recovery = ref.watch(recoveryProvider);
    if (recovery.challengeId != null && recovery.challengeId!.isNotEmpty) {
      _challengeIdController.text = recovery.challengeId!;
    }
  }

  /// Start biometric authentication on the registered device.
  Future<void> _startBiometricRecovery() async {
    if (_verifying) return;
    setState(() => _verifying = true);
    try {
      final result = await BiometricDeviceService().startRecovery(
        userIdentifier: '',
      );

      if (!mounted) return;
      setState(() {
        _verifying = false;
        _authResult = result;
      });

      if (result.errorMessage != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.errorMessage!),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _error = 'Biometric authentication error: ${e.toString()}';
      });
    }
  }

  /// Verify the biometric device signature.
  Future<void> _verifySignature() async {
    if (_verifying) return;
    setState(() => _verifying = true);
    try {
      final signature = _signatureController.text.trim;

      if (signature.isEmpty) {
        setState(() {
          _verifying = false;
          _error = 'Signature is required.';
        });
        return;
      }

      // Get the challenge ID
      final challengeId = _challengeIdController.text.trim;
      if (challengeId.isEmpty) {
        setState(() {
          _verifying = false;
          _error = 'Challenge ID is required.';
        });
        return;
      }

      // Verify the signature using the backend
      final result = await BiometricDeviceService().verifySignature(
        signatureB64: signature,
        timestamp: DateTime.now().millisecondsSinceEpoch.toString(),
        challengeId: challengeId,
        registeredPublicKeyB64: _registeredPublicKey ?? '',
      );

      if (!mounted) return;
      setState(() => _verifying = false);

      if (result.isValid) {
        // Signature verified successfully
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Biometric device verification successful!'),
            backgroundColor: Colors.green,
          ),
        );
        context.go('/recover/new-password');
      } else {
        setState(() {
          _error = result.errorMessage ?? 'Signature verification failed.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _error = 'Verification error: ${e.toString()}';
      });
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
        title: const Text('Biometric Device Recovery'),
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

                // Challenge info
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Recovery challenge',
                        style: AppTextStyles.labelSmall(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        _challengeIdController.text.isNotEmpty
                            ? _challengeIdController.text
                            : 'Starting biometric device recovery…',
                        style: AppTextStyles.bodySmall(
                          fontFamily: 'monospace',
                          letterSpacing: 0.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Copy challenge ID'),
                        onPressed: () async {
                          if (_challengeIdController.text.isNotEmpty) {
                            await Clipboard.setData(
                              ClipboardData(text: _challengeIdController.text),
                            );
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Challenge ID copied.'),
                                  backgroundColor: AppColors.successGreen,
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Biometric authentication section
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Verify with biometrics',
                          style: AppTextStyles.titleMedium(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Authenticate using fingerprint, face, or device PIN to '
                          'sign the recovery challenge with your registered device\'s '
                          'private key. The key never leaves the Android Keystore.',
                          style: AppTextStyles.bodyMedium(
                            color: scheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        WeekendGlassButton(
                          label: _verifying ? 'Authenticating…' : 'Start Biometric Authentication',
                          icon: Icons.fingerprint,
                          loading: _verifying,
                          onPressed: _verifying ? null : _startBiometricRecovery,
                        ),
                        if (_authResult != null) ...[
                          const SizedBox(height: 12),
                          if (_authResult!.success) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.successGreen
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(AppRadii.md),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.check_circle,
                                      color: AppColors.successGreen, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Biometric authentication successful. '
                                      'Please enter the signature below.',
                                      style: AppTextStyles.bodyMedium(
                                        color: AppColors.successGreen,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          ] else if (_authResult!.errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.errorRed
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(AppRadii.md),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error,
                                      color: AppColors.errorRed, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _authResult!.errorMessage!,
                                      style: AppTextStyles.bodyMedium(
                                        color: AppColors.errorRed,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ] else ...[
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),

                // Signature input section - shown after successful biometric auth
                if (_authResult?.success == true) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Enter the signature',
                            style: AppTextStyles.titleMedium(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'This signature was produced by your device\'s '
                            'Android Keystore private key signing the challenge '
                            '"${_challengeIdController.text}:${DateTime.now().millisecondsSinceEpoch}". '
                            'The backend will verify this signature against the '
                            'registered public key.',
                            style: AppTextStyles.bodyMedium(
                              color: scheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _signatureController,
                            decoration: const InputDecoration(
                              labelText: 'Signature (base64url)',
                              hintText:
                                  'Paste the signature from the biometric auth result',
                              prefixIcon: Icon(Icons.code),
                            ),
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.done,
                            maxLines: 3,
                            validator: _verifySignature != null
                                ? null
                                : (value) =>
                                    value!.isEmpty
                                        ? 'Signature is required'
                                        : null,
                          ),
                          const SizedBox(height: 24),
                          WeekendGlassButton(
                            label: _verifying
                                ? 'Verifying signature…'
                                : 'Verify Signature',
                            icon: Icons.check,
                            loading: _verifying,
                            onPressed: _verifying
                                ? null
                                : _verifySignature,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ] else ...[
                  const SizedBox(height: 24),
                  const Text(
                    'Start biometric authentication first to continue.',
                    style: TextStyle(
                      color: AppColors.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],

                const SizedBox(height: 16),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorRed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AppColors.errorRed),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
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