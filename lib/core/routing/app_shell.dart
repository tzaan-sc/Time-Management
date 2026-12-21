import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/floating_mochi_pocket.dart';
import '../../shared/widgets/mochi_mascot.dart';
import '../theme/cozy_palette.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    (
      label: 'Hôm nay',
      icon: Icons.today_outlined,
      selectedIcon: Icons.today_rounded,
    ),
    (
      label: 'Việc',
      icon: Icons.inbox_outlined,
      selectedIcon: Icons.inbox_rounded,
    ),
    (
      label: 'Lịch',
      icon: Icons.calendar_view_day_outlined,
      selectedIcon: Icons.calendar_view_day_rounded,
    ),
    (
      label: 'Tập trung',
      icon: Icons.timer_outlined,
      selectedIcon: Icons.timer_rounded,
    ),
    (
      label: 'Cài đặt',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
  ];

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 600;
    final extendRail = width >= 960;

    final bodyWithMascot = Stack(
      children: [navigationShell, const FloatingMochiPocket()],
    );

    if (!useRail) {
      return Scaffold(
        body: bodyWithMascot,
        bottomNavigationBar: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          child: NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _onSelect,
            destinations: [
              for (final dest in _destinations)
                NavigationDestination(
                  icon: Icon(dest.icon),
                  selectedIcon: Icon(dest.selectedIcon),
                  label: dest.label,
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: extendRail,
            minExtendedWidth: 204,
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _onSelect,
            leading: Padding(
              padding: EdgeInsets.fromLTRB(
                extendRail ? 14 : 0,
                16,
                extendRail ? 14 : 0,
                18,
              ),
              child: extendRail
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: p.pastelHoney,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.ink, width: 1.5),
                          ),
                          child: const MochiMascot(
                            size: 28,
                            mood: MochiMood.idle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Time OS.',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: p.navOn,
                          ),
                        ),
                      ],
                    )
                  : Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: p.pastelHoney,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.ink, width: 1.5),
                      ),
                      child: const MochiMascot(size: 26, mood: MochiMood.idle),
                    ),
            ),
            destinations: [
              for (final dest in _destinations)
                NavigationRailDestination(
                  icon: Icon(dest.icon),
                  selectedIcon: Icon(dest.selectedIcon),
                  label: Text(dest.label),
                ),
            ],
          ),
          Expanded(child: bodyWithMascot),
        ],
      ),
    );
  }
}
