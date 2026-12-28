import 'package:flutter/material.dart';

import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';

/// A styled tab bar with consistent theming and animation.
/// Uses TabController for state management.
class WeekendTabBar extends StatelessWidget {
  final List<WeekendTab> tabs;
  final TabController controller;
  final TabBarVariant variant;
  final Color? indicatorColor;
  final Color? labelColor;
  final Color? unselectedLabelColor;
  final EdgeInsetsGeometry? padding;
  final bool isScrollable;

  const WeekendTabBar({
    super.key,
    required this.tabs,
    required this.controller,
    this.variant = TabBarVariant.underline,
    this.indicatorColor,
    this.labelColor,
    this.unselectedLabelColor,
    this.padding,
    this.isScrollable = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final effectiveIndicatorColor = indicatorColor ?? scheme.primary;
    final effectiveLabelColor = labelColor ?? scheme.onSurface;
    final effectiveUnselectedLabelColor =
        unselectedLabelColor ?? scheme.onSurfaceVariant;

    return Container(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: WeekendSpacing.md),
      child: TabBar(
        controller: controller,
        tabs: tabs.asMap().entries.map((entry) {
          final index = entry.key;
          final tab = entry.value;
          return Tab(
            icon: tab.icon != null
                ? AnimatedBuilder(
                    animation: controller,
                    builder: (context, child) {
                      final isSelected = controller.index == index;
                      return Icon(
                        tab.icon,
                        size: 20,
                        color: isSelected
                            ? effectiveLabelColor
                            : effectiveUnselectedLabelColor,
                      );
                    },
                  )
                : null,
            text: tab.label,
            iconMargin: tab.icon != null
                ? const EdgeInsets.only(bottom: 4)
                : EdgeInsets.zero,
          );
        }).toList(),
        onTap: (index) => controller.animateTo(index),
        isScrollable: isScrollable,
        tabAlignment: isScrollable ? TabAlignment.start : TabAlignment.fill,
        dividerColor: Colors.transparent,
        indicator: _buildIndicator(effectiveIndicatorColor),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: EdgeInsets.zero,
        labelColor: effectiveLabelColor,
        unselectedLabelColor: effectiveUnselectedLabelColor,
        labelStyle: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w400,
        ),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return effectiveIndicatorColor.withValues(alpha: 0.1);
          }
          if (states.contains(WidgetState.hovered)) {
            return effectiveIndicatorColor.withValues(alpha: 0.05);
          }
          return Colors.transparent;
        }),
        splashFactory: NoSplash.splashFactory,
      ),
    );
  }

  Decoration _buildIndicator(Color color) {
    switch (variant) {
      case TabBarVariant.underline:
        return UnderlineTabIndicator(
          borderSide: BorderSide(
            color: color,
            width: 3,
          ),
          insets: const EdgeInsets.symmetric(horizontal: WeekendSpacing.sm),
        );
      case TabBarVariant.pill:
        return BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: WeekendRadius.pillRadius,
        );
      case TabBarVariant.box:
        return BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: WeekendRadius.mdRadius,
          border: Border.all(color: color, width: 2),
        );
    }
  }
}

/// A tab bar with a connected content view (TabBarView).
class WeekendTabBarView extends StatefulWidget {
  final List<WeekendTab> tabs;
  final int initialIndex;
  final ValueChanged<int>? onChanged;
  final TabBarVariant variant;
  final Color? indicatorColor;
  final Color? labelColor;
  final Color? unselectedLabelColor;
  final EdgeInsetsGeometry? tabPadding;
  final bool isScrollable;
  final EdgeInsetsGeometry? contentPadding;

  const WeekendTabBarView({
    super.key,
    required this.tabs,
    this.initialIndex = 0,
    this.onChanged,
    this.variant = TabBarVariant.underline,
    this.indicatorColor,
    this.labelColor,
    this.unselectedLabelColor,
    this.tabPadding,
    this.isScrollable = false,
    this.contentPadding,
  });

  @override
  State<WeekendTabBarView> createState() => _WeekendTabBarViewState();
}

class _WeekendTabBarViewState extends State<WeekendTabBarView>
    with SingleTickerProviderStateMixin {
  late TabController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TabController(
      length: widget.tabs.length,
      vsync: this,
      initialIndex: widget.initialIndex,
    );
    _controller.addListener(() {
      if (!_controller.indexIsChanging) {
        widget.onChanged?.call(_controller.index);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        WeekendTabBar(
          tabs: widget.tabs,
          controller: _controller,
          variant: widget.variant,
          indicatorColor: widget.indicatorColor,
          labelColor: widget.labelColor,
          unselectedLabelColor: widget.unselectedLabelColor,
          padding: widget.tabPadding,
          isScrollable: widget.isScrollable,
        ),
        Expanded(
          child: TabBarView(
            controller: _controller,
            children: widget.tabs.map((tab) {
              return Padding(
                padding: widget.contentPadding ?? EdgeInsets.zero,
                child: tab.content,
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class WeekendTab {
  final String label;
  final Widget content;
  final IconData? icon;

  const WeekendTab({
    required this.label,
    required this.content,
    this.icon,
  });
}

enum TabBarVariant {
  underline,
  pill,
  box,
}