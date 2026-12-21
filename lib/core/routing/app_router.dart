import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'app_shell.dart';

class _SlicePlaceholderPage extends StatelessWidget {
  const _SlicePlaceholderPage({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text(subtitle)),
    );
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/today',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (context, state) => const _SlicePlaceholderPage(
                  title: 'Today',
                  subtitle: 'Daily overview coming in Slice 1.5',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/tasks',
                builder: (context, state) => const _SlicePlaceholderPage(
                  title: 'Tasks & Inbox',
                  subtitle: 'Task management coming in Slice 1.2',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calendar',
                builder: (context, state) => const _SlicePlaceholderPage(
                  title: 'Timeline',
                  subtitle: 'Time-blocking coming in Slice 1.4',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/timer',
                builder: (context, state) => const _SlicePlaceholderPage(
                  title: 'Focus Timer',
                  subtitle: 'UTC focus timer coming in Slice 1.3',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const _SlicePlaceholderPage(
                  title: 'Settings',
                  subtitle: 'Preferences & backup coming in Slice 1.5',
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
