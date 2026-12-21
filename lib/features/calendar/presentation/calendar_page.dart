// table_calendar 3.3.0 still renders legacy Material InkWell internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy_material;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/seed_data.dart';
import '../../../core/theme/cozy_palette.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/stamp_button.dart';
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

  String _vnDayHeader(DateTime d) {
    final wd = switch (d.weekday) {
      DateTime.monday => 'Thứ 2',
      DateTime.tuesday => 'Thứ 3',
      DateTime.wednesday => 'Thứ 4',
      DateTime.thursday => 'Thứ 5',
      DateTime.friday => 'Thứ 6',
      DateTime.saturday => 'Thứ 7',
      _ => 'CN',
    };
    return '$wd, ${d.day}/${d.month}';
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
    final p = context.cozy;
    final allTasks = ref.watch(tasksStreamProvider).value ?? const [];
    final allEntries = ref.watch(timeEntriesStreamProvider).value ?? const [];
    final categoryMap = ref.watch(categoryMapProvider);
    final prefs =
        ref.watch(appPreferencesProvider).value ?? const AppPreferences();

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
    final isWideScreen = MediaQuery.sizeOf(context).width >= 900;

    Widget buildMiniCalendar({VoidCallback? onPicked}) {
      // table_calendar 3.3 uses package:flutter/material.dart InkWell.
      return legacy_material.Material(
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
            onPicked?.call();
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
            defaultTextStyle: TextStyle(color: p.ink),
            weekendTextStyle: TextStyle(color: p.inkMuted),
            todayDecoration: BoxDecoration(
              color: p.pastelHoney,
              shape: BoxShape.circle,
            ),
            todayTextStyle: TextStyle(
              color: p.ink,
              fontWeight: FontWeight.w800,
            ),
            selectedDecoration: BoxDecoration(
              color: p.nav,
              shape: BoxShape.circle,
            ),
            selectedTextStyle: TextStyle(
              color: p.navOn,
              fontWeight: FontWeight.w900,
            ),
            markerDecoration: BoxDecoration(
              color: p.accent,
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
    }

    final sidebarPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BentoCard(padding: const EdgeInsets.all(8), child: buildMiniCalendar()),
        const SizedBox(height: 12),
        Expanded(
          child: BentoCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                  child: Text(
                    'Chưa xếp giờ (${unscheduled.length})',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: p.ink,
                    ),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: unscheduled.isEmpty
                      ? Center(
                          child: Text(
                            'Mọi việc đều đã xếp giờ rồi!',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: p.inkMuted,
                            ),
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
                                color: p.paper,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: p.border, width: 1.3),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      t.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.ink,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Xếp vào 09:00',
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      Icons.add_circle_outline,
                                      size: 18,
                                      color: p.nav,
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
                                borderRadius: BorderRadius.circular(12),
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

    final timelinePanel = BentoCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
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
                          tooltip: 'Ngày trước',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: () => _shiftDay(-1),
                        ),
                        Flexible(
                          child: Text(
                            _vnDayHeader(_selectedDay),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: p.ink,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Ngày sau',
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
                          child: const Text('Hôm nay'),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        FilterChip(
                          label: const Text('Thực tế'),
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
                Row(
                  children: [
                    Text(
                      'Đã xếp ${AppDateUtils.formatDuration(plannedSec)} / ${AppDateUtils.formatDuration(budgetSec)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: overloaded ? p.danger : p.inkMuted,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(CozyRadii.pill),
                        child: LinearProgressIndicator(
                          value: TimelineMath.capacityRatio(
                            plannedSec,
                            budgetSec,
                          ).clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: p.paper,
                          color: overloaded ? p.danger : p.nav,
                        ),
                      ),
                    ),
                  ],
                ),
                if (overlappingIds.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Có ${overlappingIds.length} khung giờ chồng nhau — bạn tự chỉnh lại cho thoải mái nhé.',
                    style: TextStyle(
                      fontSize: 12,
                      color: p.danger,
                      fontWeight: FontWeight.w700,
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
                        'Hạn hôm nay:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: p.inkMuted,
                        ),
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
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
              child: SizedBox(
                height: timelineHeight,
                child: Stack(
                  children: [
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
                                        ? p.pastelHoney.withValues(alpha: 0.7)
                                        : null,
                                    border: Border(
                                      top: BorderSide(color: p.border),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: 52,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            top: 4,
                                            right: 8,
                                          ),
                                          child: Text(
                                            '${h.toString().padLeft(2, '0')}:00',
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: p.inkMuted,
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
                            : p.nav,
                        isOverlapping: overlappingIds.contains(task.id),
                      ),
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
          child: buildMiniCalendar(onPicked: () => Navigator.pop(sheetCtx)),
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
                    'Chưa xếp giờ (${unscheduled.length}) — chạm để chọn giờ',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: p.ink,
                    ),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: unscheduled.isEmpty
                      ? const Center(
                          child: Text('Mọi việc đều đã xếp giờ rồi!'),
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
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: p.ink,
                                ),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch ngày.'),
        actions: [
          if (!isWideScreen) ...[
            StampIconButton(
              size: 38,
              tooltip: 'Chọn ngày',
              icon: Icons.calendar_month_outlined,
              onPressed: openMonthPickerSheet,
            ),
            const SizedBox(width: 6),
            Badge.count(
              count: unscheduled.length,
              isLabelVisible: unscheduled.isNotEmpty,
              child: StampIconButton(
                size: 38,
                tooltip: 'Việc chưa xếp giờ',
                backgroundColor: p.pastelHoney,
                icon: Icons.inbox_outlined,
                onPressed: openUnscheduledSheet,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StampIconButton(
              size: 38,
              tooltip: 'Thêm khung giờ',
              backgroundColor: p.nav,
              iconColor: p.navOn,
              icon: Icons.add_rounded,
              onPressed: () {
                final start = DateTime(
                  _selectedDay.year,
                  _selectedDay.month,
                  _selectedDay.day,
                  9,
                );
                showTaskFormDialog(
                  context,
                  initialScheduledStartMs: start.toUtc().millisecondsSinceEpoch,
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
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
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
    final p = context.cozy;
    final startLocal = AppDateUtils.fromEpochMsLocal(task.scheduledStart!);
    final endLocal = AppDateUtils.fromEpochMsLocal(task.scheduledEnd!);
    final startMins = startLocal.difference(dayStartLocal).inMinutes;
    final durationMins = endLocal.difference(startLocal).inMinutes;
    final top = (startMins / 60.0) * _hourHeight;
    final rawHeight = (durationMins / 60.0) * _hourHeight;
    if (top + rawHeight <= 0 || top >= timelineHeight) {
      return const SizedBox.shrink();
    }
    final clampedTop = top.clamp(0.0, timelineHeight - 30);
    final height = rawHeight.clamp(30.0, timelineHeight - clampedTop);

    final blockContent = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOverlapping ? p.danger : color,
          width: isOverlapping ? 2.0 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: p.shadowHard,
            offset: const Offset(0, 2),
            blurRadius: 0,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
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
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                if (height >= 40)
                  Text(
                    '${AppDateUtils.formatTimeOfDay(startLocal)} – ${AppDateUtils.formatTimeOfDay(endLocal)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: p.inkMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (isOverlapping)
            Icon(Icons.warning_amber_rounded, size: 16, color: p.danger),
          IconButton(
            tooltip: 'Bỏ khỏi lịch',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 15),
            onPressed: () =>
                ref.read(taskRepositoryProvider).unscheduleTask(task.id),
          ),
        ],
      ),
    );

    return Positioned(
      left: 58,
      right: 18,
      top: clampedTop,
      child: Draggable<Task>(
        data: task,
        feedback: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(width: 260, child: blockContent),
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
    final p = context.cozy;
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
        message: 'Thực tế: ${AppDateUtils.formatDuration(durSec)}',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.accent,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: p.ink, width: 1),
          ),
        ),
      ),
    );
  }
}
