import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../models/models.dart';
import '../atoms/weekend_button.dart' show WeekendButton, WeekendButtonVariant;
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';

/// Match celebration dialog with both profile images and actions.
class MatchCelebration extends StatefulWidget {
  final UserProfile currentUser;
  final UserProfile matchedUser;
  final VoidCallback onStartChat;
  final VoidCallback onDismiss;
  final bool reducedMotion;

  const MatchCelebration({
    super.key,
    required this.currentUser,
    required this.matchedUser,
    required this.onStartChat,
    required this.onDismiss,
    this.reducedMotion = false,
  });

  @override
  State<MatchCelebration> createState() => _MatchCelebrationState();
}

class _MatchCelebrationState extends State<MatchCelebration>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 800),
    );
    _scaleAnimation = Tween<double>(
      begin: 0.5,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.elasticOut));
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
      ),
    );

    if (!widget.reducedMotion) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: Colors.transparent,
      child: Center(
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: WeekendRadius.xlRadius,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 40,
                    offset: const Offset(0, 20),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // "It's a Match!" text
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [
                        AppColors.sunsetCoral,
                        AppColors.goldenPeach,
                        AppColors.violet,
                      ],
                    ).createShader(bounds),
                    child: Text(
                      "It's a Match!",
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -1,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You liked each other!',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Both avatars
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _MatchAvatar(
                        user: widget.currentUser,
                        size: 80,
                        label: 'You',
                      ),
                      const SizedBox(width: 16),
                      // Animated connector
                      _buildConnector(context),
                      const SizedBox(width: 16),
                      _MatchAvatar(
                        user: widget.matchedUser,
                        size: 80,
                        label: widget.matchedUser.name,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Actions
                  Column(
                    children: [
                      WeekendButton(
                        label: 'Start Chatting',
                        onPressed: widget.onStartChat,
                        variant: WeekendButtonVariant.primary,
                        icon: Icons.chat_bubble_rounded,
                      ),
                      const SizedBox(height: 12),
                      WeekendButton(
                        label: 'Keep Discovering',
                        onPressed: widget.onDismiss,
                        variant: WeekendButtonVariant.secondary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConnector(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 40,
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 2,
              height: 40,
              color: scheme.primary.withValues(alpha: 0.3),
            ),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.5),
                  width: 2,
                ),
              ),
              child: Center(
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [AppColors.sunsetCoral, AppColors.violetDeep],
                    ),
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchAvatar extends StatelessWidget {
  final UserProfile user;
  final double size;
  final String label;

  const _MatchAvatar({
    required this.user,
    required this.size,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasPhoto = user.photos.isNotEmpty;

    return Column(
      children: [
        Stack(
          children: [
            CircleAvatar(
              radius: size / 2,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              backgroundImage: hasPhoto
                  ? CachedNetworkImageProvider(user.photos.first)
                  : null,
              child: !hasPhoto
                  ? Icon(
                      Icons.person_rounded,
                      size: size * 0.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    )
                  : null,
            ),
            if (user.isPhotoVerified)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: size * 0.3,
                  height: size * 0.3,
                  decoration: BoxDecoration(
                    color: AppColors.onlineGreen,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.scaffoldBackgroundColor,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.verified_rounded,
                    size: size * 0.16,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

/// Shows the match celebration as a dialog.
Future<void> showMatchCelebration({
  required BuildContext context,
  required UserProfile currentUser,
  required UserProfile matchedUser,
  required VoidCallback onStartChat,
  required VoidCallback onDismiss,
}) {
  final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: 0.7),
    builder: (context) => MatchCelebration(
      currentUser: currentUser,
      matchedUser: matchedUser,
      onStartChat: () {
        Navigator.of(context).pop();
        onStartChat();
      },
      onDismiss: () {
        Navigator.of(context).pop();
        onDismiss();
      },
      reducedMotion: reduceMotion,
    ),
  );
}
