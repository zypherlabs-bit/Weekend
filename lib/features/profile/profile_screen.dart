import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/supabase_config.dart';
import '../../providers/weekend_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/image_optimizer.dart';
import '../../repositories/profile_repository.dart';
import '../../core/widgets/atoms/weekend_avatar.dart';
import '../../core/widgets/atoms/weekend_badge.dart';
import '../../core/widgets/atoms/weekend_button.dart';
import '../../core/widgets/atoms/weekend_tag.dart';
import '../../core/widgets/molecules/weekend_section.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../widgets/weekend_design_system.dart';

import '../settings/settings_dialog.dart';
import 'opening_moves_dialog.dart';
import 'verification_dialog.dart';
import 'visibility_dialog.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isUploadingPhoto = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(weekendProvider);
    final user = state.currentUser;
    final heroTag =
        'profileAvatar_${user.primaryPhotoId.isNotEmpty ? user.primaryPhotoId : user.id}';
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(WeekendSpacing.lg),
          child: Column(
            children: [
              const SizedBox(height: WeekendSpacing.md),
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  if (user.photos.isNotEmpty)
                    Semantics(
                      button: true,
                      label: 'View profile photo',
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: () => context.push('/profile/viewer'),
                        child: Hero(
                          tag: heroTag,
                          child: WeekendAvatar(
                            imageUrl: user.photos.first,
                            name: user.name,
                            radius: 60,
                            showVerificationBadge: user.isPhotoVerified,
                          ),
                        ),
                      ),
                    )
                  else
                    WeekendAvatar(name: user.name, radius: 60),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: WeekendGlassIconButton(
                      icon: Icons.camera_alt_rounded,
                      semanticLabel: 'Add photo',
                      onPressed: _isUploadingPhoto ? null : _pickAndUploadPhoto,
                      tinted: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: WeekendSpacing.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      user.age > 0 ? '${user.name}, ${user.age}' : user.name,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  if (user.isPhotoVerified) ...[
                    const SizedBox(width: WeekendSpacing.sm),
                    WeekendBadge.verified(),
                  ],
                ],
              ),
              if (user.city.trim().isNotEmpty) ...[
                const SizedBox(height: WeekendSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: WeekendSpacing.xs),
                    Text(
                      user.city,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
              if (user.relationshipIntent.trim().isNotEmpty) ...[
                const SizedBox(height: WeekendSpacing.md),
                WeekendTag(label: user.relationshipIntent, highlighted: true),
              ],
              const SizedBox(height: WeekendSpacing.xl),
              WeekendStatCard(
                icon: Icons.verified_user_rounded,
                label: 'Trust Score',
                value: '${user.trustScore}%',
                color: AppColors.onlineGreen,
              ),
              const SizedBox(height: WeekendSpacing.md),
              WeekendStatCard(
                icon: Icons.people_rounded,
                label: 'Crossed Paths',
                value: '${user.crossedPathsCount}',
                color: scheme.primary,
              ),
              const SizedBox(height: WeekendSpacing.xl),
              WeekendSection(
                title: 'Profile Tools',
                child: Column(
                  children: [
                    _buildToolTile(
                      icon: Icons.visibility_rounded,
                      color: theme.colorScheme.tertiary,
                      title: 'Spotlight & Photo Insights',
                      subtitle:
                          'Boost your profile and see how your photos perform',
                      onTap: () => showDialog(
                        context: context,
                        builder: (dialogContext) => const VisibilityDialog(),
                      ),
                    ),
                    _buildToolTile(
                      icon: Icons.verified_rounded,
                      color: AppColors.onlineGreen,
                      title: 'Photo Verification',
                      subtitle: 'Verify your profile with a live selfie',
                      onTap: () => showDialog(
                        context: context,
                        builder: (dialogContext) => const VerificationDialog(),
                      ),
                    ),
                    _buildToolTile(
                      icon: Icons.waving_hand_rounded,
                      color: theme.colorScheme.tertiary,
                      title: 'Opening Moves',
                      subtitle: 'Lines the server may use when you match',
                      onTap: () => showDialog(
                        context: context,
                        builder: (dialogContext) => const OpeningMovesDialog(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: WeekendSpacing.xl),
              WeekendSection(
                title: 'About',
                child: Text(
                  user.bio.isNotEmpty ? user.bio : 'No bio yet',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: WeekendSpacing.lg),
              WeekendSection(
                title: 'Interests',
                child: WeekendTagGroup(
                  tags: user.interests
                      .map((i) => WeekendTagData(label: i))
                      .toList(),
                  highlightedLabels: user.commonInterests.toSet(),
                ),
              ),
              const SizedBox(height: WeekendSpacing.lg),
              WeekendSection(
                title: 'Referral Code',
                child: WeekendGlassCard(
                  padding: EdgeInsets.all(WeekendSpacing.lg),
                  radius: WeekendRadius.md,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          user.referralCode,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      WeekendButton(
                        label: 'Copy',
                        icon: Icons.copy_rounded,
                        expanded: false,
                        variant: WeekendButtonVariant.outlined,
                        onPressed: () async {
                          final code = user.referralCode;
                          if (code.isEmpty) return;
                          await Clipboard.setData(ClipboardData(text: code));
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Referral code copied: $code'),
                              backgroundColor: AppColors.successGreen,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: WeekendSpacing.xl),
              Row(
                children: [
                  Expanded(
                    child: WeekendButton(
                      label: 'Edit Profile',
                      icon: Icons.edit_rounded,
                      onPressed: () => context.push('/edit-profile'),
                    ),
                  ),
                  const SizedBox(width: WeekendSpacing.md),
                  Expanded(
                    child: WeekendButton(
                      label: 'Settings',
                      icon: Icons.settings_rounded,
                      variant: WeekendButtonVariant.outlined,
                      onPressed: () => showDialog(
                        context: context,
                        builder: (context) => const SettingsDialog(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: WeekendSpacing.lg),
              WeekendButton(
                label: 'Sign Out',
                icon: Icons.logout_rounded,
                variant: WeekendButtonVariant.destructive,
                onPressed: () async {
                  await ref.read(authStateProvider.notifier).signOut();
                  if (!context.mounted) return;
                  context.go('/auth');
                },
              ),
              const SizedBox(height: WeekendSpacing.md),
              WeekendButton(
                label: 'My Weekend QR',
                icon: Icons.qr_code_rounded,
                variant: WeekendButtonVariant.outlined,
                onPressed: () => context.push('/qr-invite'),
              ),
              const SizedBox(height: WeekendSpacing.md),
              WeekendButton(
                label: 'Scan Weekend QR',
                icon: Icons.qr_code_scanner_rounded,
                variant: WeekendButtonVariant.outlined,
                onPressed: () => context.push('/qr-scanner'),
              ),
              const SizedBox(height: WeekendSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(icon, color: color),
      title: Text(title),
      subtitle: Text(subtitle),
      onTap: onTap,
    );
  }

  Future<void> _pickAndUploadPhoto() async {
    if (_isUploadingPhoto) return;
    final authId = SupabaseConfig.client?.auth.currentUser?.id;
    if (authId == null || authId.isEmpty || authId == 'unauthenticated') {
      _showMessage(
        'You are not signed in, so the photo was not uploaded.',
        isError: true,
      );
      return;
    }

    final file = await ImageOptimizer.pickAndOptimizeImage();
    if (file == null) {
      if (mounted && ImageOptimizer.lastError != null) {
        _showMessage(ImageOptimizer.lastError!, isError: true);
      }
      return;
    }

    setState(() => _isUploadingPhoto = true);
    try {
      final bytes = await file.readAsBytes();
      final repo = ProfileRepository();
      await repo.uploadProfilePhoto(authId, bytes, true);
      await ref.read(weekendProvider.notifier).refreshProfile();
      if (mounted) {
        _showMessage('Photo uploaded!', isError: false);
      }
    } catch (e) {
      if (mounted) {
        _showMessage(
          'Failed to upload photo. ${_readableError(e)}',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
      }
    }
  }

  String _readableError(Object e) {
    final text = e.toString();
    if (e is StateError) return e.message;
    if (text.contains('413') || text.contains('Payload too large')) {
      return 'That image is too large. Please choose a smaller photo.';
    }
    if (text.contains('mime') || text.contains('mimeType')) {
      return 'That file type is not accepted. Please choose a JPG, PNG or WebP.';
    }
    if (text.contains('42501') || text.contains('row-level security')) {
      return 'The server rejected this upload for your account.';
    }
    return text.replaceAll('Exception: ', '').replaceFirst('Bad state: ', '');
  }

  void _showMessage(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Theme.of(context).colorScheme.error
            : AppColors.successGreen,
        duration: Duration(seconds: isError ? 5 : 3),
      ),
    );
  }
}
