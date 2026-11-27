import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/dtv_models.dart';
import '../theme/dtv_theme.dart';
import 'streamer_card.dart';

class FloatingNavDock extends StatelessWidget {
  const FloatingNavDock({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final items = <_DockItem>[
      const _DockItem(label: '关注', icon: Icons.home_rounded),
      ...PlatformType.values.map(
        (p) => _DockItem(label: p.label, platform: p),
      ),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: GlassSurface(
          borderRadius: BorderRadius.circular(28),
          blur: 28,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: List.generate(items.length, (i) {
              final item = items[i];
              final active = i == selectedIndex;
              final activeColor = item.platform?.accent ??
                  Theme.of(context).colorScheme.primary;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (i != selectedIndex) {
                      HapticFeedback.selectionClick();
                      onSelected(i);
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: active
                          ? activeColor.withAlpha(isDark ? 44 : 28)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (item.platform != null)
                          Opacity(
                            opacity: active ? 1.0 : 0.62,
                            child: PlatformIcon(
                              platform: item.platform!,
                              size: 20,
                            ),
                          )
                        else
                          Icon(
                            item.icon,
                            size: 21,
                            color: active
                                ? activeColor
                                : Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withAlpha(140),
                          ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            color: active
                                ? (isDark
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurface)
                                : Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withAlpha(140),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _DockItem {
  const _DockItem({required this.label, this.icon, this.platform});
  final String label;
  final IconData? icon;
  final PlatformType? platform;
}
