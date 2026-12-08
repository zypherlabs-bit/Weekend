import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';

/// Swipe action bar with Pass, Like, Super Like buttons and accessible alternatives.
class SwipeActionBar extends StatelessWidget {
  final VoidCallback? onPass;
  final VoidCallback? onLike;
  final VoidCallback? onSuperLike;
  final VoidCallback? onUndo;
  final bool showUndo;
  final bool loading;

  const SwipeActionBar({
    super.key,
    this.onPass,
    this.onLike,
    this.onSuperLike,
    this.onUndo,
    this.showUndo = false,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (showUndo && onUndo != null) {
      return _UndoBar(onUndo: onUndo!);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _ActionButton(
            icon: Icons.close_rounded,
            color: AppColors.errorRed,
            size: 60,
            onPressed: loading ? null : onPass,
            semanticsLabel: 'Pass',
          ),
          const SizedBox(width: 20),
          _ActionButton(
            icon: Icons.star_rounded,
            color: scheme.primary,
            size: 52,
            onPressed: loading ? null : onSuperLike,
            semanticsLabel: 'Super Like',
          ),
          const SizedBox(width: 20),
          _ActionButton(
            icon: Icons.favorite_rounded,
            color: AppColors.sunsetCoral,
            size: 72,
            onPressed: loading ? null : onLike,
            semanticsLabel: 'Like',
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final VoidCallback? onPressed;
  final String semanticsLabel;

  const _ActionButton({
    required this.icon,
    required this.color,
    required this.size,
    this.onPressed,
    required this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      enabled: onPressed != null,
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          shape: const CircleBorder(),
          elevation: 5,
          child: InkWell(
            borderRadius: BorderRadius.circular(size / 2),
            onTap: onPressed,
            child: Center(
              child: Icon(icon, color: color, size: size * 0.48),
            ),
          ),
        ),
      ),
    );
  }
}

class _UndoBar extends StatelessWidget {
  final VoidCallback onUndo;

  const _UndoBar({required this.onUndo});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Removed from deck',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          TextButton.icon(
            onPressed: onUndo,
            icon: const Icon(Icons.undo_rounded, size: 18),
            label: const Text('Undo'),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}