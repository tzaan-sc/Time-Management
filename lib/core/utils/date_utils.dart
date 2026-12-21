import 'package:intl/intl.dart';

abstract final class AppDateUtils {
  /// Returns `YYYY-MM-DD` in the user's local timezone.
  static String localDateKey(DateTime dateTime) {
    final local = dateTime.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Start of the local calendar day expressed as UTC epoch milliseconds.
  static int startOfLocalDayUtcMs(DateTime dateTime) {
    final local = dateTime.toLocal();
    return DateTime(
      local.year,
      local.month,
      local.day,
    ).toUtc().millisecondsSinceEpoch;
  }

  /// Exclusive end of the local calendar day (start of next day) in UTC ms.
  static int endOfLocalDayUtcMs(DateTime dateTime) {
    final local = dateTime.toLocal();
    return DateTime(
      local.year,
      local.month,
      local.day + 1,
    ).toUtc().millisecondsSinceEpoch;
  }

  static bool isSameLocalDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  static DateTime fromEpochMsLocal(int epochMs) =>
      DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true).toLocal();

  static String formatDuration(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final secs = safe % 60;
    if (hours > 0) {
      return minutes == 0 ? '${hours}h' : '${hours}h ${minutes}m';
    }
    if (minutes > 0) {
      return '${minutes}m';
    }
    return '${secs}s';
  }

  static String formatClockTimer(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final secs = safe % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = secs.toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$mm:$ss';
    }
    return '$mm:$ss';
  }

  static String formatShortDate(DateTime dateTime) {
    return DateFormat('MMM d').format(dateTime.toLocal());
  }

  static String formatTimeOfDay(DateTime dateTime) {
    return DateFormat('HH:mm').format(dateTime.toLocal());
  }

  static String formatFullDayHeader(DateTime dateTime) {
    return DateFormat('EEEE, MMM d').format(dateTime.toLocal());
  }
}
