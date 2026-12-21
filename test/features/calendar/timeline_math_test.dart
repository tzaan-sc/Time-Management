import 'package:flutter_test/flutter_test.dart';

import 'package:personal_time_os/core/database/app_database.dart';
import 'package:personal_time_os/features/calendar/domain/timeline_math.dart';

Task _fakeTask(String id, DateTime start, DateTime end) {
  final now = start.toUtc().millisecondsSinceEpoch;
  return Task(
    id: id,
    userId: null,
    createdAt: now,
    updatedAt: now,
    deletedAt: null,
    syncStatus: 'pending',
    serverSyncSeq: null,
    categoryId: null,
    title: id,
    description: null,
    priority: 'none',
    status: 'todo',
    estimatedSeconds: null,
    dueDate: null,
    scheduledStart: start.toUtc().millisecondsSinceEpoch,
    scheduledEnd: end.toUtc().millisecondsSinceEpoch,
    isAllDay: false,
    sortOrder: 0,
    completedAt: null,
  );
}

void main() {
  test('detects overlapping intervals but ignores touching blocks', () {
    final day = DateTime(2026, 12, 21);
    final a = _fakeTask(
      'A',
      DateTime(day.year, day.month, day.day, 9, 0),
      DateTime(day.year, day.month, day.day, 10, 0),
    );
    final b = _fakeTask(
      'B',
      DateTime(day.year, day.month, day.day, 10, 0),
      DateTime(day.year, day.month, day.day, 11, 0),
    );
    expect(TimelineMath.detectOverlappingTaskIds([a, b]), isEmpty);

    final c = _fakeTask(
      'C',
      DateTime(day.year, day.month, day.day, 9, 30),
      DateTime(day.year, day.month, day.day, 10, 30),
    );
    expect(
      TimelineMath.detectOverlappingTaskIds([a, b, c]),
      equals({'A', 'B', 'C'}),
    );
  });

  test('computes planned total and overload flag', () {
    final day = DateTime(2026, 12, 21);
    final blocks = [
      _fakeTask(
        'A',
        DateTime(day.year, day.month, day.day, 9, 0),
        DateTime(day.year, day.month, day.day, 13, 0),
      ),
      _fakeTask(
        'B',
        DateTime(day.year, day.month, day.day, 14, 0),
        DateTime(day.year, day.month, day.day, 19, 0),
      ),
    ];
    final planned = TimelineMath.totalScheduledSeconds(blocks);
    expect(planned, 9 * 3600);
    expect(TimelineMath.isOverloaded(planned, 8 * 3600), isTrue);
    expect(TimelineMath.capacityRatio(planned, 8 * 3600), closeTo(1.125, 0.01));
  });

  test('snaps DateTime down to 15-minute slots', () {
    final snapped = TimelineMath.snapTo15Minutes(DateTime(2026, 12, 21, 9, 43));
    expect(snapped, DateTime(2026, 12, 21, 9, 30));
  });
}
