import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'glass.dart';

/// Floating Liquid Glass tab bar with squircle active container and emerald
/// bottom indicator bar.
class PillNavBar extends StatelessWidget {
  const PillNavBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.axis = Axis.horizontal,
    this.attentionIndex,
    this.attention = 0,
    this.capsule = true,
  });

  /// Each entry's (unselected icon, selected icon, semantic label).
  final List<(Widget, Widget, String)> items;
  final int selected;
  final ValueChanged<int> onSelected;
  final Axis axis;
  final int? attentionIndex;
  final int attention;
  final bool capsule;

  static const emerald = Color(0xFF10B981);

  /// The spring the indicator animates with.
  static const spring = Cubic(0.32, 0.72, 0, 1);

  /// The bounce the page swap settles with.
  static const bounce = Cubic(0.34, 1.56, 0.64, 1);

  /// The page swap: fade, subtle rise and scale into place.
  static Widget swapTransition(Widget child, Animation<double> animation) {
    final curved = CurvedAnimation(parent: animation, curve: bounce);
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.98, end: 1).animate(curved),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          _SquircleTabItem(
            icon: i == selected ? items[i].$2 : items[i].$1,
            label: items[i].$3,
            active: i == selected,
            dark: dark,
            onTap: () => onSelected(i),
          ),
        ],
      ],
    );

    if (!capsule) return row;

    return Center(
      heightFactor: 1.0,
      child: GlassContainer(
        useOwnLayer: true,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        shape: const LiquidRoundedSuperellipse(borderRadius: 999),
        settings: EvolithGlass.pillSettings(
          dark: dark,
          tint: dark ? const Color(0xCC0E1118) : const Color(0xDEFFFFFF),
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: row),
      ),
    );
  }
}

class _SquircleTabItem extends StatefulWidget {
  const _SquircleTabItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.dark,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final bool active;
  final bool dark;
  final VoidCallback onTap;

  @override
  State<_SquircleTabItem> createState() => _SquircleTabItemState();
}

class _SquircleTabItemState extends State<_SquircleTabItem> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final activeBg =
        widget.dark ? const Color(0xFF232836) : const Color(0xFFF1F3F8);
    final activeIconColor =
        widget.dark ? Colors.white : const Color(0xFF161922);
    final idleIconColor =
        widget.dark ? const Color(0xFF8B92A5) : const Color(0xFF949CAE);
    final scale = _pressed
        ? 0.93
        : _hovered
        ? 1.05
        : 1.0;

    return Semantics(
      button: true,
      selected: widget.active,
      label: widget.label,
      child: Tooltip(
        message: widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: scale,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 340),
                curve: PillNavBar.spring,
                width: 56,
                height: 44,
                decoration: BoxDecoration(
                  color: widget.active ? activeBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconTheme(
                      data: IconThemeData(
                        size: 20,
                        color: widget.active ? activeIconColor : idleIconColor,
                      ),
                      child: widget.icon,
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 320),
                      curve: PillNavBar.spring,
                      margin: EdgeInsets.only(top: widget.active ? 4 : 0),
                      width: widget.active ? 18 : 0,
                      height: widget.active ? 3 : 0,
                      decoration: BoxDecoration(
                        color: PillNavBar.emerald,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: widget.active
                            ? [
                                BoxShadow(
                                  color: PillNavBar.emerald.withValues(
                                    alpha: 0.45,
                                  ),
                                  blurRadius: 6,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
