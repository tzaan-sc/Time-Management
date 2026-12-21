import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:personal_time_os/core/constants/app_constants.dart';
import 'package:personal_time_os/core/database/app_database.dart';
import 'package:personal_time_os/core/utils/clock.dart';
import 'package:personal_time_os/features/settings/data/backup_service.dart';
import 'package:personal_time_os/features/tasks/data/task_repository.dart';
import 'package:personal_time_os/features/timer/data/time_entry_repository.dart';

class _FakeClock extends AppClock {
  _FakeClock(this._nowUtc);
  final DateTime _nowUtc;

  @override
  DateTime nowUtc() => _nowUtc;
}

void main() {
  test('JSON backup roundtrips tasks, tombstones, and time entries', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final clock = _FakeClock(DateTime.utc(2026, 12, 21, 10, 0));
    final db1 = AppDatabase.forTesting(NativeDatabase.memory());
    final db2 = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db1.close);
    addTearDown(db2.close);

    final taskRepo1 = TaskRepository(db1, clock);
    final entryRepo1 = TimeEntryRepository(db1, clock);
    final backup1 = BackupService(db1, clock);
    final backup2 = BackupService(db2, clock);

    final kept = await taskRepo1.createTask(title: 'Keep me');
    final deleted = await taskRepo1.createTask(title: 'Tombstone me');
    await taskRepo1.softDeleteTask(deleted.id);
    await entryRepo1.createEntry(
      taskId: kept.id,
      entryType: TimeEntryType.pomodoro,
      startTimeUtc: clock.nowEpochMs() - 1500000,
      endTimeUtc: clock.nowEpochMs(),
      durationSeconds: 1500,
      notes: 'Focus note, "quoted"',
    );

    final json = await backup1.exportJson();
    final summary = await backup2.importJson(json);
    expect(summary.categories, 4);
    expect(summary.tasks, 2);
    expect(summary.timeEntries, 1);

    final restoredTasks = await db2.select(db2.tasks).get();
    expect(restoredTasks.length, 2);
    expect(
      restoredTasks.firstWhere((t) => t.id == deleted.id).deletedAt,
      isNotNull,
    );

    final csv = await backup1.exportTasksCsv();
    expect(csv.contains('Keep me'), isTrue);
    expect(BackupService.escapeCsvCell('a,b'), '"a,b"');
    expect(BackupService.escapeCsvCell('say "hi"'), '"say ""hi"""');
  });

  test('rejects unsupported backup schemaVersion', () async {
    final clock = _FakeClock(DateTime.utc(2026, 12, 21, 10, 0));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final svc = BackupService(db, clock);

    expect(
      () => svc.importJson('{"schemaVersion": 99}'),
      throwsFormatException,
    );
  });
}
