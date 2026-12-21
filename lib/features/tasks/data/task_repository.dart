import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/id_generator.dart';

enum TaskView {
  inbox('Hộp đến'),
  today('Hôm nay'),
  upcoming('Sắp tới'),
  all('Tất cả'),
  completed('Đã xong');

  const TaskView(this.label);
  final String label;
}

enum TaskSort {
  smart('Thông minh'),
  dueDate('Hạn chót'),
  priority('Ưu tiên'),
  manual('Tự sắp');

  const TaskSort(this.label);
  final String label;
}

/// Sentinel wrapper to distinguish "leave unchanged" from "clear to null".
class NullablePatch<T> {
  const NullablePatch._(this.hasValue, this.value);
  const NullablePatch.absent() : this._(false, null);
  const NullablePatch.value(T? value) : this._(true, value);

  final bool hasValue;
  final T? value;
}

class TaskRepository {
  TaskRepository(this._db, this._clock);

  final AppDatabase _db;
  final AppClock _clock;

  Stream<List<Task>> watchAllActiveTasks() {
    return (_db.select(_db.tasks)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  Future<List<Task>> getAllActiveTasks() {
    return (_db.select(_db.tasks)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .get();
  }

  Future<Task?> getTaskById(String id) {
    return (_db.select(
      _db.tasks,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
  }

  Future<Task> createTask({
    required String title,
    String? description,
    String? categoryId,
    TaskPriority priority = TaskPriority.none,
    TaskStatus status = TaskStatus.inbox,
    int? estimatedSeconds,
    int? dueDate,
    int? scheduledStart,
    int? scheduledEnd,
    bool isAllDay = false,
  }) async {
    _validateBlock(scheduledStart, scheduledEnd);
    final now = _clock.nowEpochMs();
    final id = generateId();
    final effectiveStatus =
        status == TaskStatus.inbox &&
            (dueDate != null || scheduledStart != null)
        ? TaskStatus.todo
        : status;

    await _db
        .into(_db.tasks)
        .insert(
          TasksCompanion.insert(
            id: id,
            title: title.trim(),
            description: Value(_emptyToNull(description)),
            categoryId: Value(categoryId),
            priority: Value(priority.value),
            status: Value(effectiveStatus.value),
            estimatedSeconds: Value(estimatedSeconds),
            dueDate: Value(dueDate),
            scheduledStart: Value(scheduledStart),
            scheduledEnd: Value(scheduledEnd),
            isAllDay: Value(isAllDay),
            sortOrder: Value(now.toDouble()),
            completedAt: Value(
              effectiveStatus == TaskStatus.completed ? now : null,
            ),
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatusValues.pending),
          ),
        );

    return (_db.select(_db.tasks)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<void> updateTask({
    required String id,
    String? title,
    NullablePatch<String> description = const NullablePatch.absent(),
    NullablePatch<String> categoryId = const NullablePatch.absent(),
    TaskPriority? priority,
    TaskStatus? status,
    NullablePatch<int> estimatedSeconds = const NullablePatch.absent(),
    NullablePatch<int> dueDate = const NullablePatch.absent(),
    NullablePatch<int> scheduledStart = const NullablePatch.absent(),
    NullablePatch<int> scheduledEnd = const NullablePatch.absent(),
    bool? isAllDay,
    double? sortOrder,
  }) async {
    final existing = await getTaskById(id);
    if (existing == null) return;

    final nextStart = scheduledStart.hasValue
        ? scheduledStart.value
        : existing.scheduledStart;
    final nextEnd = scheduledEnd.hasValue
        ? scheduledEnd.value
        : existing.scheduledEnd;
    _validateBlock(nextStart, nextEnd);

    final now = _clock.nowEpochMs();
    final nextStatus = status?.value ?? existing.status;
    final nextCompletedAt = status == null
        ? existing.completedAt
        : (status == TaskStatus.completed
              ? (existing.completedAt ?? now)
              : null);

    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        title: title != null ? Value(title.trim()) : const Value.absent(),
        description: description.hasValue
            ? Value(_emptyToNull(description.value))
            : const Value.absent(),
        categoryId: categoryId.hasValue
            ? Value(categoryId.value)
            : const Value.absent(),
        priority: priority != null
            ? Value(priority.value)
            : const Value.absent(),
        status: Value(nextStatus),
        estimatedSeconds: estimatedSeconds.hasValue
            ? Value(estimatedSeconds.value)
            : const Value.absent(),
        dueDate: dueDate.hasValue ? Value(dueDate.value) : const Value.absent(),
        scheduledStart: scheduledStart.hasValue
            ? Value(scheduledStart.value)
            : const Value.absent(),
        scheduledEnd: scheduledEnd.hasValue
            ? Value(scheduledEnd.value)
            : const Value.absent(),
        isAllDay: isAllDay != null ? Value(isAllDay) : const Value.absent(),
        sortOrder: sortOrder != null ? Value(sortOrder) : const Value.absent(),
        completedAt: Value(nextCompletedAt),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }

  /// Toggles completion and returns the previous snapshot so callers can undo.
  Future<Task?> toggleTaskCompletion(String id) async {
    final existing = await getTaskById(id);
    if (existing == null) return null;
    final isDone = existing.status == TaskStatus.completed.value;
    final now = _clock.nowEpochMs();
    final targetStatus = isDone
        ? (existing.dueDate != null || existing.scheduledStart != null
              ? TaskStatus.todo
              : TaskStatus.inbox)
        : TaskStatus.completed;

    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        status: Value(targetStatus.value),
        completedAt: Value(isDone ? null : now),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
    return existing;
  }

  Future<void> restoreTaskSnapshot(Task snapshot) async {
    final now = _clock.nowEpochMs();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(snapshot.id))).write(
      TasksCompanion(
        status: Value(snapshot.status),
        completedAt: Value(snapshot.completedAt),
        dueDate: Value(snapshot.dueDate),
        scheduledStart: Value(snapshot.scheduledStart),
        scheduledEnd: Value(snapshot.scheduledEnd),
        deletedAt: const Value(null),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }

  Future<void> softDeleteTask(String id) async {
    final now = _clock.nowEpochMs();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }

  Future<void> restoreTask(String id) async {
    final now = _clock.nowEpochMs();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }

  Future<void> scheduleTaskBlock({
    required String id,
    required int startMs,
    required int endMs,
  }) async {
    _validateBlock(startMs, endMs);
    final existing = await getTaskById(id);
    if (existing == null) return;
    final nextStatus = existing.status == TaskStatus.inbox.value
        ? TaskStatus.todo.value
        : existing.status;
    final now = _clock.nowEpochMs();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        scheduledStart: Value(startMs),
        scheduledEnd: Value(endMs),
        status: Value(nextStatus),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }

  Future<void> unscheduleTask(String id) async {
    final now = _clock.nowEpochMs();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        scheduledStart: const Value(null),
        scheduledEnd: const Value(null),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }

  /// Anti-guilt rollover: moves selected overdue tasks' due/schedule to today.
  Future<void> rescheduleOverdueToToday(Iterable<String> taskIds) async {
    final ids = taskIds.toList();
    if (ids.isEmpty) return;
    final nowLocal = _clock.nowLocal();
    final todayDueMs = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day,
      23,
      59,
    ).toUtc().millisecondsSinceEpoch;
    final now = _clock.nowEpochMs();
    await _db.transaction(() async {
      for (final id in ids) {
        final existing = await getTaskById(id);
        if (existing == null) continue;
        await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
          TasksCompanion(
            dueDate: existing.dueDate != null
                ? Value(todayDueMs)
                : const Value.absent(),
            scheduledStart: const Value(null),
            scheduledEnd: const Value(null),
            status: Value(
              existing.status == TaskStatus.inbox.value
                  ? TaskStatus.todo.value
                  : existing.status,
            ),
            updatedAt: Value(now),
            syncStatus: const Value(SyncStatusValues.pending),
          ),
        );
      }
    });
  }

  Future<void> moveOverdueToInbox(Iterable<String> taskIds) async {
    final ids = taskIds.toList();
    if (ids.isEmpty) return;
    final now = _clock.nowEpochMs();
    await _db.transaction(() async {
      for (final id in ids) {
        await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
          TasksCompanion(
            dueDate: const Value(null),
            scheduledStart: const Value(null),
            scheduledEnd: const Value(null),
            status: Value(TaskStatus.inbox.value),
            updatedAt: Value(now),
            syncStatus: const Value(SyncStatusValues.pending),
          ),
        );
      }
    });
  }

  static void _validateBlock(int? startMs, int? endMs) {
    if (startMs != null && endMs != null && endMs <= startMs) {
      throw ArgumentError('scheduledEnd must be after scheduledStart');
    }
  }

  static String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  // ---- Pure filtering & classification helpers ----

  static bool isClosed(Task task) => TaskStatus.fromValue(task.status).isClosed;

  static bool isOverdue(Task task, DateTime nowLocal) {
    if (isClosed(task)) return false;
    final todayStartMs = AppDateUtils.startOfLocalDayUtcMs(nowLocal);
    final due = task.dueDate;
    if (due != null && due < todayStartMs) return true;
    final schedEnd = task.scheduledEnd ?? task.scheduledStart;
    if (due == null && schedEnd != null && schedEnd < todayStartMs) return true;
    return false;
  }

  static bool isForToday(Task task, DateTime nowLocal) {
    if (isClosed(task)) return false;
    final start = AppDateUtils.startOfLocalDayUtcMs(nowLocal);
    final end = AppDateUtils.endOfLocalDayUtcMs(nowLocal);
    final inDue =
        task.dueDate != null && task.dueDate! >= start && task.dueDate! < end;
    final inSchedule =
        task.scheduledStart != null &&
        task.scheduledStart! >= start &&
        task.scheduledStart! < end;
    return inDue || inSchedule;
  }

  static bool isUpcoming(Task task, DateTime nowLocal) {
    if (isClosed(task)) return false;
    final end = AppDateUtils.endOfLocalDayUtcMs(nowLocal);
    final futureDue = task.dueDate != null && task.dueDate! >= end;
    final futureSched =
        task.scheduledStart != null && task.scheduledStart! >= end;
    return futureDue || futureSched;
  }

  static bool isInbox(Task task) {
    if (isClosed(task)) return false;
    return task.status == TaskStatus.inbox.value ||
        (task.dueDate == null && task.scheduledStart == null);
  }
}

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(clockProvider),
  );
});
