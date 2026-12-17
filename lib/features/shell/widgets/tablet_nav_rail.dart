import 'package:flutter/material.dart';
import 'floating_nav_bar.dart';

const yapyardNavItems = <NavItem>[
  NavItem('Discover', Icons.home_outlined, Icons.home_rounded),
  NavItem('Explore', Icons.explore_outlined, Icons.explore),
  NavItem('Clips', Icons.play_circle_outline, Icons.play_circle),
  NavItem('Chats', Icons.chat_bubble_outline, Icons.chat_bubble),
  NavItem('Me', Icons.person_outline, Icons.person),
];

/// The active shell registers these while mounted, allowing full-screen clip
/// routes to return to that shell rather than constructing a second one.
abstract final class TabletShellNavigation {
  static ValueChanged<int>? select;
  static VoidCallback? create;
}

class TabletNavRail extends StatelessWidget {
  const TabletNavRail({super.key, required this.items, required this.currentIndex,
    required this.onTap, required this.onCreate});
  final List<NavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => NavigationRail(
    selectedIndex: currentIndex,
    onDestinationSelected: onTap,
    extended: false,
    labelType: NavigationRailLabelType.none,
    minWidth: 72,
    trailing: IconButton(tooltip: 'Create', onPressed: onCreate,
      icon: const Icon(Icons.add_circle_outline)),
    destinations: [for (final item in items) NavigationRailDestination(
      icon: Icon(item.icon), selectedIcon: Icon(item.activeIcon), label: Text(item.label))],
  );
}
