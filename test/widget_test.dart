import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:personal_time_os/app.dart';
import 'package:personal_time_os/features/settings/data/settings_repository.dart';
import 'package:personal_time_os/features/tasks/presentation/tasks_providers.dart';
import 'package:personal_time_os/features/timer/presentation/timer_controller.dart';
import 'package:personal_time_os/shared/widgets/floating_mochi_pocket.dart';
import 'package:personal_time_os/shared/widgets/mochi_mascot.dart';

class _IdleTimerController extends TimerController {
  @override
  TimerUiState build() => const TimerUiState(nowUtcMs: 0);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  List<dynamic> testOverrides() => [
    appPreferencesProvider.overrideWith(
      (ref) => Stream.value(const AppPreferences()),
    ),
    categoriesStreamProvider.overrideWith((ref) => Stream.value(const [])),
    tasksStreamProvider.overrideWith((ref) => Stream.value(const [])),
    timeEntriesStreamProvider.overrideWith((ref) => Stream.value(const [])),
    timerControllerProvider.overrideWith(_IdleTimerController.new),
  ];

  testWidgets('Desktop shell switches cleanly across all 5 Cozy tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: testOverrides().cast(),
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(1280, 800),
            disableAnimations: true,
          ),
          child: const PersonalTimeOsApp(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Time OS.'), findsOneWidget);
    expect(find.text('Nhịp 7 ngày.'), findsOneWidget);

    await tester.tap(find.text('Việc'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Việc cần làm.'), findsOneWidget);

    await tester.tap(find.text('Lịch'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Lịch ngày.'), findsOneWidget);

    await tester.tap(find.text('Tập trung'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tập trung.'), findsOneWidget);
    expect(find.text('25:00'), findsOneWidget);

    await tester.tap(find.text('Cài đặt'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Bảng màu dễ thương.'), findsOneWidget);
  });

  testWidgets(
    'Samsung A21s phone viewport (360x800) switches all 5 tabs and opens Mochi guide',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: testOverrides().cast(),
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              disableAnimations: true,
            ),
            child: const PersonalTimeOsApp(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(InteractiveMochi), findsOneWidget);

      // Pat Mochi Easter egg
      await tester.tap(find.byType(InteractiveMochi));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Mỗi chút một ít thôi~'), findsOneWidget);

      // Open floating Mochi Quick Guide pocket
      await tester.tap(find.byType(FloatingMochiPocket));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Chào bạn, Mochi đây!'), findsOneWidget);
      await tester.tapAt(const Offset(180, 40));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Việc'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Việc cần làm.'), findsOneWidget);

      await tester.tap(find.text('Lịch'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byTooltip('Chọn ngày'), findsOneWidget);
      expect(find.byTooltip('Việc chưa xếp giờ'), findsOneWidget);

      await tester.tap(find.text('Tập trung'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('25:00'), findsOneWidget);

      await tester.tap(find.text('Cài đặt'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Bảng màu dễ thương.'), findsOneWidget);
      expect(find.text('Oải hương'), findsOneWidget);
    },
  );
}
