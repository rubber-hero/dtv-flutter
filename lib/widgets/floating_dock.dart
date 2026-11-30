import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/dtv_models.dart';
import 'streamer_card.dart';

/// Liquid Glass floating pill navigation bar combining optical blur,
/// specular glass rim, and a sliding refractive active capsule tinted by M3 seed color.
class FloatingNavDock extends StatefulWidget {
  const FloatingNavDock({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  State<FloatingNavDock> createState() => _FloatingNavDockState();
}

class _FloatingNavDockState extends State<FloatingNavDock> {
  double? _dragFraction;

  static final List<_NavEntry> _items = [
    const _NavEntry(
      label: '关注',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    ...PlatformType.values.map(
      (p) => _NavEntry(label: p.label, platform: p),
    ),
  ];

  void _selectIndex(int index) {
    final clamped = index.clamp(0, _items.length - 1);
    if (clamped != widget.selectedIndex) {
      HapticFeedback.selectionClick();
      widget.onSelected(clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final count = _items.length;

    // Normalized alignment X from -1.0 (first tab) to +1.0 (last tab).
    final double activeAlignX = _dragFraction != null
        ? (_dragFraction! * 2.0 - 1.0).clamp(-1.0, 1.0)
        : (count <= 1
            ? 0.0
            : -1.0 + (2.0 * widget.selectedIndex / (count - 1)));

    final glassTop = isDark
        ? Color.alphaBlend(
            Colors.white.withAlpha(24),
            scheme.surfaceContainerHigh.withAlpha(182),
          )
        : Color.alphaBlend(
            Colors.white.withAlpha(150),
            scheme.surfaceContainerLowest.withAlpha(178),
          );

    final glassBottom = isDark
        ? Color.alphaBlend(
            Colors.black.withAlpha(32),
            scheme.surfaceContainer.withAlpha(178),
          )
        : Color.alphaBlend(
            scheme.surfaceContainer.withAlpha(110),
            Colors.white.withAlpha(165),
          );

    final lensTop = isDark
        ? Color.alphaBlend(
            Colors.white.withAlpha(28),
            scheme.primaryContainer.withAlpha(132),
          )
        : Color.alphaBlend(
            Colors.white.withAlpha(88),
            scheme.secondaryContainer.withAlpha(176),
          );

    final lensBottom = isDark
        ? scheme.primaryContainer.withAlpha(108)
        : Color.alphaBlend(
            scheme.primary.withAlpha(28),
            scheme.secondaryContainer.withAlpha(168),
          );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
        child: Container(
          height: 66,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 125 : 28),
                blurRadius: 28,
                spreadRadius: -2,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 64 : 14),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [glassTop, glassBottom],
                  ),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withAlpha(46)
                        : Colors.white.withAlpha(225),
                    width: 1.2,
                  ),
                ),
                padding: const EdgeInsets.all(4.5),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final itemWidth = constraints.maxWidth / count;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: (details) {
                        final frac = (details.localPosition.dx /
                                constraints.maxWidth)
                            .clamp(0.0, 1.0);
                        setState(() => _dragFraction = frac);
                      },
                      onHorizontalDragUpdate: (details) {
                        final frac = (details.localPosition.dx /
                                constraints.maxWidth)
                            .clamp(0.0, 1.0);
                        setState(() => _dragFraction = frac);
                        final hovered =
                            (frac * count).floor().clamp(0, count - 1);
                        _selectIndex(hovered);
                      },
                      onHorizontalDragEnd: (_) {
                        setState(() => _dragFraction = null);
                      },
                      onHorizontalDragCancel: () {
                        setState(() => _dragFraction = null);
                      },
                      child: Stack(
                        children: [
                          // Sliding Liquid Glass active lens bubble
                          AnimatedAlign(
                            duration: _dragFraction != null
                                ? const Duration(milliseconds: 55)
                                : const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment(activeAlignX, 0),
                            child: Container(
                              width: itemWidth,
                              height: double.infinity,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [lensTop, lensBottom],
                                ),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white.withAlpha(40)
                                      : Colors.white.withAlpha(175),
                                  width: 0.9,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: scheme.primary
                                        .withAlpha(isDark ? 36 : 18),
                                    blurRadius: 10,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Foreground tab items
                          Row(
                            children: List.generate(count, (i) {
                              final item = _items[i];
                              final active = i == widget.selectedIndex;
                              final labelColor = active
                                  ? scheme.primary
                                  : scheme.onSurface
                                      .withAlpha(isDark ? 215 : 225);

                              return Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _selectIndex(i),
                                  child: AnimatedScale(
                                    scale: active ? 1.0 : 0.96,
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOutCubic,
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        if (item.platform != null)
                                          Opacity(
                                            opacity: active ? 1.0 : 0.78,
                                            child: PlatformIcon(
                                              platform: item.platform!,
                                              size: 21,
                                            ),
                                          )
                                        else
                                          Icon(
                                            active
                                                ? item.selectedIcon
                                                : item.icon,
                                            size: 22,
                                            color: active
                                                ? scheme.primary
                                                : scheme.onSurface.withAlpha(
                                                    isDark ? 215 : 225,
                                                  ),
                                          ),
                                        const SizedBox(height: 2.5),
                                        Text(
                                          item.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            height: 1.15,
                                            fontWeight: active
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: labelColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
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

class _NavEntry {
  const _NavEntry({
    required this.label,
    this.icon,
    this.selectedIcon,
    this.platform,
  });

  final String label;
  final IconData? icon;
  final IconData? selectedIcon;
  final PlatformType? platform;
}
