import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/cozy_palette.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/mochi_mascot.dart';
import '../../../shared/widgets/stamp_button.dart';
import '../../../shared/widgets/undo_snackbar.dart';
import '../../settings/data/settings_repository.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../data/time_entry_repository.dart';
import 'timer_controller.dart';

class TimerPage extends ConsumerStatefulWidget {
  const TimerPage({super.key, this.initialTaskId});

  final String? initialTaskId;

  @override
  ConsumerState<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends ConsumerState<TimerPage> {
  String? _lastAppliedTaskId;

  @override
  void initState() {
    super.initState();
    _syncInitialTask();
  }

  @override
  void didUpdateWidget(covariant TimerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTaskId != oldWidget.initialTaskId) {
      _syncInitialTask();
    }
  }

  void _syncInitialTask() {
    final taskId = widget.initialTaskId;
    if (taskId != null && taskId.isNotEmpty && taskId != _lastAppliedTaskId) {
      _lastAppliedTaskId = taskId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(timerControllerProvider.notifier).selectTask(taskId);
        }
      });
    }
  }

  Future<void> _showManualEntryDialog(List<Task> tasks) async {
    final minutesController = TextEditingController(text: '30');
    final notesController = TextEditingController();
    String? selectedTaskId = ref.read(timerControllerProvider).selectedTaskId;
    TimeEntryType entryType = TimeEntryType.stopwatch;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Ghi bù thời gian.'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: tasks.any((t) => t.id == selectedTaskId)
                      ? selectedTaskId
                      : null,
                  decoration: const InputDecoration(labelText: 'Công việc'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Tập trung tự do (không gắn việc)'),
                    ),
                    for (final t in tasks)
                      DropdownMenuItem<String?>(
                        value: t.id,
                        child: Text(t.title, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setDialogState(() => selectedTaskId = v),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<TimeEntryType>(
                        isExpanded: true,
                        initialValue: entryType,
                        decoration: const InputDecoration(labelText: 'Chế độ'),
                        items: [
                          for (final type in TimeEntryType.values)
                            DropdownMenuItem(
                              value: type,
                              child: Text(
                                type.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialogState(() => entryType = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: minutesController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Số phút'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú (tùy chọn)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Lưu lại'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      final mins = int.tryParse(minutesController.text.trim()) ?? 0;
      if (mins > 0) {
        final now = ref.read(clockProvider).nowEpochMs();
        await ref
            .read(timeEntryRepositoryProvider)
            .createEntry(
              taskId: selectedTaskId,
              entryType: entryType,
              startTimeUtc: now - mins * 60000,
              endTimeUtc: now,
              durationSeconds: mins * 60,
              isManual: true,
              notes: notesController.text,
            );
      }
    }
    minutesController.dispose();
    notesController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final timerState = ref.watch(timerControllerProvider);
    final controller = ref.read(timerControllerProvider.notifier);
    final prefs =
        ref.watch(appPreferencesProvider).value ?? const AppPreferences();
    final allTasks = ref.watch(tasksStreamProvider).value ?? const [];
    final openTasks = allTasks
        .where((t) => !TaskRepository.isClosed(t))
        .toList();
    final taskById = {for (final t in allTasks) t.id: t};
    final entries = ref.watch(timeEntriesStreamProvider).value ?? const [];

    final active = timerState.active;
    final activeMode = active?.mode ?? timerState.selectedMode;
    final elapsed = active?.elapsedSeconds(timerState.nowUtcMs) ?? 0;
    final remaining = active?.remainingSeconds(timerState.nowUtcMs);
    final idleTarget = switch (timerState.selectedMode) {
      TimeEntryType.stopwatch => 0,
      TimeEntryType.pomodoro => prefs.pomodoroFocusSec,
      TimeEntryType.shortBreak => prefs.shortBreakSec,
      TimeEntryType.longBreak => prefs.longBreakSec,
    };
    final displaySeconds = active != null ? (remaining ?? elapsed) : idleTarget;
    final progressValue = active != null
        ? (active.targetDurationSeconds != null
              ? active.progress(timerState.nowUtcMs)
              : 1.0)
        : 0.0;
    final suspiciouslyLong =
        active != null && active.isSuspiciouslyLong(timerState.nowUtcMs);

    final mascotMood = active == null
        ? (timerState.lastCompletedMessage != null
              ? MochiMood.celebrate
              : MochiMood.idle)
        : (active.isPaused || active.mode.isBreak
              ? MochiMood.sleepy
              : MochiMood.focus);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tập trung.'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StampIconButton(
              size: 38,
              tooltip: 'Ghi bù thời gian',
              backgroundColor: p.pastelHoney,
              icon: Icons.edit_calendar_outlined,
              onPressed: () => _showManualEntryDialog(openTasks),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 820;

            final timerPanel = BentoCard(
              color: activeMode.isBreak ? p.pastelSage : p.card,
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (timerState.lastCompletedMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: p.pastelSage,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.border, width: 1.4),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.celebration_rounded, color: p.nav),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Tuyệt vời! Đã lưu phiên vào nhật ký.',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: p.ink,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: controller.dismissMessage,
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (suspiciouslyLong) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.pastelPeach,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.danger, width: 1.5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Đồng hồ đã chạy ${AppDateUtils.formatDuration(elapsed)}. Bạn có quên tắt không?',
                            style: TextStyle(
                              color: p.ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              StampButton(
                                backgroundColor: p.accent,
                                foregroundColor: const Color(0xFF2B220B),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                onPressed: () => controller.stopAndSave(
                                  capDurationSeconds: 3600,
                                ),
                                child: const Text('Cắt còn 1 giờ & Lưu'),
                              ),
                              StampButton(
                                backgroundColor: p.card,
                                foregroundColor: p.ink,
                                borderColor: p.border,
                                shadowColor: p.shadowHard,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                onPressed: controller.discardActive,
                                child: const Text('Hủy phiên'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedButton<TimeEntryType>(
                      segments: [
                        for (final mode in TimeEntryType.values)
                          ButtonSegment(value: mode, label: Text(mode.label)),
                      ],
                      selected: {activeMode},
                      onSelectionChanged: active != null
                          ? null
                          : (sel) => controller.selectMode(sel.first),
                    ),
                  ),
                  const SizedBox(height: 18),
                  MochiMascot(size: 62, mood: mascotMood),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 210,
                    height: 210,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: active == null
                                ? 0
                                : (active.targetDurationSeconds == null
                                      ? null
                                      : progressValue),
                            strokeWidth: 12,
                            strokeCap: StrokeCap.round,
                            backgroundColor: p.paper,
                            color: activeMode.isBreak ? p.nav : p.accent,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppDateUtils.formatClockTimer(displaySeconds),
                              style: TextStyle(
                                fontSize: 38,
                                fontWeight: FontWeight.w900,
                                color: p.ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            Text(
                              active == null
                                  ? 'Sẵn sàng!'
                                  : (active.isPaused
                                        ? 'Đang tạm dừng'
                                        : (active.mode.isBreak
                                              ? 'Nghỉ ngơi nha'
                                              : 'Đang tập trung...')),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: p.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: DropdownButtonFormField<String?>(
                      isExpanded: true,
                      initialValue:
                          openTasks.any(
                            (t) =>
                                t.id ==
                                (active?.taskId ?? timerState.selectedTaskId),
                          )
                          ? (active?.taskId ?? timerState.selectedTaskId)
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Gắn với việc (tùy chọn)',
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Tập trung tự do (không gắn việc)'),
                        ),
                        for (final t in openTasks)
                          DropdownMenuItem<String?>(
                            value: t.id,
                            child: Text(
                              t.title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: controller.selectTask,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      if (active == null)
                        StampButton(
                          backgroundColor: p.accent,
                          foregroundColor: const Color(0xFF2B220B),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 13,
                          ),
                          onPressed: controller.start,
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.play_arrow_rounded, size: 22),
                              SizedBox(width: 4),
                              Text('Bắt đầu'),
                            ],
                          ),
                        )
                      else ...[
                        if (active.isPaused)
                          StampButton(
                            backgroundColor: p.accent,
                            foregroundColor: const Color(0xFF2B220B),
                            onPressed: controller.resume,
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.play_arrow_rounded),
                                SizedBox(width: 4),
                                Text('Tiếp tục'),
                              ],
                            ),
                          )
                        else
                          StampButton(
                            backgroundColor: p.pastelHoney,
                            foregroundColor: p.ink,
                            borderColor: p.border,
                            shadowColor: p.shadowHard,
                            onPressed: controller.pause,
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.pause_rounded),
                                SizedBox(width: 4),
                                Text('Tạm dừng'),
                              ],
                            ),
                          ),
                        StampButton(
                          onPressed: controller.stopAndSave,
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.stop_rounded),
                              SizedBox(width: 4),
                              Text('Dừng & Lưu'),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: controller.discardActive,
                          child: Text(
                            'Bỏ phiên',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: p.danger,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            );

            Widget buildHistoryList({required bool shrinkWrap}) {
              if (entries.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: EmptyState(
                    icon: Icons.timer_off_outlined,
                    mood: MochiMood.peek,
                    title: 'Chưa có phiên nào được lưu',
                    subtitle: 'Bấm Bắt đầu hoặc nút ghi bù ở góc trên nha!',
                  ),
                );
              }
              return ListView.separated(
                shrinkWrap: shrinkWrap,
                physics: shrinkWrap
                    ? const NeverScrollableScrollPhysics()
                    : null,
                itemCount: entries.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  final taskTitle = entry.taskId != null
                      ? (taskById[entry.taskId]?.title ?? 'Việc đã xóa')
                      : 'Tập trung tự do';
                  final startLocal = AppDateUtils.fromEpochMsLocal(
                    entry.startTimeUtc,
                  );
                  final type = TimeEntryType.fromValue(entry.entryType);
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: type.isBreak
                          ? p.pastelSage
                          : p.pastelHoney,
                      child: Icon(
                        type.isBreak
                            ? Icons.coffee_outlined
                            : Icons.bolt_rounded,
                        color: p.ink,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      taskTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                    subtitle: Text(
                      '${type.label} • ${AppDateUtils.formatShortDate(startLocal)} '
                      '${AppDateUtils.formatTimeOfDay(startLocal)}'
                      '${entry.isManual ? ' • Ghi bù' : ''}',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: p.inkMuted,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppDateUtils.formatDuration(
                            entry.durationSeconds ?? 0,
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: p.ink,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Xóa phiên',
                          icon: Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: p.inkMuted,
                          ),
                          onPressed: () async {
                            final repo = ref.read(timeEntryRepositoryProvider);
                            await repo.softDeleteEntry(entry.id);
                            if (context.mounted) {
                              showUndoSnackBar(
                                context,
                                message: 'Đã xóa phiên tập trung',
                                onUndo: () => repo.restoreEntry(entry.id),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  );
                },
              );
            }

            final historyCardHeader = Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Text(
                'Nhật ký phiên. (${entries.length})',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: p.ink,
                ),
              ),
            );

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 5,
                    child: SingleChildScrollView(child: timerPanel),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 4,
                    child: BentoCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          historyCardHeader,
                          const Divider(height: 1),
                          Expanded(child: buildHistoryList(shrinkWrap: false)),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 76),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  timerPanel,
                  const SizedBox(height: 14),
                  BentoCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        historyCardHeader,
                        const Divider(height: 1),
                        buildHistoryList(shrinkWrap: true),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
