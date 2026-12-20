import 'package:flutter/material.dart';
import 'dart:ui' show ImageFilter;

import '../../../core/theme/app_spacing.dart';

/// A modal bottom sheet with glass morphism, drag handling, and keyboard compatibility.
class WeekendBottomSheet extends StatelessWidget {
  final Widget child;
  final String? title;
  final EdgeInsetsGeometry padding;
  final double initialChildSize;
  final double minChildSize;
  final double maxChildSize;
  final bool expand;
  final bool isDismissible;
  final Color? barrierColor;
  final bool showDragHandle;
  final List<Widget>? actions;

  const WeekendBottomSheet({
    super.key,
    required this.child,
    this.title,
    this.padding = const EdgeInsets.all(WeekendSpacing.lg),
    this.initialChildSize = 0.6,
    this.minChildSize = 0.3,
    this.maxChildSize = 0.9,
    this.expand = false,
    this.isDismissible = true,
    this.barrierColor,
    this.showDragHandle = true,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    final sheet = _BottomSheetContent(
      title: title,
      padding: padding,
      actions: actions,
      showDragHandle: showDragHandle,
      child: child,
    );

    if (reduceMotion) {
      return SafeArea(top: false, child: sheet);
    }

    return SafeArea(
      top: false,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: sheet,
        ),
      ),
    );
  }

  /// Shows the bottom sheet as a modal.
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    String? title,
    EdgeInsetsGeometry padding = const EdgeInsets.all(WeekendSpacing.lg),
    double initialChildSize = 0.6,
    double minChildSize = 0.3,
    double maxChildSize = 0.9,
    bool expand = false,
    bool isDismissible = true,
    Color? barrierColor,
    bool showDragHandle = true,
    List<Widget>? actions,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: isDismissible,
      barrierColor: barrierColor,
      enableDrag: isDismissible,
      builder: (context) => WeekendBottomSheet(
        title: title,
        padding: padding,
        initialChildSize: initialChildSize,
        minChildSize: minChildSize,
        maxChildSize: maxChildSize,
        expand: expand,
        isDismissible: isDismissible,
        barrierColor: barrierColor,
        showDragHandle: showDragHandle,
        actions: actions,
        child: builder(context),
      ),
    );
  }
}

class _BottomSheetContent extends StatelessWidget {
  final String? title;
  final EdgeInsetsGeometry padding;
  final Widget child;
  final List<Widget>? actions;
  final bool showDragHandle;

  const _BottomSheetContent({
    this.title,
    required this.padding,
    required this.child,
    this.actions,
    this.showDragHandle = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: scheme.surface.withValues(alpha: 0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              if (showDragHandle)
                Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  decoration: BoxDecoration(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              if (title != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    WeekendSpacing.lg,
                    0,
                    WeekendSpacing.lg,
                    WeekendSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title!,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (actions != null) ...actions!,
                    ],
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: padding,
                  child: child,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A persistent bottom sheet that stays visible.
class WeekendPersistentBottomSheet extends StatelessWidget {
  final Widget child;
  final String? title;
  final EdgeInsetsGeometry padding;
  final double height;
  final bool showDragHandle;

  const WeekendPersistentBottomSheet({
    super.key,
    required this.child,
    this.title,
    this.padding = const EdgeInsets.all(WeekendSpacing.lg),
    this.height = 300,
    this.showDragHandle = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.95),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        children: [
          if (showDragHandle)
            Container(
              width: 42,
              height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              decoration: BoxDecoration(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                WeekendSpacing.lg,
                0,
                WeekendSpacing.lg,
                WeekendSpacing.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title!,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: SingleChildScrollView(padding: padding, child: child),
          ),
        ],
      ),
    );
  }
}
