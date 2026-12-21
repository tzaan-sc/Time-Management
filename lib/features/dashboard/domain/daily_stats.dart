import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/date_utils.dart';

class CategoryTimeSlice {
  const CategoryTimeSlice({
    required this.name,
    required this.colorHex,
    required this.seconds,
  });

  final String name;
  final String colorHex;
  final int seconds;
}

class DayTrackedTotal {
  const DayTrackedTotal({required this.dayLocal, required this.seconds});
  final DateTime dayLocal;
  final int seconds;
}

class CompletionSummary {
  const CompletionSummary({required this.completed, required this.planned});
  final int completed;
  final int planned;

  double get rate => planned <= 0 ? 0 : (completed / planned).clamp(0.0, 1.0);
  int get percent => (rate * 100).round();
}

abstract final class DailyStats {
  static bool _isWorkEntry(TimeEntry e) =>
      !TimeEntryType.fromValue(e.entryType).isBreak;

  static int totalTrackedSecondsForDay(
    List<TimeEntry> entries,
    DateTime dayLocal,
  ) {
    final start = AppDateUtils.startOfLocalDayUtcMs(dayLocal);
    final end = AppDateUtils.endOfLocalDayUtcMs(dayLocal);
    var total = 0;
    for (final e in entries) {
      if (e.deletedAt != null || !_isWorkEntry(e)) continue;
      if (e.startTimeUtc >= start && e.startTimeUtc < end) {
        total += e.durationSeconds ?? 0;
      }
    }
    return total;
  }

  static int focusSessionsCountForDay(
    List<TimeEntry> entries,
    DateTime dayLocal,
  ) {
    final start = AppDateUtils.startOfLocalDayUtcMs(dayLocal);
    final end = AppDateUtils.endOfLocalDayUtcMs(dayLocal);
    var count = 0;
    for (final e in entries) {
      if (e.deletedAt != null || !_isWorkEntry(e)) continue;
      if (e.startTimeUtc >= start &&
          e.startTimeUtc < end &&
          (e.durationSeconds ?? 0) > 0) {
        count++;
      }
    }
    return count;
  }

  static CompletionSummary completionSummaryForDay(
    List<Task> tasks,
    DateTime dayLocal,
  ) {
    final start = AppDateUtils.startOfLocalDayUtcMs(dayLocal);
    final end = AppDateUtils.endOfLocalDayUtcMs(dayLocal);
    var planned = 0;
    var completed = 0;
    for (final t in tasks) {
      if (t.deletedAt != null) continue;
      final inDue =
          t.dueDate != null && t.dueDate! >= start && t.dueDate! < end;
      final inSched =
          t.scheduledStart != null &&
          t.scheduledStart! >= start &&
          t.scheduledStart! < end;
      final completedToday =
          t.completedAt != null &&
          t.completedAt! >= start &&
          t.completedAt! < end;
      if (inDue || inSched || completedToday) {
        planned++;
        if (t.status == TaskStatus.completed.value) {
          completed++;
        }
      }
    }
    return CompletionSummary(completed: completed, planned: planned);
  }

  static List<CategoryTimeSlice> secondsByCategoryForDay({
    required List<TimeEntry> entries,
    required List<Task> tasks,
    required List<Category> categories,
    required DateTime dayLocal,
  }) {
    final start = AppDateUtils.startOfLocalDayUtcMs(dayLocal);
    final end = AppDateUtils.endOfLocalDayUtcMs(dayLocal);
    final taskById = {for (final t in tasks) t.id: t};
    final catById = {for (final c in categories) c.id: c};
    final totals = <String, int>{};

    for (final e in entries) {
      if (e.deletedAt != null || !_isWorkEntry(e)) continue;
      if (e.startTimeUtc < start || e.startTimeUtc >= end) continue;
      final sec = e.durationSeconds ?? 0;
      if (sec <= 0) continue;
      final catId = e.taskId != null ? taskById[e.taskId]?.categoryId : null;
      final key = (catId != null && catById.containsKey(catId))
          ? catId
          : '__uncategorized__';
      totals[key] = (totals[key] ?? 0) + sec;
    }

    final slices = totals.entries.map((entry) {
      final cat = catById[entry.key];
      return CategoryTimeSlice(
        name: cat?.name ?? 'Uncategorized',
        colorHex: cat?.colorHex ?? '#64748B',
        seconds: entry.value,
      );
    }).toList();
    slices.sort((a, b) => b.seconds.compareTo(a.seconds));
    return slices;
  }

  static List<DayTrackedTotal> last7DaysTrackedSeconds(
    List<TimeEntry> entries,
    DateTime nowLocal,
  ) {
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    return [
      for (var i = 6; i >= 0; i--)
        () {
          final day = DateTime(today.year, today.month, today.day - i);
          return DayTrackedTotal(
            dayLocal: day,
            seconds: totalTrackedSecondsForDay(entries, day),
          );
        }(),
    ];
  }
}
