import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/clock.dart';
import '../../settings/data/settings_repository.dart';
import '../data/time_entry_repository.dart';
import '../domain/active_timer_state.dart';

class TimerUiState {
  const TimerUiState({
    required this.nowUtcMs,
    this.active,
    this.selectedMode = TimeEntryType.pomodoro,
    this.selectedTaskId,
    this.lastCompletedMessage,
  });

  final int nowUtcMs;
  final ActiveTimerState? active;
  final TimeEntryType selectedMode;
  final String? selectedTaskId;
  final String? lastCompletedMessage;

  TimerUiState copyWith({
    int? nowUtcMs,
    ActiveTimerState? active,
    bool clearActive = false,
    TimeEntryType? selectedMode,
    String? selectedTaskId,
    bool clearTask = false,
    String? lastCompletedMessage,
    bool clearMessage = false,
  }) {
    return TimerUiState(
      nowUtcMs: nowUtcMs ?? this.nowUtcMs,
      active: clearActive ? null : (active ?? this.active),
      selectedMode: selectedMode ?? this.selectedMode,
      selectedTaskId: clearTask
          ? null
          : (selectedTaskId ?? this.selectedTaskId),
      lastCompletedMessage: clearMessage
          ? null
          : (lastCompletedMessage ?? this.lastCompletedMessage),
    );
  }
}

class TimerController extends Notifier<TimerUiState> {
  Timer? _ticker;
  bool _finishing = false;

  @override
  TimerUiState build() {
    final clock = ref.read(clockProvider);
    ref.onDispose(() => _ticker?.cancel());
    unawaited(_restoreActiveTimer());
    return TimerUiState(nowUtcMs: clock.nowEpochMs());
  }

  Future<void> _restoreActiveTimer() async {
    final restored = await ref
        .read(timeEntryRepositoryProvider)
        .loadActiveTimer();
    if (!ref.mounted || restored == null) return;
    final now = ref.read(clockProvider).nowEpochMs();
    state = state.copyWith(
      nowUtcMs: now,
      active: restored,
      selectedMode: restored.mode,
      selectedTaskId: restored.taskId,
    );
    if (!restored.isPaused) _ensureTicker();
  }

  void _ensureTicker() {
    if (_ticker?.isActive ?? false) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!ref.mounted) {
        _ticker?.cancel();
        return;
      }
      final now = ref.read(clockProvider).nowEpochMs();
      final active = state.active;
      if (active == null || active.isPaused) {
        _ticker?.cancel();
        return;
      }
      state = state.copyWith(nowUtcMs: now);
      if (active.isCompleted(now) && !_finishing) {
        unawaited(_handleCountdownComplete(active, now));
      }
    });
  }

  Future<void> _handleCountdownComplete(
    ActiveTimerState active,
    int nowUtcMs,
  ) async {
    _finishing = true;
    try {
      final elapsed =
          active.targetDurationSeconds ?? active.elapsedSeconds(nowUtcMs);
      await ref
          .read(timeEntryRepositoryProvider)
          .createEntry(
            taskId: active.taskId,
            entryType: active.mode,
            startTimeUtc: active.startedAtUtcMs,
            endTimeUtc: nowUtcMs,
            plannedDurationSeconds: active.targetDurationSeconds,
            durationSeconds: elapsed,
          );
      await ref.read(timeEntryRepositoryProvider).saveActiveTimer(null);
      _ticker?.cancel();
      if (!ref.mounted) return;
      final nextMode = active.mode == TimeEntryType.pomodoro
          ? ((active.pomodoroCycleIndex + 1) %
                        AppConstants.defaultPomodoroRoundsBeforeLongBreak ==
                    0
                ? TimeEntryType.longBreak
                : TimeEntryType.shortBreak)
          : TimeEntryType.pomodoro;
      state = state.copyWith(
        clearActive: true,
        nowUtcMs: nowUtcMs,
        selectedMode: nextMode,
        lastCompletedMessage: '${active.mode.label} complete! Saved to log.',
      );
    } finally {
      _finishing = false;
    }
  }

  void selectMode(TimeEntryType mode) {
    if (state.active != null) return;
    state = state.copyWith(selectedMode: mode, clearMessage: true);
  }

  void selectTask(String? taskId) {
    final active = state.active;
    if (active != null) {
      final updated = active.withTask(taskId);
      state = state.copyWith(
        active: updated,
        selectedTaskId: taskId,
        clearTask: taskId == null,
      );
      unawaited(ref.read(timeEntryRepositoryProvider).saveActiveTimer(updated));
      return;
    }
    state = state.copyWith(
      selectedTaskId: taskId,
      clearTask: taskId == null,
      clearMessage: true,
    );
  }

  Future<void> start({int? customTargetSeconds}) async {
    if (state.active != null) return;
    final prefs =
        ref.read(appPreferencesProvider).value ?? const AppPreferences();
    final targetSec =
        customTargetSeconds ??
        switch (state.selectedMode) {
          TimeEntryType.stopwatch => null,
          TimeEntryType.pomodoro => prefs.pomodoroFocusSec,
          TimeEntryType.shortBreak => prefs.shortBreakSec,
          TimeEntryType.longBreak => prefs.longBreakSec,
        };
    final now = ref.read(clockProvider).nowEpochMs();
    final next = ActiveTimerState(
      mode: state.selectedMode,
      taskId: state.selectedTaskId,
      startedAtUtcMs: now,
      targetDurationSeconds: targetSec,
    );
    await ref.read(timeEntryRepositoryProvider).saveActiveTimer(next);
    if (!ref.mounted) return;
    state = state.copyWith(active: next, nowUtcMs: now, clearMessage: true);
    _ensureTicker();
  }

  Future<void> pause() async {
    final active = state.active;
    if (active == null || active.isPaused) return;
    final now = ref.read(clockProvider).nowEpochMs();
    final paused = active.pause(now);
    _ticker?.cancel();
    await ref.read(timeEntryRepositoryProvider).saveActiveTimer(paused);
    if (!ref.mounted) return;
    state = state.copyWith(active: paused, nowUtcMs: now);
  }

  Future<void> resume() async {
    final active = state.active;
    if (active == null || !active.isPaused) return;
    final now = ref.read(clockProvider).nowEpochMs();
    final resumed = active.resume(now);
    await ref.read(timeEntryRepositoryProvider).saveActiveTimer(resumed);
    if (!ref.mounted) return;
    state = state.copyWith(active: resumed, nowUtcMs: now);
    _ensureTicker();
  }

  Future<void> stopAndSave({String? notes, int? capDurationSeconds}) async {
    final active = state.active;
    if (active == null) return;
    final now = ref.read(clockProvider).nowEpochMs();
    final rawElapsed = active.elapsedSeconds(now);
    final finalSeconds = capDurationSeconds != null
        ? rawElapsed.clamp(0, capDurationSeconds)
        : rawElapsed;
    _ticker?.cancel();
    if (finalSeconds > 0) {
      await ref
          .read(timeEntryRepositoryProvider)
          .createEntry(
            taskId: active.taskId,
            entryType: active.mode,
            startTimeUtc: active.startedAtUtcMs,
            endTimeUtc: now,
            plannedDurationSeconds: active.targetDurationSeconds,
            durationSeconds: finalSeconds,
            notes: notes,
          );
    }
    await ref.read(timeEntryRepositoryProvider).saveActiveTimer(null);
    if (!ref.mounted) return;
    state = state.copyWith(
      clearActive: true,
      nowUtcMs: now,
      lastCompletedMessage: finalSeconds > 0 ? 'Session saved.' : null,
      clearMessage: finalSeconds == 0,
    );
  }

  Future<void> discardActive() async {
    _ticker?.cancel();
    await ref.read(timeEntryRepositoryProvider).saveActiveTimer(null);
    if (!ref.mounted) return;
    state = state.copyWith(clearActive: true, clearMessage: true);
  }

  void dismissMessage() {
    state = state.copyWith(clearMessage: true);
  }
}

final timerControllerProvider = NotifierProvider<TimerController, TimerUiState>(
  TimerController.new,
);

final timeEntriesStreamProvider = StreamProvider<List<TimeEntry>>((ref) {
  return ref.watch(timeEntryRepositoryProvider).watchAllEntries();
});
