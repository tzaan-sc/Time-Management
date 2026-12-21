// table_calendar 3.3.0 still renders legacy Material InkWell internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy_material;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/seed_data.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/date_utils.dart';
import '../../settings/data/settings_repository.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/presentation/task_form_dialog.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../../timer/presentation/timer_controller.dart';
import '../domain/timeline_math.dart';

class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  static const double _hourHeight = 64;
  late DateTime _selectedDay;
  late DateTime _focusedDay;
  bool _showActualOverlay = true;
  bool _showFull24h = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider).nowLocal();
    _selectedDay = DateTime(now.year, now.month, now.day);
    _focusedDay = _selectedDay;
  }

  void _shiftDay(int delta) {
    setState(() {
      _selectedDay = DateTime(
        _selectedDay.year,
        _selectedDay.month,
        _selectedDay.day + delta,
      );
      _focusedDay = _selectedDay;
    });
  }

  Future<void> _scheduleTaskAtHour(Task task, int hour) async {
    final startLocal = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
      hour,
    );
    final durationSec =
        task.estimatedSeconds ??
        (task.scheduledStart != null && task.scheduledEnd != null
            ? ((task.scheduledEnd! - task.scheduledStart!) ~/ 1000)
            : 3600);
    final clampedSec = durationSec.clamp(900, 8 * 3600);
    final startMs = startLocal.toUtc().millisecondsSinceEpoch;
    final endMs = startLocal
        .add(Duration(seconds: clampedSec))
        .toUtc()
        .millisecondsSinceEpoch;
    await ref
        .read(taskRepositoryProvider)
        .scheduleTaskBlock(id: task.id, startMs: startMs, endMs: endMs);
  }

  @override
  Widget build(BuildContext context) {
    final allTasks = ref.watch(tasksStreamProvider).value ?? const [];
    final allEntries = ref.watch(timeEntriesStreamProvider).value ?? const [];
    final categoryMap = ref.watch(categoryMapProvider);
    final prefs =
        ref.watch(appPreferencesProvider).value ?? const AppPreferences();
    final scheme = Theme.of(context).colorScheme;

    final startHour = _showFull24h ? 0 : prefs.workdayStartHour.clamp(0, 20);
    final endHour = _showFull24h
        ? 24
        : prefs.workdayEndHour.clamp(startHour + 2, 24);
    final totalHours = endHour - startHour;

    final dayBlocks = TimelineMath.blocksForLocalDay(allTasks, _selectedDay);
    final dueOnly = TimelineMath.dueOnlyForLocalDay(allTasks, _selectedDay);
    final dayEntries = TimelineMath.entriesForLocalDay(
      allEntries,
      _selectedDay,
    );
    final unscheduled = allTasks
        .where((t) => !TaskRepository.isClosed(t) && t.scheduledStart == null)
        .toList();
    final overlappingIds = TimelineMath.detectOverlappingTaskIds(dayBlocks);
    final plannedSec = TimelineMath.totalScheduledSeconds(dayBlocks);
    final budgetSec = prefs.dailyBudgetSec;
    final overloaded = TimelineMath.isOverloaded(plannedSec, budgetSec);
    final eventKeys = TimelineMath.dateKeysWithTasks(allTasks);

    final dayStartLocal = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
      startHour,
    );
    final timelineHeight = totalHours * _hourHeight;

    final sidebarPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(8),
            // table_calendar 3.3 uses package:flutter/material.dart InkWell.
            child: legacy_material.Material(
              type: legacy_material.MaterialType.transparency,
              child: TableCalendar<String>(
                firstDay: DateTime(2020),
                lastDay: DateTime(2035),
                focusedDay: _focusedDay,
                selectedDayPredicate: (day) =>
                    AppDateUtils.isSameLocalDay(day, _selectedDay),
                onDaySelected: (selected, focused) {
                  setState(() {
                    _selectedDay = DateTime(
                      selected.year,
                      selected.month,
                      selected.day,
                    );
                    _focusedDay = focused;
                  });
                },
                headerStyle: const HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                ),
                eventLoader: (day) =>
                    eventKeys.contains(AppDateUtils.localDateKey(day))
                    ? const ['task']
                    : const [],
                calendarStyle: CalendarStyle(
                  todayDecoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  todayTextStyle: TextStyle(color: scheme.onPrimaryContainer),
                  selectedDecoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                  ),
                  markerDecoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                  child: Text(
                    'Unscheduled (${unscheduled.length})',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: unscheduled.isEmpty
                      ? Center(
                          child: Text(
                            'All open tasks are scheduled.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(8),
                          itemCount: unscheduled.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (context, index) {
                            final t = unscheduled[index];
                            final tile = Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      t.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Schedule at 09:00',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      Icons.add_circle_outline,
                                      size: 18,
                                    ),
                                    onPressed: () => _scheduleTaskAtHour(t, 9),
                                  ),
                                ],
                              ),
                            );
                            return Draggable<Task>(
                              data: t,
                              feedback: Material(
                                elevation: 4,
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(width: 220, child: tile),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.4,
                                child: tile,
                              ),
                              child: tile,
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final timelinePanel = Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Previous day',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: () => _shiftDay(-1),
                        ),
                        Flexible(
                          child: Text(
                            AppDateUtils.formatFullDayHeader(_selectedDay),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next day',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.chevron_right_rounded),
                          onPressed: () => _shiftDay(1),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () {
                            final now = ref.read(clockProvider).nowLocal();
                            setState(() {
                              _selectedDay = DateTime(
                                now.year,
                                now.month,
                                now.day,
                              );
                              _focusedDay = _selectedDay;
                            });
                          },
                          child: const Text('Today'),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilterChip(
                          label: const Text('Actual overlay'),
                          selected: _showActualOverlay,
                          onSelected: (v) =>
                              setState(() => _showActualOverlay = v),
                        ),
                        FilterChip(
                          label: const Text('24h'),
                          selected: _showFull24h,
                          onSelected: (v) => setState(() => _showFull24h = v),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Daily capacity bar (Sunsama-inspired)
                Row(
                  children: [
                    Text(
                      'Planned ${AppDateUtils.formatDuration(plannedSec)} / ${AppDateUtils.formatDuration(budgetSec)}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: overloaded
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: TimelineMath.capacityRatio(
                          plannedSec,
                          budgetSec,
                        ).clamp(0.0, 1.0),
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(4),
                        color: overloaded ? scheme.error : scheme.primary,
                      ),
                    ),
                  ],
                ),
                if (overlappingIds.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${overlappingIds.length} overlapping blocks — review times manually (your schedule is never auto-shifted).',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (dueOnly.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Due today:',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      for (final t in dueOnly)
                        ActionChip(
                          avatar: const Icon(Icons.event_outlined, size: 14),
                          label: Text(t.title),
                          onPressed: () =>
                              showTaskFormDialog(context, existing: t),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SizedBox(
                height: timelineHeight,
                child: Stack(
                  children: [
                    // Hourly drop slots
                    Column(
                      children: [
                        for (var h = startHour; h < endHour; h++)
                          DragTarget<Task>(
                            onAcceptWithDetails: (details) =>
                                _scheduleTaskAtHour(details.data, h),
                            builder: (context, candidate, _) {
                              final highlighted = candidate.isNotEmpty;
                              return InkWell(
                                onTap: () {
                                  final start = DateTime(
                                    _selectedDay.year,
                                    _selectedDay.month,
                                    _selectedDay.day,
                                    h,
                                  );
                                  showTaskFormDialog(
                                    context,
                                    initialScheduledStartMs: start
                                        .toUtc()
                                        .millisecondsSinceEpoch,
                                    initialScheduledEndMs: start
                                        .add(const Duration(hours: 1))
                                        .toUtc()
                                        .millisecondsSinceEpoch,
                                  );
                                },
                                child: Container(
                                  height: _hourHeight,
                                  decoration: BoxDecoration(
                                    color: highlighted
                                        ? scheme.primaryContainer.withValues(
                                            alpha: 0.4,
                                          )
                                        : null,
                                    border: Border(
                                      top: BorderSide(
                                        color: scheme.outlineVariant,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: 56,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            top: 4,
                                            right: 8,
                                          ),
                                          child: Text(
                                            '${h.toString().padLeft(2, '0')}:00',
                                            textAlign: TextAlign.right,
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                ),
                                          ),
                                        ),
                                      ),
                                      const Expanded(child: SizedBox()),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),

                    // Scheduled task blocks
                    for (final task in dayBlocks)
                      _buildTaskBlock(
                        context,
                        task: task,
                        dayStartLocal: dayStartLocal,
                        timelineHeight: timelineHeight,
                        color:
                            task.categoryId != null &&
                                categoryMap[task.categoryId] != null
                            ? parseHexColor(
                                categoryMap[task.categoryId]!.colorHex,
                              )
                            : scheme.primary,
                        isOverlapping: overlappingIds.contains(task.id),
                      ),

                    // Actual tracked TimeEntries overlay
                    if (_showActualOverlay)
                      for (final entry in dayEntries)
                        _buildActualEntryOverlay(
                          entry: entry,
                          dayStartLocal: dayStartLocal,
                          timelineHeight: timelineHeight,
                        ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    Future<void> openMonthPickerSheet() {
      return showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheetCtx) => Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          // table_calendar 3.3 uses package:flutter/material.dart InkWell.
          child: legacy_material.Material(
            type: legacy_material.MaterialType.transparency,
            child: TableCalendar<String>(
              firstDay: DateTime(2020),
              lastDay: DateTime(2035),
              focusedDay: _focusedDay,
              selectedDayPredicate: (day) =>
                  AppDateUtils.isSameLocalDay(day, _selectedDay),
              onDaySelected: (selected, focused) {
                setState(() {
                  _selectedDay = DateTime(
                    selected.year,
                    selected.month,
                    selected.day,
                  );
                  _focusedDay = focused;
                });
                Navigator.of(sheetCtx).pop();
              },
              headerStyle: const HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
              ),
              eventLoader: (day) =>
                  eventKeys.contains(AppDateUtils.localDateKey(day))
                  ? const ['task']
                  : const [],
            ),
          ),
        ),
      );
    }

    Future<void> openUnscheduledSheet() {
      return showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheetCtx) => SafeArea(
          child: SizedBox(
            height: 380,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Text(
                    'Unscheduled (${unscheduled.length}) — tap to schedule today',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: unscheduled.isEmpty
                      ? const Center(
                          child: Text('All open tasks are scheduled.'),
                        )
                      : ListView.separated(
                          itemCount: unscheduled.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, idx) {
                            final t = unscheduled[idx];
                            return ListTile(
                              title: Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(
                                Icons.schedule_send_rounded,
                                size: 20,
                              ),
                              onTap: () async {
                                Navigator.of(sheetCtx).pop();
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: const TimeOfDay(
                                    hour: 9,
                                    minute: 0,
                                  ),
                                );
                                if (picked != null && mounted) {
                                  final startLocal = DateTime(
                                    _selectedDay.year,
                                    _selectedDay.month,
                                    _selectedDay.day,
                                    picked.hour,
                                    picked.minute,
                                  );
                                  final durSec = (t.estimatedSeconds ?? 3600)
                                      .clamp(900, 8 * 3600);
                                  await ref
                                      .read(taskRepositoryProvider)
                                      .scheduleTaskBlock(
                                        id: t.id,
                                        startMs: startLocal
                                            .toUtc()
                                            .millisecondsSinceEpoch,
                                        endMs: startLocal
                                            .add(Duration(seconds: durSec))
                                            .toUtc()
                                            .millisecondsSinceEpoch,
                                      );
                                }
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final isWideScreen = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Timeline'),
        actions: [
          if (!isWideScreen) ...[
            IconButton(
              tooltip: 'Pick date',
              icon: const Icon(Icons.calendar_month_outlined),
              onPressed: openMonthPickerSheet,
            ),
            IconButton(
              tooltip: 'Unscheduled tasks',
              icon: Badge.count(
                count: unscheduled.length,
                isLabelVisible: unscheduled.isNotEmpty,
                child: const Icon(Icons.inbox_outlined),
              ),
              onPressed: openUnscheduledSheet,
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: isWideScreen
                ? FilledButton.icon(
                    onPressed: () {
                      final start = DateTime(
                        _selectedDay.year,
                        _selectedDay.month,
                        _selectedDay.day,
                        9,
                      );
                      showTaskFormDialog(
                        context,
                        initialScheduledStartMs: start
                            .toUtc()
                            .millisecondsSinceEpoch,
                        initialScheduledEndMs: start
                            .add(const Duration(hours: 1))
                            .toUtc()
                            .millisecondsSinceEpoch,
                      );
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add block'),
                  )
                : IconButton.filled(
                    tooltip: 'Add block',
                    icon: const Icon(Icons.add, size: 20),
                    onPressed: () {
                      final start = DateTime(
                        _selectedDay.year,
                        _selectedDay.month,
                        _selectedDay.day,
                        9,
                      );
                      showTaskFormDialog(
                        context,
                        initialScheduledStartMs: start
                            .toUtc()
                            .millisecondsSinceEpoch,
                        initialScheduledEndMs: start
                            .add(const Duration(hours: 1))
                            .toUtc()
                            .millisecondsSinceEpoch,
                      );
                    },
                  ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: isWideScreen
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 310, child: sidebarPanel),
                  const SizedBox(width: 16),
                  Expanded(child: timelinePanel),
                ],
              )
            : timelinePanel,
      ),
    );
  }

  Widget _buildTaskBlock(
    BuildContext context, {
    required Task task,
    required DateTime dayStartLocal,
    required double timelineHeight,
    required Color color,
    required bool isOverlapping,
  }) {
    final startLocal = AppDateUtils.fromEpochMsLocal(task.scheduledStart!);
    final endLocal = AppDateUtils.fromEpochMsLocal(task.scheduledEnd!);
    final startMins = startLocal.difference(dayStartLocal).inMinutes;
    final durationMins = endLocal.difference(startLocal).inMinutes;
    final top = (startMins / 60.0) * _hourHeight;
    final rawHeight = (durationMins / 60.0) * _hourHeight;
    if (top + rawHeight <= 0 || top >= timelineHeight) {
      return const SizedBox.shrink();
    }
    final clampedTop = top.clamp(0.0, timelineHeight - 28);
    final height = rawHeight.clamp(28.0, timelineHeight - clampedTop);

    final blockContent = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isOverlapping ? Theme.of(context).colorScheme.error : color,
          width: isOverlapping ? 1.8 : 1.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (height >= 40)
                  Text(
                    '${AppDateUtils.formatTimeOfDay(startLocal)} – ${AppDateUtils.formatTimeOfDay(endLocal)}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
          ),
          if (isOverlapping)
            Icon(
              Icons.warning_amber_rounded,
              size: 16,
              color: Theme.of(context).colorScheme.error,
            ),
          IconButton(
            tooltip: 'Unschedule',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 15),
            onPressed: () =>
                ref.read(taskRepositoryProvider).unscheduleTask(task.id),
          ),
        ],
      ),
    );

    return Positioned(
      left: 64,
      right: 18,
      top: clampedTop,
      child: Draggable<Task>(
        data: task,
        feedback: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(width: 280, child: blockContent),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: blockContent),
        child: GestureDetector(
          onTap: () => showTaskFormDialog(context, existing: task),
          child: blockContent,
        ),
      ),
    );
  }

  Widget _buildActualEntryOverlay({
    required TimeEntry entry,
    required DateTime dayStartLocal,
    required double timelineHeight,
  }) {
    final startLocal = AppDateUtils.fromEpochMsLocal(entry.startTimeUtc);
    final durSec = entry.durationSeconds ?? 0;
    if (durSec <= 0) return const SizedBox.shrink();
    final startMins = startLocal.difference(dayStartLocal).inMinutes;
    final top = (startMins / 60.0) * _hourHeight;
    final height = ((durSec / 60.0) / 60.0) * _hourHeight;
    if (top + height <= 0 || top >= timelineHeight) {
      return const SizedBox.shrink();
    }
    final clampedTop = top.clamp(0.0, timelineHeight - 6);
    final clampedHeight = height.clamp(6.0, timelineHeight - clampedTop);

    return Positioned(
      right: 4,
      top: clampedTop,
      width: 10,
      height: clampedHeight,
      child: Tooltip(
        message: 'Actual: ${AppDateUtils.formatDuration(durSec)}',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF10B981).withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}
