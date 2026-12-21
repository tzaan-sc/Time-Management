import 'dart:convert';

import '../../../core/constants/app_constants.dart';

/// Immutable timer state persisted to `local_state.active_timer_json`.
/// All elapsed math derives from UTC timestamps so sleep/crash never drifts.
class ActiveTimerState {
  const ActiveTimerState({
    required this.mode,
    required this.startedAtUtcMs,
    this.taskId,
    this.targetDurationSeconds,
    this.pausedAtUtcMs,
    this.accumulatedPausedSeconds = 0,
    this.pomodoroCycleIndex = 0,
  });

  final TimeEntryType mode;
  final String? taskId;
  final int startedAtUtcMs;
  final int? targetDurationSeconds;
  final int? pausedAtUtcMs;
  final int accumulatedPausedSeconds;
  final int pomodoroCycleIndex;

  bool get isPaused => pausedAtUtcMs != null;

  int elapsedSeconds(int nowUtcMs) {
    final effectiveEndMs = pausedAtUtcMs ?? nowUtcMs;
    final rawElapsed = (effectiveEndMs - startedAtUtcMs) ~/ 1000;
    final net = rawElapsed - accumulatedPausedSeconds;
    return net < 0 ? 0 : net;
  }

  int? remainingSeconds(int nowUtcMs) {
    final target = targetDurationSeconds;
    if (target == null) return null;
    final rem = target - elapsedSeconds(nowUtcMs);
    return rem < 0 ? 0 : rem;
  }

  double progress(int nowUtcMs) {
    final target = targetDurationSeconds;
    if (target == null || target <= 0) return 0;
    return (elapsedSeconds(nowUtcMs) / target).clamp(0.0, 1.0);
  }

  bool isCompleted(int nowUtcMs) {
    final target = targetDurationSeconds;
    return target != null && elapsedSeconds(nowUtcMs) >= target;
  }

  bool isSuspiciouslyLong(int nowUtcMs) {
    return elapsedSeconds(nowUtcMs) >= AppConstants.forgottenTimerThresholdSec;
  }

  ActiveTimerState pause(int nowUtcMs) {
    if (isPaused) return this;
    return ActiveTimerState(
      mode: mode,
      taskId: taskId,
      startedAtUtcMs: startedAtUtcMs,
      targetDurationSeconds: targetDurationSeconds,
      pausedAtUtcMs: nowUtcMs,
      accumulatedPausedSeconds: accumulatedPausedSeconds,
      pomodoroCycleIndex: pomodoroCycleIndex,
    );
  }

  ActiveTimerState resume(int nowUtcMs) {
    final pausedAt = pausedAtUtcMs;
    if (pausedAt == null) return this;
    final pauseDeltaSec = ((nowUtcMs - pausedAt) ~/ 1000).clamp(0, 1 << 30);
    return ActiveTimerState(
      mode: mode,
      taskId: taskId,
      startedAtUtcMs: startedAtUtcMs,
      targetDurationSeconds: targetDurationSeconds,
      pausedAtUtcMs: null,
      accumulatedPausedSeconds: accumulatedPausedSeconds + pauseDeltaSec,
      pomodoroCycleIndex: pomodoroCycleIndex,
    );
  }

  ActiveTimerState withTask(String? nextTaskId) {
    return ActiveTimerState(
      mode: mode,
      taskId: nextTaskId,
      startedAtUtcMs: startedAtUtcMs,
      targetDurationSeconds: targetDurationSeconds,
      pausedAtUtcMs: pausedAtUtcMs,
      accumulatedPausedSeconds: accumulatedPausedSeconds,
      pomodoroCycleIndex: pomodoroCycleIndex,
    );
  }

  Map<String, Object?> toJson() => {
    'mode': mode.value,
    'taskId': taskId,
    'startedAtUtcMs': startedAtUtcMs,
    'targetDurationSeconds': targetDurationSeconds,
    'pausedAtUtcMs': pausedAtUtcMs,
    'accumulatedPausedSeconds': accumulatedPausedSeconds,
    'pomodoroCycleIndex': pomodoroCycleIndex,
  };

  String toJsonString() => jsonEncode(toJson());

  static ActiveTimerState? tryFromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final startedAt = decoded['startedAtUtcMs'];
      if (startedAt is! num) return null;
      return ActiveTimerState(
        mode: TimeEntryType.fromValue(
          decoded['mode'] as String? ?? TimeEntryType.stopwatch.value,
        ),
        taskId: decoded['taskId'] as String?,
        startedAtUtcMs: startedAt.toInt(),
        targetDurationSeconds: (decoded['targetDurationSeconds'] as num?)
            ?.toInt(),
        pausedAtUtcMs: (decoded['pausedAtUtcMs'] as num?)?.toInt(),
        accumulatedPausedSeconds:
            (decoded['accumulatedPausedSeconds'] as num?)?.toInt() ?? 0,
        pomodoroCycleIndex:
            (decoded['pomodoroCycleIndex'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}
