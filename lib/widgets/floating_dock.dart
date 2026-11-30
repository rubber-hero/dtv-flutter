import 'package:flutter/material.dart';
import '../models/dtv_models.dart';
import 'streamer_card.dart';

/// Standard Google Material 3 NavigationBar with secondaryContainer pill indicator.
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
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelected,
      destinations: [
        const NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: '关注',
        ),
        ...PlatformType.values.map(
          (platform) => NavigationDestination(
            icon: Opacity(
              opacity: 0.72,
              child: PlatformIcon(platform: platform, size: 22),
            ),
            selectedIcon: PlatformIcon(platform: platform, size: 22),
            label: platform.label,
          ),
        ),
      ],
    );
  }
}
