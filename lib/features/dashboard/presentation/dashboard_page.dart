import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/seed_data.dart';
import '../../../core/theme/cozy_palette.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/mochi_mascot.dart';
import '../../../shared/widgets/sky_hero_banner.dart';
import '../../../shared/widgets/stamp_button.dart';
import '../../../shared/widgets/story_meters.dart';
import '../../../shared/widgets/undo_snackbar.dart';
import '../../settings/data/settings_repository.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/presentation/task_form_dialog.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../../timer/presentation/timer_controller.dart';
import '../domain/daily_stats.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  String _greeting(DateTime nowLocal) {
    final h = nowLocal.hour;
    if (h < 12) return 'Chào buổi sáng.';
    if (h < 18) return 'Chào buổi chiều.';
    return 'Chào buổi tối.';
  }

  String _vnWeekdayShort(DateTime d) => switch (d.weekday) {
    DateTime.monday => 'T2',
    DateTime.tuesday => 'T3',
    DateTime.wednesday => 'T4',
    DateTime.thursday => 'T5',
    DateTime.friday => 'T6',
    DateTime.saturday => 'T7',
    _ => 'CN',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.cozy;
    final nowLocal = ref.watch(clockProvider).nowLocal();
    final tasks = ref.watch(tasksStreamProvider).value ?? const [];
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];
    final entries = ref.watch(timeEntriesStreamProvider).value ?? const [];
    final prefs =
        ref.watch(appPreferencesProvider).value ?? const AppPreferences();
    final timerState = ref.watch(timerControllerProvider);

    final trackedSec = DailyStats.totalTrackedSecondsForDay(entries, nowLocal);
    final sessionsCount = DailyStats.focusSessionsCountForDay(
      entries,
      nowLocal,
    );
    final completion = DailyStats.completionSummaryForDay(tasks, nowLocal);
    final categorySlices = DailyStats.secondsByCategoryForDay(
      entries: entries,
      tasks: tasks,
      categories: categories,
      dayLocal: nowLocal,
    );
    final weekBars = DailyStats.last7DaysTrackedSeconds(entries, nowLocal);
    final maxMinutes = weekBars
        .map((d) => d.seconds / 60.0)
        .fold<double>(60, (a, b) => a > b ? a : b);

    final dailyGoalSec = (prefs.dailyBudgetSec > 0
        ? prefs.dailyBudgetSec
        : AppConstants.defaultDailyBudgetSec);
    final cupProgress = (trackedSec / dailyGoalSec).clamp(0.0, 1.0);
    final isNight = nowLocal.hour < 6 || nowLocal.hour >= 18;

    final todayOpenTasks =
        tasks.where((t) => TaskRepository.isForToday(t, nowLocal)).toList()
          ..sort((a, b) {
            final sa = a.scheduledStart ?? 1 << 62;
            final sb = b.scheduledStart ?? 1 << 62;
            if (sa != sb) return sa.compareTo(sb);
            return TaskPriority.fromValue(b.priority).rank
                .compareTo(TaskPriority.fromValue(a.priority).rank);
          });

    final activeTimer = timerState.active;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Storybook Day/Night Sky Hero + Pat-the-Cat Easter Egg
              StaggeredEntrance(
                delayMs: 0,
                child: SkyHeroBanner(
                  greeting: _greeting(nowLocal),
                  dateLabel:
                      '${_vnWeekdayShort(nowLocal)}, ${nowLocal.day}/${nowLocal.month}/${nowLocal.year}',
                  isNight: isNight,
                  subtitle: sessionsCount == 0
                      ? 'Chạm bé mèo Mochi hoặc đám mây thử xem!'
                      : 'Hôm nay đã hoàn thành $sessionsCount phiên tập trung.',
                ),
              ),
              const SizedBox(height: 12),

              // Active timer pill
              if (activeTimer != null) ...[
                StaggeredEntrance(
                  delayMs: 40,
                  child: BentoCard(
                    color: p.pastelHoney,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const MochiMascot(size: 34, mood: MochiMood.focus),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${activeTimer.mode.label} ${activeTimer.isPaused ? "đang tạm dừng" : "đang chạy"}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: p.inkMuted,
                                ),
                              ),
                              Text(
                                AppDateUtils.formatClockTimer(
                                  activeTimer.remainingSeconds(
                                        timerState.nowUtcMs,
                                      ) ??
                                      activeTimer.elapsedSeconds(
                                        timerState.nowUtcMs,
                                      ),
                                ),
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: p.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        StampButton(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          onPressed: () => context.go('/timer'),
                          child: const Text('Mở'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Quick tactile action buttons
              StaggeredEntrance(
                delayMs: 60,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      StampButton(
                        onPressed: () => showTaskFormDialog(context),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded, size: 18),
                            SizedBox(width: 4),
                            Text('Thêm việc'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StampButton(
                        backgroundColor: p.accent,
                        foregroundColor: const Color(0xFF2B220B),
                        onPressed: () => context.go('/timer'),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.play_arrow_rounded, size: 18),
                            SizedBox(width: 4),
                            Text('Tập trung'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StampButton(
                        backgroundColor: p.card,
                        foregroundColor: p.ink,
                        borderColor: p.border,
                        shadowColor: p.shadowHard,
                        onPressed: () => context.go('/calendar'),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_view_day_rounded, size: 17),
                            SizedBox(width: 5),
                            Text('Xếp lịch'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Bento row: Focus Cup + Completion Mochi Bar
              StaggeredEntrance(
                delayMs: 110,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cupCard = BentoCard(
                      color: p.pastelHoney,
                      child: Center(
                        child: FocusCupMeter(
                          progress: cupProgress,
                          size: 98,
                          label: AppDateUtils.formatDuration(trackedSec),
                          sublabel:
                              'Mục tiêu ${AppDateUtils.formatDuration(dailyGoalSec)}',
                        ),
                      ),
                    );

                    final progressCard = BentoCard(
                      color: p.pastelSage,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tiến độ.',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${completion.completed}/${completion.planned} việc',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$sessionsCount phiên tập trung hôm nay',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 10),
                          MochiProgressBar(
                            value: completion.rate,
                            color: p.nav,
                          ),
                        ],
                      ),
                    );

                    if (constraints.maxWidth < 460) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: cupCard),
                          const SizedBox(width: 10),
                          Expanded(flex: 6, child: progressCard),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 4, child: cupCard),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 6,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 174),
                            child: progressCard,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),

              // 7-day clothesline streak Bento
              StaggeredEntrance(
                delayMs: 160,
                child: BentoCard(
                  color: p.pastelPeach,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Nhịp 7 ngày.',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: p.ink,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: p.card,
                              borderRadius: BorderRadius.circular(
                                CozyRadii.pill,
                              ),
                              border: Border.all(color: p.border, width: 1.3),
                            ),
                            child: Text(
                              '${weekBars.where((b) => b.seconds > 0).length}/7 ngày',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: p.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      StreakClothesline(
                        activeDays: [for (final b in weekBars) b.seconds > 0],
                        dayLabels: [
                          for (final b in weekBars) _vnWeekdayShort(b.dayLocal),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Today's Tasks Bento
              StaggeredEntrance(
                delayMs: 210,
                child: BentoCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Việc hôm nay. (${todayOpenTasks.length})',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: p.ink,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              ref
                                  .read(taskFilterProvider.notifier)
                                  .setView(TaskView.today);
                              context.go('/tasks');
                            },
                            child: Text(
                              'Xem tất cả',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: p.nav,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 12),
                      if (todayOpenTasks.isEmpty)
                        EmptyState(
                          icon: Icons.wb_sunny_outlined,
                          mood: MochiMood.happy,
                          title: 'Hôm nay thật thoáng!',
                          subtitle: 'Mở mục "Việc" để ghi nhanh hoặc xếp thêm 1 việc nhỏ nhé.',
                          action: StampButton(
                            backgroundColor: p.accentSoft,
                            foregroundColor: p.ink,
                            onPressed: () => context.go('/tasks'),
                            child: const Text('Mở Hộp đến'),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: todayOpenTasks.take(6).length,
                          separatorBuilder: (_, _) => const Divider(height: 8),
                          itemBuilder: (context, index) {
                            final t = todayOpenTasks[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Checkbox(
                                value: t.status == TaskStatus.completed.value,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                onChanged: (_) async {
                                  final repo = ref.read(taskRepositoryProvider);
                                  final prev = await repo.toggleTaskCompletion(
                                    t.id,
                                  );
                                  if (context.mounted && prev != null) {
                                    showUndoSnackBar(
                                      context,
                                      message: 'Xong "${t.title}" rồi!',
                                      onUndo: () =>
                                          repo.restoreTaskSnapshot(prev),
                                    );
                                  }
                                },
                              ),
                              title: Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: p.ink,
                                ),
                              ),
                              subtitle: t.scheduledStart != null
                                  ? Text(
                                      'Lúc ${AppDateUtils.formatTimeOfDay(AppDateUtils.fromEpochMsLocal(t.scheduledStart!))}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: p.inkMuted,
                                      ),
                                    )
                                  : null,
                              trailing: StampIconButton(
                                size: 36,
                                tooltip: 'Bắt đầu tập trung',
                                backgroundColor: p.pastelHoney,
                                iconColor: p.ink,
                                icon: Icons.play_arrow_rounded,
                                onPressed: () =>
                                    context.go('/timer?taskId=${t.id}'),
                              ),
                              onTap: () =>
                                  showTaskFormDialog(context, existing: t),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 7-day minutes chart
              StaggeredEntrance(
                delayMs: 250,
                child: BentoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Phút tập trung 7 ngày.',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: p.ink,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 170,
                        child: BarChart(
                          BarChartData(
                            maxY: (maxMinutes * 1.2).ceilToDouble(),
                            gridData: const FlGridData(show: false),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              topTitles: const AxisTitles(),
                              rightTitles: const AxisTitles(),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 34,
                                  getTitlesWidget: (v, _) => Text(
                                    v.round().toString(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: p.inkMuted,
                                    ),
                                  ),
                                ),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (value, meta) {
                                    final idx = value.toInt();
                                    if (idx < 0 || idx >= weekBars.length) {
                                      return const SizedBox.shrink();
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 5),
                                      child: Text(
                                        _vnWeekdayShort(weekBars[idx].dayLocal),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: idx == weekBars.length - 1
                                              ? FontWeight.w900
                                              : FontWeight.w700,
                                          color: idx == weekBars.length - 1
                                              ? p.nav
                                              : p.inkMuted,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            barGroups: [
                              for (var i = 0; i < weekBars.length; i++)
                                BarChartGroupData(
                                  x: i,
                                  barRods: [
                                    BarChartRodData(
                                      toY: weekBars[i].seconds / 60.0,
                                      width: 20,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(8),
                                      ),
                                      color: i == weekBars.length - 1
                                          ? p.accent
                                          : p.nav.withValues(alpha: 0.4),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Time by category
              StaggeredEntrance(
                delayMs: 280,
                child: BentoCard(
                  color: p.pastelSky,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Thời gian theo nhóm.',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: p.ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (categorySlices.isEmpty)
                        Text(
                          'Chưa có phiên tập trung nào hôm nay. Bấm "Tập trung" để bắt đầu nha!',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.inkMuted,
                          ),
                        )
                      else
                        for (final slice in categorySlices) ...[
                          Row(
                            children: [
                              Container(
                                width: 11,
                                height: 11,
                                decoration: BoxDecoration(
                                  color: parseHexColor(slice.colorHex),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: p.ink, width: 1),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  slice.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: p.ink,
                                  ),
                                ),
                              ),
                              Text(
                                AppDateUtils.formatDuration(slice.seconds),
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: p.ink,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(CozyRadii.pill),
                            child: LinearProgressIndicator(
                              value: trackedSec > 0
                                  ? (slice.seconds / trackedSec).clamp(0.0, 1.0)
                                  : 0,
                              minHeight: 8,
                              backgroundColor: p.card,
                              color: parseHexColor(slice.colorHex),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
