import 'package:flutter/material.dart';

import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';

/// A styled tooltip with consistent theming and animation.
class WeekendTooltip extends StatelessWidget {
  final Widget child;
  final String message;
  final Duration? waitDuration;
  final Duration? showDuration;
  final EdgeInsetsGeometry? margin;
  final TextStyle? textStyle;
  final Decoration? decoration;
  final bool excludeFromSemantics;
  final bool preferBelow;
  final double? verticalOffset;

  const WeekendTooltip({
    super.key,
    required this.child,
    required this.message,
    this.waitDuration,
    this.showDuration,
    this.margin,
    this.textStyle,
    this.decoration,
    this.excludeFromSemantics = false,
    this.preferBelow = false,
    this.verticalOffset,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Tooltip(
      message: message,
      waitDuration: waitDuration ?? const Duration(milliseconds: 500),
      showDuration: showDuration ?? const Duration(seconds: 3),
      margin: margin ?? const EdgeInsets.all(WeekendSpacing.sm),
      // height is deprecated, use constraints via decoration instead
      textStyle: textStyle ??
          theme.textTheme.bodySmall?.copyWith(
            color: scheme.onInverseSurface,
            fontWeight: FontWeight.w500,
          ),
      decoration: decoration ??
          BoxDecoration(
            color: scheme.inverseSurface,
            borderRadius: WeekendRadius.smRadius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
      excludeFromSemantics: excludeFromSemantics,
      preferBelow: preferBelow,
      verticalOffset: verticalOffset ?? 8,
      triggerMode: TooltipTriggerMode.tap,
      child: child,
    );
  }
}

/// A rich tooltip that can show more complex content.
class WeekendRichTooltip extends StatefulWidget {
  final Widget child;
  final Widget content;
  final Duration? showDuration;
  final EdgeInsetsGeometry? margin;
  final double? maxWidth;
  final bool preferBelow;
  final double? verticalOffset;

  const WeekendRichTooltip({
    super.key,
    required this.child,
    required this.content,
    this.showDuration,
    this.margin,
    this.maxWidth,
    this.preferBelow = false,
    this.verticalOffset,
  });

  @override
  State<WeekendRichTooltip> createState() => _WeekendRichTooltipState();
}

class _WeekendRichTooltipState extends State<WeekendRichTooltip> {
  final GlobalKey _childKey = GlobalKey();
  OverlayEntry? _overlayEntry;
  bool _isVisible = false;

  @override
  void dispose() {
    _removeOverlay();
    super.dispose();
  }

  void _showTooltip() {
    if (_isVisible) return;
    _isVisible = true;

    final renderBox = _childKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final overlay = Overlay.of(_childKey.currentContext!);
    final offset = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    double top;
    if (widget.preferBelow) {
      top = offset.dy + size.height + (widget.verticalOffset ?? 8);
    } else {
      top = offset.dy - (widget.verticalOffset ?? 8);
    }

    _overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        left: offset.dx,
        top: top,
        child: Material(
          color: Colors.transparent,
            child: AnimatedScale(
              scale: _isVisible ? 1.0 : 0.8,
              duration: AppMotion.quick,
              curve: AppMotion.curve,
              child: Container(
              constraints: BoxConstraints(
                maxWidth: widget.maxWidth ?? 280,
              ),
              padding: const EdgeInsets.all(WeekendSpacing.md),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.inverseSurface,
                borderRadius: WeekendRadius.mdRadius,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: widget.content,
            ),
          ),
        ),
      ),
    );

    overlay.insert(_overlayEntry!);

    Future.delayed(widget.showDuration ?? const Duration(seconds: 3), () {
      _removeOverlay();
    });
  }

  void _removeOverlay() {
    if (!_isVisible) return;
    _isVisible = false;
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: _childKey,
      onTapDown: (_) => _showTooltip(),
      onLongPress: _showTooltip,
      child: widget.child,
    );
  }
}