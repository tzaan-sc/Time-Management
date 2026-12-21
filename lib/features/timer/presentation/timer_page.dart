import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/empty_state.dart';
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
          title: const Text('Log Manual Time'),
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
                  decoration: const InputDecoration(labelText: 'Task'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Quick Focus (no task)'),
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
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: [
                          for (final type in TimeEntryType.values)
                            DropdownMenuItem(
                              value: type,
                              child: Text(type.label),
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
                        decoration: const InputDecoration(labelText: 'Minutes'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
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
    final scheme = Theme.of(context).colorScheme;

    final active = timerState.active;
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Focus Timer'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => _showManualEntryDialog(openTasks),
              icon: const Icon(Icons.edit_calendar_outlined, size: 18),
              label: const Text('Manual entry'),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 820;
            final timerPanel = Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (timerState.lastCompletedMessage != null) ...[
                      MaterialBanner(
                        content: Text(timerState.lastCompletedMessage!),
                        actions: [
                          TextButton(
                            onPressed: controller.dismissMessage,
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (suspiciouslyLong) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Running for ${AppDateUtils.formatDuration(elapsed)}. Did you leave the timer running?',
                              style: TextStyle(
                                color: scheme.onErrorContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                FilledButton.tonal(
                                  onPressed: () => controller.stopAndSave(
                                    capDurationSeconds: 3600,
                                  ),
                                  child: const Text('Cap to 1h & Save'),
                                ),
                                OutlinedButton(
                                  onPressed: controller.discardActive,
                                  child: const Text('Discard'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SegmentedButton<TimeEntryType>(
                        segments: [
                          for (final mode in TimeEntryType.values)
                            ButtonSegment(value: mode, label: Text(mode.label)),
                        ],
                        selected: {active?.mode ?? timerState.selectedMode},
                        onSelectionChanged: active != null
                            ? null
                            : (sel) => controller.selectMode(sel.first),
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: 220,
                      height: 220,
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
                              strokeWidth: 10,
                              backgroundColor: scheme.surfaceContainerHighest,
                              color:
                                  (active?.mode ?? timerState.selectedMode)
                                      .isBreak
                                  ? const Color(0xFF10B981)
                                  : scheme.primary,
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                AppDateUtils.formatClockTimer(displaySeconds),
                                style: Theme.of(context).textTheme.displaySmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                active == null
                                    ? 'Ready'
                                    : (active.isPaused ? 'Paused' : 'Focusing'),
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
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
                          labelText: 'Linked task',
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Quick Focus (no task)'),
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
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        if (active == null)
                          FilledButton.icon(
                            onPressed: controller.start,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Start'),
                          )
                        else ...[
                          if (active.isPaused)
                            FilledButton.icon(
                              onPressed: controller.resume,
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('Resume'),
                            )
                          else
                            FilledButton.tonalIcon(
                              onPressed: controller.pause,
                              icon: const Icon(Icons.pause_rounded),
                              label: const Text('Pause'),
                            ),
                          FilledButton.icon(
                            onPressed: controller.stopAndSave,
                            icon: const Icon(Icons.stop_rounded),
                            label: const Text('Stop & Save'),
                          ),
                          TextButton(
                            onPressed: controller.discardActive,
                            child: const Text('Discard'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            );

            Widget buildHistoryList({required bool shrinkWrap}) {
              if (entries.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: EmptyState(
                    icon: Icons.timer_off_outlined,
                    title: 'No sessions recorded yet',
                    subtitle: 'Start a focus session or log a manual entry.',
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
                      ? (taskById[entry.taskId]?.title ?? 'Deleted task')
                      : 'Quick Focus';
                  final startLocal = AppDateUtils.fromEpochMsLocal(
                    entry.startTimeUtc,
                  );
                  final type = TimeEntryType.fromValue(entry.entryType);
                  return ListTile(
                    leading: Icon(
                      type.isBreak ? Icons.coffee_outlined : Icons.bolt_rounded,
                      color: type.isBreak
                          ? const Color(0xFF10B981)
                          : scheme.primary,
                    ),
                    title: Text(
                      taskTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${type.label} • ${AppDateUtils.formatShortDate(startLocal)} '
                      '${AppDateUtils.formatTimeOfDay(startLocal)}'
                      '${entry.isManual ? ' • Manual' : ''}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppDateUtils.formatDuration(
                            entry.durationSeconds ?? 0,
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        IconButton(
                          tooltip: 'Delete entry',
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () async {
                            final repo = ref.read(timeEntryRepositoryProvider);
                            await repo.softDeleteEntry(entry.id);
                            if (context.mounted) {
                              showUndoSnackBar(
                                context,
                                message: 'Session deleted',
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
                    child: Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                            child: Text(
                              'Session History (${entries.length})',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  timerPanel,
                  const SizedBox(height: 16),
                  Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                          child: Text(
                            'Session History (${entries.length})',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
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
