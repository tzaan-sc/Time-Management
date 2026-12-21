import 'package:flutter_test/flutter_test.dart';

import 'package:personal_time_os/core/constants/app_constants.dart';
import 'package:personal_time_os/core/database/app_database.dart';
import 'package:personal_time_os/features/dashboard/domain/daily_stats.dart';

void main() {
  final day = DateTime(2026, 12, 21);
  final dayStart = DateTime(
    day.year,
    day.month,
    day.day,
    9,
  ).toUtc().millisecondsSinceEpoch;

  Category cat(String id, String name, String hex) => Category(
    id: id,
    userId: null,
    createdAt: dayStart,
    updatedAt: dayStart,
    deletedAt: null,
    syncStatus: 'pending',
    serverSyncSeq: null,
    seedKey: null,
    name: name,
    colorHex: hex,
    iconName: 'book',
    sortOrder: 0,
  );

  Task task(String id, String? catId, String status, {int? completedAt}) =>
      Task(
        id: id,
        userId: null,
        createdAt: dayStart,
        updatedAt: dayStart,
        deletedAt: null,
        syncStatus: 'pending',
        serverSyncSeq: null,
        categoryId: catId,
        title: id,
        description: null,
        priority: 'none',
        status: status,
        estimatedSeconds: null,
        dueDate: dayStart,
        scheduledStart: null,
        scheduledEnd: null,
        isAllDay: false,
        sortOrder: 0,
        completedAt: completedAt,
      );

  TimeEntry entry(String id, String? taskId, TimeEntryType type, int seconds) =>
      TimeEntry(
        id: id,
        userId: null,
        createdAt: dayStart,
        updatedAt: dayStart,
        deletedAt: null,
        syncStatus: 'pending',
        serverSyncSeq: null,
        taskId: taskId,
        entryType: type.value,
        startTimeUtc: dayStart,
        endTimeUtc: dayStart + seconds * 1000,
        plannedDurationSeconds: null,
        durationSeconds: seconds,
        isManual: false,
        notes: null,
      );

  test('excludes breaks from tracked seconds and session count', () {
    final entries = [
      entry('1', 't1', TimeEntryType.pomodoro, 1500),
      entry('2', null, TimeEntryType.shortBreak, 300),
      entry('3', null, TimeEntryType.stopwatch, 900),
    ];
    expect(DailyStats.totalTrackedSecondsForDay(entries, day), 2400);
    expect(DailyStats.focusSessionsCountForDay(entries, day), 2);
  });

  test('computes category breakdown including uncategorized bucket', () {
    final cats = [cat('c1', 'Study', '#3B82F6')];
    final tasks = [task('t1', 'c1', TaskStatus.todo.value)];
    final entries = [
      entry('1', 't1', TimeEntryType.pomodoro, 1800),
      entry('2', null, TimeEntryType.stopwatch, 600),
    ];
    final slices = DailyStats.secondsByCategoryForDay(
      entries: entries,
      tasks: tasks,
      categories: cats,
      dayLocal: day,
    );
    expect(slices.length, 2);
    expect(slices.first.name, 'Study');
    expect(slices.first.seconds, 1800);
    expect(slices.last.name, 'Uncategorized');
    expect(slices.last.seconds, 600);
  });

  test('computes completion rate and 7-day buckets', () {
    final tasks = [
      task('t1', null, TaskStatus.completed.value, completedAt: dayStart),
      task('t2', null, TaskStatus.todo.value),
    ];
    final summary = DailyStats.completionSummaryForDay(tasks, day);
    expect(summary.completed, 1);
    expect(summary.planned, 2);
    expect(summary.percent, 50);

    final bars = DailyStats.last7DaysTrackedSeconds([
      entry('1', null, TimeEntryType.stopwatch, 1200),
    ], day);
    expect(bars.length, 7);
    expect(bars.last.seconds, 1200);
  });
}
