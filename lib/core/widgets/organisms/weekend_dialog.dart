import 'package:flutter/material.dart';
import 'dart:ui' show ImageFilter;

import '../../../core/theme/app_colors.dart';

/// Glass dialog shell for confirmations, destructive actions, errors, and success states.
class WeekendDialog extends StatelessWidget {
  final String title;
  final Widget content;
  final List<Widget> actions;
  final IconData? icon;
  final bool destructive;
  final bool loading;
  final VoidCallback? onDismiss;

  const WeekendDialog({
    super.key,
    required this.title,
    required this.content,
    this.actions = const [],
    this.icon,
    this.destructive = false,
    this.loading = false,
    this.onDismiss,
  });

  /// Creates a confirmation dialog.
  static WeekendDialog confirmation({
    required String title,
    required Widget content,
    required VoidCallback onConfirm,
    VoidCallback? onCancel,
    String confirmText = 'Confirm',
    String cancelText = 'Cancel',
    IconData? icon,
    bool destructive = false,
  }) {
    return WeekendDialog(
      title: title,
      content: content,
      icon: icon,
      destructive: destructive,
      actions: [
        Builder(
          builder: (context) => TextButton(
            onPressed: () {
              if (onCancel != null) {
                onCancel();
              } else {
                Navigator.of(context).maybePop();
              }
            },
            child: Text(cancelText),
          ),
        ),
        FilledButton(onPressed: onConfirm, child: Text(confirmText)),
      ],
    );
  }

  /// Creates a destructive confirmation dialog.
  static WeekendDialog destructiveConfirmation({
    required String title,
    required Widget content,
    required VoidCallback onConfirm,
    VoidCallback? onCancel,
    String confirmText = 'Delete',
    String cancelText = 'Cancel',
  }) {
    return WeekendDialog(
      title: title,
      content: content,
      icon: Icons.delete_forever_rounded,
      destructive: true,
      actions: [
        Builder(
          builder: (context) => TextButton(
            onPressed: () {
              if (onCancel != null) {
                onCancel();
              } else {
                Navigator.of(context).maybePop();
              }
            },
            child: Text(cancelText),
          ),
        ),
        FilledButton(
          onPressed: onConfirm,
          style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
          child: Text(confirmText),
        ),
      ],
    );
  }

  /// Creates an error dialog.
  static WeekendDialog error({
    required String title,
    required String message,
    VoidCallback? onRetry,
    String retryText = 'Retry',
    String dismissText = 'Dismiss',
  }) {
    return WeekendDialog(
      title: title,
      content: Text(message),
      icon: Icons.error_outline_rounded,
      destructive: true,
      actions: [
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: Text(dismissText),
          ),
        ),
        if (onRetry != null)
          FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
            child: Text(retryText),
          ),
      ],
    );
  }

  /// Creates a success dialog.
  static WeekendDialog success({
    required String title,
    required String message,
    VoidCallback? onContinue,
    String continueText = 'Continue',
  }) {
    return WeekendDialog(
      title: title,
      content: Text(message),
      icon: Icons.check_circle_rounded,
      actions: [
        Builder(
          builder: (context) => FilledButton(
            onPressed: () {
              if (onContinue != null) {
                onContinue();
              } else {
                Navigator.of(context).maybePop();
              }
            },
            child: Text(continueText),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: _DialogContent(
          title: title,
          content: content,
          actions: actions,
          icon: icon,
          destructive: destructive,
          loading: loading,
          onDismiss: onDismiss,
        ),
      ),
    );
  }
}

class _DialogContent extends StatelessWidget {
  final String title;
  final Widget content;
  final List<Widget> actions;
  final IconData? icon;
  final bool destructive;
  final bool loading;
  final VoidCallback? onDismiss;

  const _DialogContent({
    required this.title,
    required this.content,
    required this.actions,
    this.icon,
    this.destructive = false,
    this.loading = false,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            (isDark ? theme.colorScheme.surface : theme.colorScheme.surface)
                .withValues(alpha: (isDark ? 0.21 : 0.67).clamp(0.0, 1.0)),
            (isDark ? theme.colorScheme.surface : theme.colorScheme.surface)
                .withValues(alpha: isDark ? 0.16 : 0.62),
          ],
        ),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.06),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.15),
            blurRadius: 30,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              (destructive
                                      ? theme.colorScheme.error
                                      : theme.colorScheme.primary)
                                  .withValues(alpha: 0.14),
                        ),
                        child: Icon(
                          icon,
                          size: 20,
                          color: destructive
                              ? theme.colorScheme.error
                              : theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: destructive
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (onDismiss != null)
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: onDismiss,
                        tooltip: 'Dismiss',
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: DefaultTextStyle.merge(
                      style: theme.textTheme.bodyMedium!.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      child: content,
                    ),
                  ),
                ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (int i = 0; i < actions.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        actions[i],
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a glass dialog.
Future<T?> showWeekendDialog<T>({
  required BuildContext context,
  required String title,
  required Widget content,
  List<Widget> actions = const [],
  IconData? icon,
  bool destructive = false,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black.withValues(alpha: 0.48),
    builder: (context) => WeekendDialog(
      title: title,
      content: content,
      actions: actions,
      icon: icon,
      destructive: destructive,
    ),
  );
}

/// Shows a confirmation dialog.
Future<bool?> showConfirmationDialog({
  required BuildContext context,
  required String title,
  required String message,
  String confirmText = 'Confirm',
  String cancelText = 'Cancel',
  bool destructive = false,
}) {
  return showDialog<bool>(
    context: context,
    builder: (context) => WeekendDialog.confirmation(
      title: title,
      content: Text(message),
      onConfirm: () => Navigator.pop(context, true),
      onCancel: () => Navigator.pop(context, false),
      confirmText: confirmText,
      cancelText: cancelText,
      destructive: destructive,
    ),
  );
}

/// Shows an error dialog.
Future<void> showErrorDialog({
  required BuildContext context,
  required String title,
  required String message,
  VoidCallback? onRetry,
  String retryText = 'Retry',
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => WeekendDialog.error(
      title: title,
      message: message,
      onRetry: onRetry,
      retryText: retryText,
    ),
  );
}
