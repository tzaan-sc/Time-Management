import '../../../core/database/app_database.dart';
import '../../../core/utils/date_utils.dart';

/// Pure time-blocking math helpers kept separate from UI for unit testing.
abstract final class TimelineMath {
  static List<Task> blocksForLocalDay(List<Task> tasks, DateTime dayLocal) {
    final dayStart = AppDateUtils.startOfLocalDayUtcMs(dayLocal);
    final dayEnd = AppDateUtils.endOfLocalDayUtcMs(dayLocal);
    final list = tasks.where((t) {
      final start = t.scheduledStart;
      final end = t.scheduledEnd;
      if (start == null || end == null || end <= start) return false;
      return start < dayEnd && end > dayStart;
    }).toList();
    list.sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
    return list;
  }

  static List<Task> dueOnlyForLocalDay(List<Task> tasks, DateTime dayLocal) {
    final dayStart = AppDateUtils.startOfLocalDayUtcMs(dayLocal);
    final dayEnd = AppDateUtils.endOfLocalDayUtcMs(dayLocal);
    return tasks.where((t) {
      final due = t.dueDate;
      if (due == null) return false;
      final isDueToday = due >= dayStart && due < dayEnd;
      final isScheduledToday =
          t.scheduledStart != null &&
          t.scheduledStart! < dayEnd &&
          (t.scheduledEnd ?? t.scheduledStart!) > dayStart;
      return isDueToday && !isScheduledToday;
    }).toList();
  }

  static List<TimeEntry> entriesForLocalDay(
    List<TimeEntry> entries,
    DateTime dayLocal,
  ) {
    final dayStart = AppDateUtils.startOfLocalDayUtcMs(dayLocal);
    final dayEnd = AppDateUtils.endOfLocalDayUtcMs(dayLocal);
    return entries.where((e) {
      return e.startTimeUtc >= dayStart && e.startTimeUtc < dayEnd;
    }).toList();
  }

  /// Returns IDs of scheduled blocks that overlap at least one other block.
  /// Touching intervals `[09:00, 10:00)` and `[10:00, 11:00)` do NOT overlap.
  static Set<String> detectOverlappingTaskIds(List<Task> blocks) {
    final sorted =
        blocks
            .where((t) => t.scheduledStart != null && t.scheduledEnd != null)
            .toList()
          ..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
    final overlapping = <String>{};
    for (var i = 0; i < sorted.length; i++) {
      final a = sorted[i];
      for (var j = i + 1; j < sorted.length; j++) {
        final b = sorted[j];
        if (b.scheduledStart! >= a.scheduledEnd!) break;
        overlapping
          ..add(a.id)
          ..add(b.id);
      }
    }
    return overlapping;
  }

  static int totalScheduledSeconds(List<Task> blocks) {
    var total = 0;
    for (final b in blocks) {
      if (b.scheduledStart != null &&
          b.scheduledEnd != null &&
          b.scheduledEnd! > b.scheduledStart!) {
        total += (b.scheduledEnd! - b.scheduledStart!) ~/ 1000;
      }
    }
    return total;
  }

  static double capacityRatio(int plannedSec, int budgetSec) {
    if (budgetSec <= 0) return 0;
    return (plannedSec / budgetSec).clamp(0.0, 1.5);
  }

  static bool isOverloaded(int plannedSec, int budgetSec) =>
      budgetSec > 0 && plannedSec > budgetSec;

  static DateTime snapTo15Minutes(DateTime dt) {
    final roundedMinute = (dt.minute ~/ 15) * 15;
    return DateTime(dt.year, dt.month, dt.day, dt.hour, roundedMinute);
  }

  static Set<String> dateKeysWithTasks(List<Task> tasks) {
    final keys = <String>{};
    for (final t in tasks) {
      if (t.deletedAt != null) continue;
      if (t.scheduledStart != null) {
        keys.add(
          AppDateUtils.localDateKey(
            AppDateUtils.fromEpochMsLocal(t.scheduledStart!),
          ),
        );
      }
      if (t.dueDate != null) {
        keys.add(
          AppDateUtils.localDateKey(AppDateUtils.fromEpochMsLocal(t.dueDate!)),
        );
      }
    }
    return keys;
  }
}
