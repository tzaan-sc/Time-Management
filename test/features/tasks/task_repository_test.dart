import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:personal_time_os/core/constants/app_constants.dart';
import 'package:personal_time_os/core/database/app_database.dart';
import 'package:personal_time_os/core/utils/clock.dart';
import 'package:personal_time_os/features/tasks/data/category_repository.dart';
import 'package:personal_time_os/features/tasks/data/task_repository.dart';

class _FakeClock extends AppClock {
  _FakeClock(this._nowUtc);
  final DateTime _nowUtc;

  @override
  DateTime nowUtc() => _nowUtc;
}

void main() {
  late AppDatabase db;
  late _FakeClock clock;
  late TaskRepository tasks;
  late CategoryRepository categories;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    clock = _FakeClock(DateTime.utc(2026, 12, 21, 9, 0));
    tasks = TaskRepository(db, clock);
    categories = CategoryRepository(db, clock);
  });

  tearDown(() async {
    await db.close();
  });

  test('creates, completes, undoes, soft-deletes, and restores task', () async {
    final created = await tasks.createTask(
      title: 'Write unit tests',
      priority: TaskPriority.high,
      estimatedSeconds: 1800,
    );
    expect(created.status, TaskStatus.inbox.value);
    expect(created.syncStatus, SyncStatusValues.pending);

    final prev = await tasks.toggleTaskCompletion(created.id);
    expect(prev, isNotNull);
    final completed = await tasks.getTaskById(created.id);
    expect(completed!.status, TaskStatus.completed.value);
    expect(completed.completedAt, isNotNull);

    await tasks.restoreTaskSnapshot(prev!);
    final reopened = await tasks.getTaskById(created.id);
    expect(reopened!.status, TaskStatus.inbox.value);
    expect(reopened.completedAt, isNull);

    await tasks.softDeleteTask(created.id);
    expect(await tasks.getTaskById(created.id), isNull);
    expect(await tasks.getAllActiveTasks(), isEmpty);

    await tasks.restoreTask(created.id);
    expect((await tasks.getAllActiveTasks()).length, 1);
  });

  test('classifies inbox, today, upcoming, and overdue accurately', () async {
    final nowLocal = clock.nowLocal();
    final yesterday = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day - 1,
      12,
    ).toUtc().millisecondsSinceEpoch;
    final today = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day,
      18,
    ).toUtc().millisecondsSinceEpoch;
    final tomorrow = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day + 1,
      10,
    ).toUtc().millisecondsSinceEpoch;

    final tInbox = await tasks.createTask(title: 'Inbox item');
    final tOverdue = await tasks.createTask(title: 'Old', dueDate: yesterday);
    final tToday = await tasks.createTask(title: 'Today', dueDate: today);
    final tFuture = await tasks.createTask(
      title: 'Future',
      scheduledStart: tomorrow,
      scheduledEnd: tomorrow + 3600000,
    );

    expect(TaskRepository.isInbox(tInbox), isTrue);
    expect(TaskRepository.isOverdue(tOverdue, nowLocal), isTrue);
    expect(TaskRepository.isForToday(tToday, nowLocal), isTrue);
    expect(TaskRepository.isUpcoming(tFuture, nowLocal), isTrue);

    await tasks.rescheduleOverdueToToday([tOverdue.id]);
    final moved = await tasks.getTaskById(tOverdue.id);
    expect(TaskRepository.isOverdue(moved!, nowLocal), isFalse);
    expect(TaskRepository.isForToday(moved, nowLocal), isTrue);

    await tasks.moveOverdueToInbox([moved.id]);
    final backToInbox = await tasks.getTaskById(moved.id);
    expect(TaskRepository.isInbox(backToInbox!), isTrue);
  });

  test('category soft delete clears categoryId on tasks', () async {
    final cat = await categories.createCategory(
      name: 'Research',
      colorHex: '#EC4899',
      iconName: 'code',
    );
    final task = await tasks.createTask(
      title: 'Read paper',
      categoryId: cat.id,
    );

    await categories.softDeleteCategory(cat.id);
    final remaining = await categories.getCategories();
    expect(remaining.any((c) => c.id == cat.id), isFalse);

    final updatedTask = await tasks.getTaskById(task.id);
    expect(updatedTask!.categoryId, isNull);
  });

  test('rejects invalid scheduledStart >= scheduledEnd', () async {
    final start = clock.nowEpochMs();
    expect(
      () => tasks.createTask(
        title: 'Bad block',
        scheduledStart: start + 1000,
        scheduledEnd: start,
      ),
      throwsArgumentError,
    );
  });
}
