import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:personal_time_os/app.dart';
import 'package:personal_time_os/features/settings/data/settings_repository.dart';
import 'package:personal_time_os/features/tasks/presentation/tasks_providers.dart';
import 'package:personal_time_os/features/timer/presentation/timer_controller.dart';

class _IdleTimerController extends TimerController {
  @override
  TimerUiState build() => const TimerUiState(nowUtcMs: 0);
}

void main() {
  List<dynamic> testOverrides() => [
    appPreferencesProvider.overrideWith(
      (ref) => Stream.value(const AppPreferences()),
    ),
    categoriesStreamProvider.overrideWith((ref) => Stream.value(const [])),
    tasksStreamProvider.overrideWith((ref) => Stream.value(const [])),
    timeEntriesStreamProvider.overrideWith((ref) => Stream.value(const [])),
    timerControllerProvider.overrideWith(_IdleTimerController.new),
  ];

  testWidgets('Desktop shell switches cleanly across all 5 destinations', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: testOverrides().cast(),
        child: const PersonalTimeOsApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Time OS'), findsOneWidget);

    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('Tasks & Inbox'), findsOneWidget);
    expect(find.text('Nothing in Inbox'), findsOneWidget);

    await tester.tap(find.text('Timeline'));
    await tester.pumpAndSettle();
    expect(find.text('Actual overlay'), findsOneWidget);

    await tester.tap(find.text('Timer'));
    await tester.pumpAndSettle();
    expect(find.text('Focus Timer'), findsOneWidget);
    expect(find.text('25:00'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Data & Backup (Local-First)'), findsOneWidget);
  });

  testWidgets('Phone viewport (390x844) switches cleanly across all 5 tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: testOverrides().cast(),
        child: const PersonalTimeOsApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('Tasks & Inbox'), findsOneWidget);

    await tester.tap(find.text('Timeline'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pick date'), findsOneWidget);
    expect(find.byTooltip('Unscheduled tasks'), findsOneWidget);

    await tester.tap(find.text('Timer'));
    await tester.pumpAndSettle();
    expect(find.text('25:00'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Data & Backup (Local-First)'), findsOneWidget);
  });
}
