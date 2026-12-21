import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:personal_time_os/core/constants/app_constants.dart';
import 'package:personal_time_os/core/database/app_database.dart';
import 'package:personal_time_os/core/utils/clock.dart';
import 'package:personal_time_os/features/timer/data/time_entry_repository.dart';
import 'package:personal_time_os/features/timer/domain/active_timer_state.dart';

class _FakeClock extends AppClock {
  _FakeClock(this._nowUtc);
  final DateTime _nowUtc;

  @override
  DateTime nowUtc() => _nowUtc;
}

void main() {
  test('computes UTC elapsed across pause, resume, and sleep jump', () {
    final start = DateTime.utc(2026, 12, 21, 10, 0, 0).millisecondsSinceEpoch;
    var timer = ActiveTimerState(
      mode: TimeEntryType.pomodoro,
      startedAtUtcMs: start,
      targetDurationSeconds: 1500,
    );

    // After 5 minutes running.
    expect(timer.elapsedSeconds(start + 300000), 300);
    expect(timer.remainingSeconds(start + 300000), 1200);

    // Pause for 10 minutes.
    timer = timer.pause(start + 300000);
    expect(timer.elapsedSeconds(start + 900000), 300);

    // Resume and run another 20 minutes (simulates OS sleep/restart jump).
    timer = timer.resume(start + 900000);
    final endMs = start + 900000 + 1200000;
    expect(timer.elapsedSeconds(endMs), 1500);
    expect(timer.remainingSeconds(endMs), 0);
    expect(timer.isCompleted(endMs), isTrue);
  });

  test('detects suspiciously long forgotten timer and roundtrips JSON', () {
    final start = DateTime.utc(2026, 12, 21, 8, 0).millisecondsSinceEpoch;
    final original = ActiveTimerState(
      mode: TimeEntryType.stopwatch,
      taskId: 'task-123',
      startedAtUtcMs: start,
    );
    final restored = ActiveTimerState.tryFromJsonString(
      original.toJsonString(),
    );
    expect(restored, isNotNull);
    expect(restored!.taskId, 'task-123');
    expect(
      restored.isSuspiciouslyLong(
        start + AppConstants.forgottenTimerThresholdSec * 1000,
      ),
      isTrue,
    );
    expect(ActiveTimerState.tryFromJsonString('not-json'), isNull);
  });

  test('persists active timer and time entry CRUD in Drift DB', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final clock = _FakeClock(DateTime.utc(2026, 12, 21, 10, 0));
    final repo = TimeEntryRepository(db, clock);

    final state = ActiveTimerState(
      mode: TimeEntryType.pomodoro,
      startedAtUtcMs: clock.nowEpochMs(),
      targetDurationSeconds: 1500,
    );
    await repo.saveActiveTimer(state);
    final loaded = await repo.loadActiveTimer();
    expect(loaded?.startedAtUtcMs, state.startedAtUtcMs);

    final entry = await repo.createEntry(
      entryType: TimeEntryType.pomodoro,
      startTimeUtc: clock.nowEpochMs() - 1500000,
      endTimeUtc: clock.nowEpochMs(),
      plannedDurationSeconds: 1500,
      durationSeconds: 1500,
      notes: 'Deep focus',
    );
    expect(entry.durationSeconds, 1500);

    await repo.softDeleteEntry(entry.id);
    expect(await repo.getEntriesInRange(0, clock.nowEpochMs() + 1000), isEmpty);
    await repo.restoreEntry(entry.id);
    expect(
      (await repo.getEntriesInRange(0, clock.nowEpochMs() + 1000)).length,
      1,
    );
  });
}
