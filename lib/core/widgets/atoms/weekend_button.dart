import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_radii.dart';

/// Primary / secondary / outlined / destructive button with loading state.
enum WeekendButtonVariant { primary, secondary, outlined, destructive }

class WeekendButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final WeekendButtonVariant variant;
  final bool expanded;
  final double? width;
  final double height;

  const WeekendButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.variant = WeekendButtonVariant.primary,
    this.expanded = true,
    this.width,
    this.height = 52,
  });

  @override
  State<WeekendButton> createState() => _WeekendButtonState();
}

class _WeekendButtonState extends State<WeekendButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final enabled = widget.onPressed != null && !widget.loading;

    Color foreground;
    BoxDecoration decoration;

    switch (widget.variant) {
      case WeekendButtonVariant.primary:
        foreground = Colors.white;
        decoration = BoxDecoration(
          borderRadius: WeekendRadius.mdRadius,
          gradient: const LinearGradient(
            colors: [AppColors.sunsetCoral, AppColors.violetDeep],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.sunsetCoral.withValues(alpha: 0.28),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        );
        break;
      case WeekendButtonVariant.secondary:
        foreground = theme.colorScheme.onSurface;
        decoration = BoxDecoration(
          borderRadius: WeekendRadius.mdRadius,
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.white.withValues(alpha: 0.62),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : Colors.black.withValues(alpha: 0.07),
          ),
        );
        break;
      case WeekendButtonVariant.outlined:
        foreground = theme.colorScheme.primary;
        decoration = BoxDecoration(
          borderRadius: WeekendRadius.mdRadius,
          color: Colors.transparent,
          border: Border.all(color: theme.colorScheme.primary, width: 1.5),
        );
        break;
      case WeekendButtonVariant.destructive:
        foreground = Colors.white;
        decoration = BoxDecoration(
          borderRadius: WeekendRadius.mdRadius,
          color: theme.colorScheme.error,
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.error.withValues(alpha: 0.28),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        );
        break;
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1,
        duration: AppMotion.quick,
        curve: AppMotion.curve,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: WeekendRadius.mdRadius,
              onTap: enabled ? widget.onPressed : null,
              onHighlightChanged: (value) => setState(() => _pressed = value),
              child: Ink(
                decoration: decoration,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Guard against unbounded width (Row/horizontal scroll):
                    // double.infinity would throw BoxConstraints forces an
                    // infinite width. Fall back to shrink-wrap in that case.
                    final bounded = constraints.maxWidth.isFinite;
                    final fillWidth = widget.expanded && bounded;
                    return Container(
                      height: widget.height,
                      width: fillWidth
                          ? constraints.maxWidth
                          : (widget.expanded ? null : widget.width),
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: fillWidth
                            ? MainAxisSize.max
                            : MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (widget.loading)
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: foreground,
                              ),
                            )
                          else if (widget.icon != null)
                            Icon(widget.icon, size: 20, color: foreground),
                          if (widget.loading || widget.icon != null)
                            const SizedBox(width: 10),
                          Text(
                            widget.label,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: foreground,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
