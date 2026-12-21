import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/seed_data.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/undo_snackbar.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/presentation/task_form_dialog.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../../timer/presentation/timer_controller.dart';
import '../domain/daily_stats.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nowLocal = ref.watch(clockProvider).nowLocal();
    final tasks = ref.watch(tasksStreamProvider).value ?? const [];
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];
    final entries = ref.watch(timeEntriesStreamProvider).value ?? const [];
    final timerState = ref.watch(timerControllerProvider);
    final scheme = Theme.of(context).colorScheme;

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
      appBar: AppBar(
        title: Text('Today — ${AppDateUtils.formatFullDayHeader(nowLocal)}'),
        actions: [
          TextButton.icon(
            onPressed: () => context.go('/calendar'),
            icon: const Icon(Icons.calendar_view_day_outlined, size: 18),
            label: const Text('Timeline'),
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => showTaskFormDialog(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New task'),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Active focus banner
            if (activeTimer != null) ...[
              Card(
                color: scheme.primaryContainer.withValues(alpha: 0.55),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.bolt_rounded, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${activeTimer.mode.label} ${activeTimer.isPaused ? "paused" : "running"} • '
                          '${AppDateUtils.formatClockTimer(activeTimer.remainingSeconds(timerState.nowUtcMs) ?? activeTimer.elapsedSeconds(timerState.nowUtcMs))}',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      FilledButton.tonal(
                        onPressed: () => context.go('/timer'),
                        child: const Text('Open timer'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // KPI row
            LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 680;
                final cards = [
                  _KpiCard(
                    icon: Icons.timer_outlined,
                    label: 'Tracked today',
                    value: AppDateUtils.formatDuration(trackedSec),
                    color: scheme.primary,
                  ),
                  _KpiCard(
                    icon: Icons.check_circle_outline_rounded,
                    label: 'Completed / Planned',
                    value:
                        '${completion.completed}/${completion.planned} (${completion.percent}%)',
                    color: const Color(0xFF10B981),
                  ),
                  _KpiCard(
                    icon: Icons.bolt_rounded,
                    label: 'Focus sessions',
                    value: '$sessionsCount',
                    color: const Color(0xFFF59E0B),
                  ),
                ];
                if (narrow) {
                  return Column(
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        cards[i],
                        if (i < cards.length - 1) const SizedBox(height: 10),
                      ],
                    ],
                  );
                }
                return Row(
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      Expanded(child: cards[i]),
                      if (i < cards.length - 1) const SizedBox(width: 12),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 16),

            // Main grid: Today's tasks + Charts
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 900;
                final todayTasksCard = Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                "Today's Tasks (${todayOpenTasks.length})",
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                ref
                                    .read(taskFilterProvider.notifier)
                                    .setView(TaskView.today);
                                context.go('/tasks');
                              },
                              child: const Text('View all'),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      if (todayOpenTasks.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: EmptyState(
                            icon: Icons.wb_sunny_outlined,
                            title: 'Clear schedule today',
                            subtitle: 'Pick tasks from Inbox or add a time block to get started.',
                            action: FilledButton.tonal(
                              onPressed: () => context.go('/tasks'),
                              child: const Text('Open Inbox'),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: todayOpenTasks.take(8).length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final t = todayOpenTasks[index];
                            return ListTile(
                              leading: Checkbox(
                                value: t.status == TaskStatus.completed.value,
                                onChanged: (_) async {
                                  final repo = ref.read(taskRepositoryProvider);
                                  final prev = await repo.toggleTaskCompletion(
                                    t.id,
                                  );
                                  if (context.mounted && prev != null) {
                                    showUndoSnackBar(
                                      context,
                                      message: 'Completed "${t.title}"',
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
                              ),
                              subtitle: t.scheduledStart != null
                                  ? Text(
                                      AppDateUtils.formatTimeOfDay(
                                        AppDateUtils.fromEpochMsLocal(
                                          t.scheduledStart!,
                                        ),
                                      ),
                                    )
                                  : null,
                              trailing: IconButton(
                                tooltip: 'Start focus timer',
                                icon: Icon(
                                  Icons.play_circle_outline_rounded,
                                  color: scheme.primary,
                                ),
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
                );

                final chartsColumn = Column(
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Last 7 Days (minutes)',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 180,
                              child: BarChart(
                                BarChartData(
                                  maxY: (maxMinutes * 1.2).ceilToDouble(),
                                  gridData: const FlGridData(show: false),
                                  borderData: FlBorderData(show: false),
                                  titlesData: FlTitlesData(
                                    topTitles: const AxisTitles(),
                                    rightTitles: const AxisTitles(),
                                    leftTitles: const AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        reservedSize: 36,
                                      ),
                                    ),
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        getTitlesWidget: (value, meta) {
                                          final idx = value.toInt();
                                          if (idx < 0 ||
                                              idx >= weekBars.length) {
                                            return const SizedBox.shrink();
                                          }
                                          return Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            child: Text(
                                              DateFormat(
                                                'E',
                                              ).format(weekBars[idx].dayLocal),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall,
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
                                            width: 18,
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                  top: Radius.circular(6),
                                                ),
                                            color: i == weekBars.length - 1
                                                ? scheme.primary
                                                : scheme.primaryContainer,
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
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Time by Category (Today)',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 12),
                            if (categorySlices.isEmpty)
                              Text(
                                'No focus time recorded today yet.',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              )
                            else
                              for (final slice in categorySlices) ...[
                                Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: parseHexColor(slice.colorHex),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(slice.name)),
                                    Text(
                                      AppDateUtils.formatDuration(
                                        slice.seconds,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: trackedSec > 0
                                      ? (slice.seconds / trackedSec).clamp(
                                          0.0,
                                          1.0,
                                        )
                                      : 0,
                                  minHeight: 6,
                                  borderRadius: BorderRadius.circular(4),
                                  color: parseHexColor(slice.colorHex),
                                ),
                                const SizedBox(height: 10),
                              ],
                          ],
                        ),
                      ),
                    ),
                  ],
                );

                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: todayTasksCard),
                      const SizedBox(width: 16),
                      Expanded(flex: 5, child: chartsColumn),
                    ],
                  );
                }
                return Column(
                  children: [
                    todayTasksCard,
                    const SizedBox(height: 16),
                    chartsColumn,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.14),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
