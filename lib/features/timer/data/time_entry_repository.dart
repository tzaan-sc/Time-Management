import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/id_generator.dart';
import '../domain/active_timer_state.dart';

class TimeEntryRepository {
  TimeEntryRepository(this._db, this._clock);

  final AppDatabase _db;
  final AppClock _clock;

  Stream<List<TimeEntry>> watchAllEntries() {
    return (_db.select(_db.timeEntries)
          ..where((e) => e.deletedAt.isNull())
          ..orderBy([(e) => OrderingTerm.desc(e.startTimeUtc)]))
        .watch();
  }

  Future<List<TimeEntry>> getEntriesInRange(int startMs, int endMs) {
    return (_db.select(_db.timeEntries)
          ..where(
            (e) =>
                e.deletedAt.isNull() &
                e.startTimeUtc.isBiggerOrEqualValue(startMs) &
                e.startTimeUtc.isSmallerThanValue(endMs),
          )
          ..orderBy([(e) => OrderingTerm.desc(e.startTimeUtc)]))
        .get();
  }

  Future<TimeEntry> createEntry({
    String? taskId,
    required TimeEntryType entryType,
    required int startTimeUtc,
    required int endTimeUtc,
    int? plannedDurationSeconds,
    required int durationSeconds,
    bool isManual = false,
    String? notes,
  }) async {
    final now = _clock.nowEpochMs();
    final id = generateId();
    final safeDuration = durationSeconds < 0 ? 0 : durationSeconds;
    await _db
        .into(_db.timeEntries)
        .insert(
          TimeEntriesCompanion.insert(
            id: id,
            taskId: Value(taskId),
            entryType: entryType.value,
            startTimeUtc: startTimeUtc,
            endTimeUtc: Value(endTimeUtc),
            plannedDurationSeconds: Value(plannedDurationSeconds),
            durationSeconds: Value(safeDuration),
            isManual: Value(isManual),
            notes: Value(_emptyToNull(notes)),
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatusValues.pending),
          ),
        );
    return (_db.select(
      _db.timeEntries,
    )..where((e) => e.id.equals(id))).getSingle();
  }

  Future<void> updateEntry({
    required String id,
    int? durationSeconds,
    String? taskId,
    bool clearTask = false,
    String? notes,
  }) async {
    final now = _clock.nowEpochMs();
    await (_db.update(_db.timeEntries)..where((e) => e.id.equals(id))).write(
      TimeEntriesCompanion(
        durationSeconds: durationSeconds != null
            ? Value(durationSeconds < 0 ? 0 : durationSeconds)
            : const Value.absent(),
        taskId: clearTask
            ? const Value(null)
            : (taskId != null ? Value(taskId) : const Value.absent()),
        notes: notes != null
            ? Value(_emptyToNull(notes))
            : const Value.absent(),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }

  Future<void> softDeleteEntry(String id) async {
    final now = _clock.nowEpochMs();
    await (_db.update(_db.timeEntries)..where((e) => e.id.equals(id))).write(
      TimeEntriesCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }

  Future<void> restoreEntry(String id) async {
    final now = _clock.nowEpochMs();
    await (_db.update(_db.timeEntries)..where((e) => e.id.equals(id))).write(
      TimeEntriesCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }

  Future<ActiveTimerState?> loadActiveTimer() async {
    final raw = await _db.getLocalState(LocalStateKeys.activeTimerJson);
    return ActiveTimerState.tryFromJsonString(raw);
  }

  Future<void> saveActiveTimer(ActiveTimerState? state) async {
    if (state == null) {
      await _db.deleteLocalState(LocalStateKeys.activeTimerJson);
    } else {
      await _db.putLocalState(
        LocalStateKeys.activeTimerJson,
        state.toJsonString(),
      );
    }
  }

  static String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}

final timeEntryRepositoryProvider = Provider<TimeEntryRepository>((ref) {
  return TimeEntryRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(clockProvider),
  );
});
